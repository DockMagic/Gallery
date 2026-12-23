import SwiftUI
import DockMagicKit
import Combine

struct Harvest: Codable, Equatable {
    static func dateKey(_ date: Date = .now, zone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.component(.year, from: date) * 10000
            + cal.component(.month, from: date) * 100
            + cal.component(.day, from: date)
    }
    let day: Int
    var scores = [Int]()
    var picks = [Int]()
    var won: Bool = false
    var round: Int { scores.count - (won ? 1 : 0) }
    var board: Board { Board(day, round) }
    var sum: Int {
        let b = board
        return picks.reduce(0) { $0 + b.values[$1] }
    }
    mutating func pick(_ i: Int) -> Bool {
        guard !won, board.values.indices.contains(i), !picks.contains(i) else { return false }
        picks.append(i)
        let total = sum
        if total == board.target {
            won = true
            scores.append(picks.count)
        } else if total > board.target { picks.removeAll() }
        return true
    }
    static func load(_ raw: String?, day: Int) -> Self {
        let fresh = Harvest(day: day)
        guard let raw, let h = try? JSONDecoder().decode(Self.self, from: Data(raw.utf8)),
              h.day == day, h.scores.count <= 5, (0..<5).contains(h.round),
              h.picks.count <= 10 else { return fresh }
        for (r,n) in h.scores.enumerated() where !Board(day,r).counts.contains(n) { return fresh }
        var replay = Harvest(day: day, scores: Array(h.scores.prefix(h.round)))
        for i in h.picks where !replay.pick(i) { return fresh }
        return replay == h ? h : fresh
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
}

struct Board {
    let values: [Int]
    let target: Int
    var counts: Set<Int> {
        var result = Set<Int>()
        for mask in 1..<(1 << values.count) {
            var total = 0
            for i in values.indices where mask & (1 << i) != 0 { total += values[i] }
            if total == target { result.insert(mask.nonzeroBitCount) }
        }
        return result
    }
    init(_ day: Int, _ r: Int) {
        var seed = UInt64(day) &* 137 &+ UInt64(r)
        func draw(_ n: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int(seed >> 32) % n
        }
        var pool = Array(1...(8 + r*4))
        var fruit = [Int]()
        for _ in 0..<(6+r) { fruit.append(pool.remove(at: draw(pool.count))) }
        values = fruit
        // Choose a reachable sum above the best possible total with one fewer fruit.
        let k = [2,2,3,3,4][r]
        let floor = fruit.sorted(by: >).prefix(k-1).reduce(0,+)
        var options = Set<Int>()
        for mask in 1..<(1 << fruit.count) where mask.nonzeroBitCount == k {
            var total = 0
            for i in fruit.indices where mask & (1 << i) != 0 { total += fruit[i] }
            if total > floor { options.insert(total) }
        }
        let sorted = options.sorted()
        target = sorted[draw(sorted.count)]
    }
}

@MainActor final class OrchardStore: ObservableObject {
    static let shared = OrchardStore()
    @Published var game = Harvest(day: Harvest.dateKey())
    @Published var ready = false
    @Published var failed = false
    private var loading = false
    private var pending: Task<Void,Never>?
    func start() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let raw = try await DM.storageGet("sum-orchard.v1")
            game = Harvest.load(raw, day: Harvest.dateKey())
            ready = true
            failed = false
        } catch { failed = true }
    }
    func refresh() {
        let today = Harvest.dateKey()
        if game.day != today { game = Harvest(day: today) }
    }
    func save(_ h: Harvest) {
        refresh()
        guard ready, game.day == h.day else { return }
        game = h
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                let raw = try h.encoded()
                try await DM.storageSet("sum-orchard.v1", raw)
                failed = false
            } catch { failed = true }
        }
    }
}
