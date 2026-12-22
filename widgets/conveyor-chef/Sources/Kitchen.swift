import Foundation
import DockMagicKit
import Combine

enum Sushi: Int, CaseIterable, Codable {
    case salmon, roll, egg, roe, rice
    var name: String { ["Salmon", "Avocado roll", "Egg", "Roe", "Rice ball"][rawValue] }
}

struct Round: Codable {
    static let duration = 90.0
    var elapsed = 0.0
    var lives = 3
    var served = 0
    var ticket: [Sushi] = [.salmon, .roll, .egg]
    var plate = [Sushi]()
    var taken = [Int]()
    var batch = Sushi.allCases + Sushi.allCases.shuffled()
    var base = 0
    var feedback: Feedback?
    var since = 0.0
    enum Feedback: String, Codable { case correct, wrong }
    var score: Int { served * 100 }
    var remaining: Int { Int(ceil(Self.duration - elapsed)) }
    var ended: Bool { lives == 0 || elapsed >= Self.duration }
    var clock: String { String(format: "%d:%02d", remaining / 60, remaining % 60) }

    // Integral of the belt speed, in saucer spacings. Each saucer keeps its
    // keyboard label until it leaves, including when the next batch enters.
    static func distance(_ time: Double) -> Double { 0.52 * time + 0.003 * time * time }
    static func key(_ id: Int) -> Int { id % 6 + 1 }
    static func number(_ input: String) -> Int? {
        guard input.count == 1, let n = Int(input), (1...6).contains(n) else { return nil }
        return n
    }
    static func position(_ id: Int, at time: Double, reduced: Bool) -> Double {
        let d = distance(time)
        return Double(id) + 0.5 - (reduced ? d.rounded() : d)
    }
    func food(_ id: Int) -> Sushi? {
        let index = id - base
        return batch.indices.contains(index) && !taken.contains(id) ? batch[index] : nil
    }
    func carriers(at time: Double, reduced: Bool) -> [Int] {
        let first = Int(Self.distance(time))
        return (first...first+5).filter {
            (0.34...4.66).contains(Self.position($0, at: time, reduced: reduced))
        }
    }
    func visible(at time: Double, reduced: Bool) -> [Int] {
        carriers(at:time,reduced:reduced).filter { food($0) != nil }
    }
    mutating func advance(to time: Double) {
        guard !ended, time.isFinite, time >= elapsed else { return }
        elapsed = min(Self.duration, time)
        while Int(Self.distance(elapsed)) >= base + 5 {
            base += 5
            batch.removeFirst(5)
            batch += Sushi.allCases.shuffled()
            taken.removeAll { $0 < base }
        }
        if let result = feedback, elapsed - since >= 0.78 {
            feedback = nil
            plate = []
            if result == .correct {
                // Prefer ingredients already on the belt. The rest arrive
                // in the next five pieces, even after a very fast serve.
                var choices = [Sushi]()
                let start = Int(Self.distance(elapsed) + 0.6)
                for id in start..<(base + 10) {
                    if let piece = food(id), !choices.contains(piece) { choices.append(piece) }
                }
                let pool = Array(choices.prefix(4)).shuffled() + Sushi.allCases.shuffled()
                ticket = []
                for piece in pool where !ticket.contains(piece) && ticket.count < 3 {
                    ticket.append(piece)
                }
            }
        }
    }
    mutating func pick(_ id: Int, reduced: Bool = false) {
        guard !ended, feedback == nil, visible(at: elapsed, reduced: reduced).contains(id),
              let piece = food(id) else { return }
        taken.append(id)
        let correct = ticket.contains(piece) && !plate.contains(piece)
        plate.append(piece)
        since = elapsed
        if !correct {
            lives -= 1
            feedback = .wrong
        } else if plate.count == ticket.count {
            served += 1
            feedback = .correct
        }
    }

    var valid: Bool {
        guard (0...90).contains(elapsed), (0...elapsed).contains(since),
              (0...3).contains(lives), (0...30).contains(served),
              base == Int(Self.distance(elapsed)) / 5 * 5, batch.count == 10,
              Set(batch.prefix(5)).count == 5, Set(batch.suffix(5)).count == 5,
              ticket.count == 3, Set(ticket).count == 3, plate.count <= 3,
              taken.count <= 10, taken.allSatisfy({ (base..<base+10).contains($0) }) else { return false }
        if feedback == .wrong { return !plate.isEmpty }
        return Set(plate).isSubset(of: ticket) && Set(plate).count == plate.count &&
            (feedback == .correct ? plate.count == 3 : plate.count < 3)
    }
}

struct Cookbook: Codable {
    var scores = [Int]()
    var round: Round?
    var best: Int { scores.first ?? 0 }
    mutating func update(_ next: Round) {
        if next.ended && round?.ended != true {
            scores = Array((scores + [next.score]).sorted(by: >).prefix(5))
        }
        round = next
    }
    enum Invalid: Error { case data }
    func encode() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func load(_ raw: String?) throws -> Self {
        guard let raw else { return Self() }
        let book = try JSONDecoder().decode(Self.self, from: Data(raw.utf8))
        guard book.scores.count <= 5, book.scores == book.scores.sorted(by: >),
              book.scores.allSatisfy({ (0...3000).contains($0) && $0 % 100 == 0 }),
              book.round?.valid != false else { throw Invalid.data }
        return book
    }
}

@MainActor final class Kitchen: ObservableObject {
    static let shared = Kitchen()
    enum Status { case loading, ready, failed, unsaved }
    @Published var status = Status.loading
    @Published var book = Cookbook()
    @Published var running = false
    private var stamp = 0.0
    private var write: Task<Void, Never>?
    private var version = 0
    private static let key = "conveyor-chef-v1"
    static var now: Double { Date.timeIntervalSinceReferenceDate }
    private init() { restore() }

    func restore() {
        status = .loading
        Task {
            do {
                book = try Cookbook.load(try await DM.storageGet(Self.key))
                status = .ready
            } catch { status = .failed }
        }
    }
    func save() {
        let previous = write
        let snapshot = book
        version += 1
        let current = version
        write = Task {
            await previous?.value
            do {
                try await DM.storageSet(Self.key, snapshot.encode())
                if current == version && status == .unsaved { status = .ready }
            } catch {
                if current == version { status = .unsaved }
            }
        }
    }
    func play() {
        guard !running, status == .ready || status == .unsaved else { return }
        if book.round?.ended != false { book.round = Round() }
        stamp = Self.now
        running = true
        save()
    }
    nonisolated static func delta(_ gap: Double) -> Double { (0...2.5).contains(gap) ? gap : 0 }
    func time(_ now: Double) -> Double {
        min(90, (book.round?.elapsed ?? 0) + (running ? Self.delta(now - stamp) : 0))
    }
    // Rendering can run at 24 fps. Only publish clock, batch and result
    // changes, with a checkpoint every five seconds and on every input.
    func tick(_ now: Double, force: Bool = false) {
        guard running, var game = book.round else { return }
        let t = time(now)
        let gap = now - stamp
        let interrupted = gap > 2.5 || gap < 0
        guard force || interrupted || ceil(90 - t) != Double(game.remaining) ||
                Int(Round.distance(t)) >= game.base + 5 ||
                (game.feedback != nil && t - game.since >= 0.78) else { return }
        let old = game.remaining
        game.advance(to: t)
        stamp = now
        book.update(game)
        if game.ended || interrupted { running = false }
        if !running || (old != game.remaining && game.remaining % 5 == 0) { save() }
    }
    func pause() {
        guard running else { return }
        tick(Self.now, force: true)
        running = false
        save()
    }
    func pick(id: Int? = nil, key: Int? = nil, reduced: Bool) {
        let now = Self.now
        if !reduced || time(now) >= Round.duration || now - stamp > 2.5 {
            tick(now, force:true)
        }
        guard running, var game = book.round, game.feedback == nil,
              let piece = game.visible(at: game.elapsed, reduced: reduced).first(where: {
                  id == $0 || key == Round.key($0)
              }) else { return }
        game.pick(piece, reduced: reduced)
        book.update(game)
        if game.ended { running = false }
        save()
    }
}
