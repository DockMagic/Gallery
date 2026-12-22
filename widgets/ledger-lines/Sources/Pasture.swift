import Foundation
import SwiftUI
import Combine
import DockMagicKit

enum GameMode: String, Codable, CaseIterable {
    case daily = "Daily", small = "Small", medium = "Medium", large = "Large"
    var side: Int { self == .small ? 4 : self == .large ? 8 : 6 }
    var penCount: Int { self == .small ? 4 : self == .large ? 13 : 7 }
}

struct FlockRandom {
    var seed: UInt64
    mutating func next(_ bound: Int) -> Int {
        seed &+= 0x9E3779B97F4A7C15
        var z = seed
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return Int((z ^ (z >> 31)) % UInt64(bound))
    }
}

// An edge is identified by the pair of neighboring cells it separates.
struct Pasture {
    let n: Int
    let sheep: Set<Int>
    let numbers: [Int:Int]
    let solution: Set<Int>
    var edgeCount: Int { 2*n*(n-1) }

    func cells(_ edge: Int) -> (Int,Int) {
        let split = n*(n-1)
        if edge < split {
            let a = edge + edge/(n-1)
            return (a,a+1)
        }
        return (edge-split, edge-split+n)
    }

    func segment(_ edge: Int) -> (CGPoint,CGPoint) {
        let (a,b) = cells(edge)
        let x = a % n, y = a / n
        return (CGPoint(x:x+(b-a == 1 ? 1 : 0),y:y+(b-a == n ? 1 : 0)),
                CGPoint(x:x+1,y:y+1))
    }

    // Use the middle of a side for drags. Corner dead zones let a stroke turn cleanly.
    func hit(_ p: CGPoint, tap: Bool = false) -> Int? {
        let x = p.x, y = p.y
        guard x >= 0, y >= 0, x <= CGFloat(n), y <= CGFloat(n) else { return nil }
        let i = Int(x.rounded()), j = Int(y.rounded())
        let dx = abs(x-x.rounded()), dy = abs(y-y.rounded())
        let band: CGFloat = tap ? 0.27 : 0.21
        let corner: CGFloat = tap ? 0.07 : 0.24
        if dx <= band, dy >= corner, dx < dy, i > 0, i < n {
            return Int(y)*(n-1)+i-1
        }
        if dy <= band, dx >= corner, dy < dx, j > 0, j < n {
            return n*(n-1)+(j-1)*n+Int(x)
        }
        return nil
    }

    func stroke(from a: CGPoint, to b: CGPoint) -> [Int] {
        let dx = b.x-a.x, dy = b.y-a.y
        let steps = max(1, Int(ceil(max(abs(dx),abs(dy))*10)))
        var result = [Int]()
        for step in 0...steps {
            let t = CGFloat(step)/CGFloat(steps)
            if let e = hit(CGPoint(x:a.x+t*dx,y:a.y+t*dy)), e != result.last { result.append(e) }
        }
        return result
    }

    static func make(_ mode: GameMode, seed: Int) -> Pasture {
        let n = mode.side
        var rng = FlockRandom(seed: UInt64(truncatingIfNeeded: seed) &+ UInt64(n*103))
        let grid = Pasture(n:n,sheep:[],numbers:[:],solution:[])
        // Grow irregular contiguous regions, giving the smallest clusters first pick.
        var owner = Array(0..<(n*n))
        var sizes = Array(repeating:1,count:n*n)
        for _ in mode.penCount..<(n*n) {
            var best = Int.max, merge = (0,0)
            for e in 0..<grid.edgeCount {
                let (i,j) = grid.cells(e)
                let a = owner[i], b = owner[j]
                if a == b { continue }
                let score = 10*min(sizes[a],sizes[b]) + 4*(sizes[a]+sizes[b]) + rng.next(20)
                if score < best { best = score; merge = (a,b) }
            }
            let (a,b) = merge
            sizes[a] += sizes[b]
            sizes[b] = 0
            for i in owner.indices where owner[i] == b { owner[i] = a }
        }
        var flock = Set<Int>(), clues = [Int:Int]()
        for k in sizes.indices where sizes[k] > 0 {
            var fields = owner.indices.filter { owner[$0] == k }
            // Try a different partition if any field lacks space for both a clue and a sheep.
            if fields.count < 2 { return make(mode, seed: seed &+ 7919) }
            let clue = fields.remove(at:rng.next(fields.count))
            let target = min(fields.count, 1 + (clues.count + rng.next(2)) % (mode == .small ? 3 : 4))
            clues[clue] = target
            for _ in 0..<target { flock.insert(fields.remove(at:rng.next(fields.count))) }
        }
        let answer = Set((0..<grid.edgeCount).filter { edge in
            let (a,b) = grid.cells(edge)
            return owner[a] != owner[b]
        })
        return Pasture(n:n,sheep:flock,numbers:clues,solution:answer)
    }

    struct Report {
        var happy = Set<Int>()
        var wrong = Set<Int>()
        var flags = Set<Int>()
        var matched = Set<Int>()
        var solved = false
    }
    func inspect(_ fences: Set<Int>) -> Report {
        var report = Report()
        var paths = Array(repeating:[Int](),count:n*n)
        for edge in 0..<edgeCount where !fences.contains(edge) {
            let (a,b) = cells(edge)
            paths[a].append(b)
            paths[b].append(a)
        }
        var seen = Set<Int>()
        for i in paths.indices where !seen.contains(i) {
            var region = [Int](), todo = [i], count = 0, required = 0, clues = [Int]()
            while let field = todo.popLast() {
                guard seen.insert(field).inserted else { continue }
                region.append(field)
                if sheep.contains(field) { count += 1 }
                if let value = numbers[field] { required += value; clues.append(field) }
                todo += paths[field]
            }
            if clues.isEmpty || required != count {
                report.wrong.formUnion(region)
                report.flags.insert(clues.first ?? i)
            } else if clues.count == 1 {
                report.happy.formUnion(region)
                report.matched.insert(clues[0])
            }
        }
        report.solved = report.happy.count == n*n
        return report
    }
}

struct GameSheet: Codable {
    var seed: Int
    var fences = Set<Int>()
    var history = [Set<Int>]()
    var completed = false
    mutating func remember(_ before: Set<Int>) {
        if before != fences {
            history.append(before)
            if history.count > 70 { history.removeFirst() }
        }
    }
    mutating func undo() {
        if let last = history.popLast() { fences = last }
    }
}

struct SewingBook: Codable {
    var mode = GameMode.daily
    var mistakes = false
    var sheets = [String:GameSheet]()
    static func day(_ date: Date, in zone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let d = cal.dateComponents([.year,.month,.day], from:date)
        return (d.year ?? 0)*10000 + (d.month ?? 0)*100 + (d.day ?? 0)
    }
    mutating func prepare(day: Int) {
        for m in GameMode.allCases {
            if sheets[m.rawValue] == nil || (m == .daily && sheets[m.rawValue]?.seed != day) {
                sheets[m.rawValue] = GameSheet(seed:m == .daily ? day : m.side*817)
            }
        }
    }
    var current: GameSheet {
        get { sheets[mode.rawValue] ?? GameSheet(seed:1) }
        set { sheets[mode.rawValue] = newValue }
    }
    var todayDone: Bool { sheets[GameMode.daily.rawValue]?.completed == true }
    func encode() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    static func load(_ text: String?, day: Int) throws -> SewingBook {
        var book = try text.map { try JSONDecoder().decode(Self.self,from:Data($0.utf8)) } ?? Self()
        book.prepare(day:day)
        for m in GameMode.allCases {
            guard let s = book.sheets[m.rawValue], s.history.count <= 70,
                  ([s.fences]+s.history).allSatisfy({ $0.allSatisfy((0..<(2*m.side*(m.side-1))).contains) })
            else { throw CocoaError(.fileReadCorruptFile) }
        }
        return book
    }
}

@MainActor
final class FlockGame: ObservableObject {
    static let shared = FlockGame()
    static let key = "fenceTheFlock.book.1"
    enum Phase { case waiting, ready, failed }
    @Published var phase = Phase.waiting
    @Published var saveFailed = false
    @Published var book = SewingBook()
    @Published var board = Pasture.make(.daily,seed:20260405)
    @Published var report = Pasture.Report()
    private var before: Set<Int>?
    private let preview: Bool
    private var saving = false, pending = false
    var token: String { book.mode.rawValue + String(book.current.seed) }
    init(example: String? = nil) {
        preview = example != nil
        if let example {
            book.prepare(day:20260405)
            book.mode = GameMode(rawValue: example) ?? .daily
            rebuild()
            if example == "Done" {
                book.current.fences = board.solution
            } else if example == "Mistakes" {
                book.mistakes = true
                book.current.fences = board.solution.union([0,30])
            } else if example == "Playing" {
                book.current.fences = Set(board.solution.filter { board.cells($0).0 < 13 })
            }
            check()
            phase = .ready
        } else {
            reload()
        }
    }
    func reload() {
        phase = .waiting
        Task {
            do {
                let stored = try await DM.storageGet(Self.key)
                book = try SewingBook.load(stored,day:SewingBook.day(Date()))
                rebuild()
                phase = .ready
            } catch { phase = .failed }
        }
    }
    func save() {
        guard phase == .ready && !preview else { return }
        pending = true
        guard !saving else { return }
        saving = true
        Task {
            while pending {
                pending = false
                do {
                    try await DM.storageSet(Self.key,book.encode())
                    if saveFailed { saveFailed = false }
                } catch { saveFailed = true }
            }
            saving = false
        }
    }
    func rollover() {
        let date = SewingBook.day(Date())
        guard phase == .ready, book.sheets["Daily"]?.seed != date else { return }
        finish()
        book.prepare(day:date)
        if book.mode == .daily { rebuild() }
        save()
    }
    func rebuild() {
        board = Pasture.make(book.mode,seed:book.current.seed)
        check()
    }
    func check() {
        report = board.inspect(book.current.fences)
        if report.solved { book.current.completed = true }
    }
    func select(_ mode: GameMode, fresh: Bool = false) {
        finish()
        book.mode = mode
        if fresh && mode != .daily { book.current = GameSheet(seed:book.current.seed &+ 1) }
        rebuild()
        save()
    }
    func sew(_ edges: [Int], erase: Bool) {
        let old = book.current.fences
        let new = erase ? old.subtracting(edges) : old.union(edges)
        guard new != old else { return }
        if before == nil { before = old }
        book.current.fences = new
        check()
        save()
    }
    func finish() {
        if let start = before {
            before = nil
            book.current.remember(start)
            save()
        }
    }
    func undo() {
        finish()
        book.current.undo()
        check()
        save()
    }
    func clear() {
        sew(Array(book.current.fences), erase:true)
        finish()
    }
}
