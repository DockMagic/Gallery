import DockMagicKit
import SwiftUI

func unit(_ x: Double) -> Double {
    x.isFinite ? min(1, max(0, x)) : 0
}

func ease(_ x: Double) -> Double {
    let t = unit(x)
    return t * t * (3 - 2 * t)
}

func secondsLabel(_ seconds: Double) -> String {
    let count = seconds.isFinite ? Int(min(86400, max(0, seconds))) : 0
    return count < 60 ? "\(count)s" : "\(count/60)m \(count%60)s"
}

// Watched time and the amount drained are separate. A draught accelerates drainage.
struct FilmRun: Codable, Equatable {
    var seed: Double
    var age = 0.0
    var wear = 0.0
    var duration: Double { 180 + seed * 55 }
    var progress: Double { unit(wear / duration) }
    var thin: Bool { wear >= duration - 30 }
    var popped: Bool { wear >= duration }
    var valid: Bool {
        (0...1).contains(seed) && (0...duration).contains(wear) && (0...wear).contains(age)
    }

    mutating func drain(_ dt: Double, blowing: Bool) {
        guard dt.isFinite, dt > 0, !popped else { return }
        let rate = blowing ? 2.5 : 1.0
        let left = duration - wear
        if dt >= left / rate {
            age += left / rate
            wear = duration
        } else {
            age += dt
            wear += dt * rate
        }
        age = min(age, wear)
    }
}

struct FilmBook: Equatable, Codable {
    var best = 0.0
    var film: FilmRun?
    var version = 1

    mutating func advance(_ seconds: Double, blowing: Bool) {
        film?.drain(seconds, blowing: blowing)
        best = max(best, film?.age ?? 0)
    }
}

struct Journal {
    enum Problem: Error { case unreadable }
    private(set) var writable = false
    mutating func read(_ value: String?) throws -> FilmBook {
        writable = false
        var book = FilmBook()
        if let value {
            // Earlier records held just a duration.
            if let seconds = Double(value) {
                book.best = seconds
            } else {
                let data = Data(value.utf8)
                struct Earlier: Decodable { let best: Double; let version: Int? }
                let header = try JSONDecoder().decode(Earlier.self, from: data)
                if header.version == nil || header.version == 0 {
                    book.best = header.best
                } else {
                    book = try JSONDecoder().decode(FilmBook.self, from: data)
                }
            }
        }
        guard book.version == 1, (0...86400).contains(book.best),
              book.film?.valid != false else { throw Problem.unreadable }
        book.best = max(book.best, book.film?.age ?? 0)
        writable = true
        return book
    }

    func save(_ book: FilmBook) throws -> String {
        guard writable, book.version == 1, book.film?.valid != false,
              (0...86400).contains(book.best) else { throw Problem.unreadable }
        return String(decoding: try JSONEncoder().encode(book), as: UTF8.self)
    }
}

struct Eddy {
    var x, y, turn, start: Double
    func angle(_ time: Double) -> Double {
        let age = time - start
        return turn * ease(age / 0.5) * (1 - ease((age - 0.5) / 4))
    }
}

struct Surface {
    enum Mode { case loading, failed, ready, unsaved }
    var mode: Mode = .loading
    var book = FilmBook()
    var dip = 1.0
    var burst = 1.0
    var windStart: Double?
    var windStop: Double?
    var eddies = [Eddy]()
    var film: FilmRun? { book.film }
    var active: Bool { film?.popped == false }
    var running: Bool { active || burst < 1 }
    var fast: Bool { dip < 1 || burst < 1 || windStart != nil || eddies.contains { age - $0.start < 1 } }
    var blowing: Bool { windStart != nil && windStop == nil }
    var age: Double { film?.age ?? 0 }
    var label: String {
        switch mode {
        case .loading: return "Loading"
        case .failed: return "Retry"
        case .unsaved: return "Unsaved"
        case .ready:
            if film == nil { return "Dip" }
            if !active { return "Popped" }
            if dip < 1 { return "Dipping" }
            return film?.thin == true ? "Thinning" : "Soap Film"
        }
    }

    static func preview(_ state: PreviewState?, _ example: String?) -> Surface {
        if state == .empty { return Surface(mode: .ready) }
        if state == .failed { return Surface(mode: .failed) }
        if state == .loading { return Surface() }
        var film = FilmRun(seed: 0.42)
        film.drain(example == "Popped" ? 300 : example == "Black film" ? 196 : 84, blowing: false)
        var sample = Surface(mode: .ready, book: FilmBook(best: 218, film: film))
        switch example {
        case "Dipping":
            sample.book.film = FilmRun(seed: 0.42)
            sample.dip = 0.5
        case "Stirring":
            sample.eddies = [Eddy(x: -0.15, y: -0.05, turn: 2.1, start: 83.5)]
        case "Blowing": sample.windStart = 83.25
        case "Rupture":
            sample.book.advance(300, blowing: false)
            sample.burst = 0.31
        default: break
        }
        return sample
    }

    mutating func step(_ dt: Double, reduced: Bool) {
        if dip < 1 {
            dip = reduced ? 1 : unit(dip + dt / 0.8)
        } else if active {
            book.advance(dt, blowing: blowing)
            if !active {
                burst = reduced ? 1 : 0
                windStart = nil
                windStop = nil
                eddies = []
            }
            let time = age
            eddies.removeAll { time - $0.start > 4.5 }
            if let windStop, time - windStop >= 0.65 {
                windStart = nil
                self.windStop = nil
            }
        } else if burst < 1 {
            burst = reduced ? 1 : unit(burst + dt / 0.65)
        }
    }
}

@MainActor
final class FilmStudio: ObservableObject {
    static let shared = FilmStudio()
    @Published private(set) var surface = Surface()
    private var journal = Journal()
    private var writing = false
    private var pending: String?
    private let key = "soap-film.history"
    private var last: Date?
    private var point: CGPoint?

    private init() { Task { await load() } }

    func load() async {
        guard !journal.writable else { return }
        surface.mode = .loading
        do {
            let value = try await DM.storageGet(key)
            surface = Surface(mode: .ready, book: try journal.read(value))
            last = nil
        } catch { surface.mode = .failed }
    }

    func save() {
        guard journal.writable else { return }
        do { pending = try journal.save(surface.book) }
        catch { surface.mode = .unsaved; return }
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while let value = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, value)
                    if surface.mode == .unsaved { surface.mode = .ready }
                } catch {
                    surface.mode = .unsaved
                    break
                }
            }
        }
    }

    func dip(reduced: Bool) {
        guard journal.writable else { return }
        let book = FilmBook(best: surface.book.best, film: FilmRun(seed: .random(in: 0...1)))
        surface = Surface(mode: surface.mode, book: book, dip: reduced ? 1 : 0)
        last = .now
        point = nil
        save()
    }

    func clear() {
        guard journal.writable else { return }
        surface = Surface(mode: .ready)
        save()
    }

    nonisolated static func interval(_ now: Date, since last: Date?, reduced: Bool) -> Double {
        guard let last else { return 0 }
        let dt = now.timeIntervalSince(last)
        return (0...(reduced ? 2 : 0.55)).contains(dt) ? dt : 0
    }

    func tick(reduced: Bool) {
        guard surface.running else { return }
        let now = Date()
        let dt = Self.interval(now, since: last, reduced: reduced)
        last = now
        guard dt > 0.001 else { return }
        let second = Int(surface.age)
        let wasAlive = surface.active
        var next = surface
        next.step(dt, reduced: reduced)
        surface = next
        if wasAlive != surface.active || (Int(surface.age) != second && surface.mode != .unsaved) {
            save()
        }
    }

    func blow(_ down: Bool) {
        guard surface.active, down != surface.blowing else { return }
        if down {
            surface.windStart = surface.age
            surface.windStop = nil
        } else {
            surface.windStop = surface.age
        }
    }

    func stir(_ p: CGPoint?, reduced: Bool) {
        guard let p, surface.active, surface.dip == 1,
              p.x*p.x + p.y*p.y < 1 else { point = nil; return }
        let old = point ?? p
        let dx = p.x - old.x, dy = p.y - old.y
        if point != nil && hypot(dx,dy) < 0.14 { return }
        if !reduced, let previous = surface.eddies.last, surface.age - previous.start < 0.13 { return }
        point = p
        let sign = dx - dy < 0 ? -1.0 : 1.0
        let eddy = Eddy(x: p.x, y: p.y, turn: sign * 2.1, start: surface.age - (reduced ? 0.5 : 0))
        var trail = Array(surface.eddies.suffix(7))
        for i in trail.indices where i < 5 {
            trail[i].turn *= 0.62
        }
        surface.eddies = trail + [eddy]
    }
}
