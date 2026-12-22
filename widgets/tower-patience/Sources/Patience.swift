import Foundation

enum Species: Int, Codable, CaseIterable {
    case amber, rose, jade, iris
    var name: String { ["Amber", "Rose", "Jade", "Iris"][rawValue] }
    var mark: String { ["sun.max.fill", "suit.diamond.fill", "leaf.fill", "moon.fill"][rawValue] }
}

struct Moth: Hashable, Identifiable {
    let species: Species
    let rank: Int
    var id: Int { species.rawValue * 9 + rank - 1 }
    init(_ id: Int) {
        species = Species(rawValue: id / 9)!
        rank = id % 9 + 1
    }
}

// Stable shuffling makes a daily plate reproducible across machines.
struct Shuffle {
    var seed: UInt64
    mutating func pick(_ n: Int) -> Int {
        seed &+= 0x9e3779b97f4a7c15
        var x = seed
        x = (x ^ (x >> 30)) &* 0xbf58476d1ce4e5b9
        x = (x ^ (x >> 27)) &* 0x94d049bb133111eb
        return Int((x ^ (x >> 31)) % UInt64(n))
    }
    mutating func mix(_ a: [Int]) -> [Int] {
        var b = a
        for i in b.indices.reversed() { b.swapAt(i, pick(i + 1)) }
        return b
    }
}

struct Deal {
    let columns: [[Int]]
    let solution: [Int]
    init(seed: UInt64) {
        var random = Shuffle(seed: seed)
        var queues = [[Int]]()
        var order = [Int]()
        for s in 0..<4 {
            let ranks = random.mix(Array(0..<9)).map { s * 9 + $0 }
            var queue = [Int]()
            for t in 0..<3 {
                let trio = ranks[(3*t)..<(3*t+3)].sorted()
                queue += (s+t).isMultiple(of: 2) ? trio : Array(trio.reversed())
            }
            queues.append(queue)
            order += Array(repeating: s, count: 9)
        }
        // Assign each successive legal card to a column, from exposed end to back.
        var piles = Array(repeating: [Int](), count: 6)
        let route = random.mix((0..<36).map { $0 % 6 })
        for (i,s) in random.mix(order).enumerated() { piles[route[i]].insert(queues[s].removeFirst(), at: 0) }
        columns = piles
        solution = route
    }
}

struct Board: Equatable {
    var columns: [[Int]]
    var lamps = Array(repeating: [Int](), count: 4)
    var jar: Int?
    static let jarIndex = 6
    var won: Bool { lamps.allSatisfy { $0.count == 9 } }
    func up(_ s: Int) -> Bool { (s + lamps[s].count / 3).isMultiple(of: 2) }
    func last(_ s: Int) -> Int? {
        lamps[s].count % 3 == 0 ? nil : lamps[s].last.map { Moth($0).rank }
    }
    func accepts(_ id: Int) -> Bool {
        let m = Moth(id), s = m.species.rawValue
        guard lamps[s].count < 9 else { return false }
        guard let n = last(s) else { return true }
        return up(s) ? m.rank > n : m.rank < n
    }
    func exposed(_ src: Int) -> Int? {
        if src == Self.jarIndex { return jar }
        return columns.indices.contains(src) ? columns[src].last : nil
    }
    var stuck: Bool {
        !won && jar != nil && !(0...6).compactMap(exposed).contains(where: accepts)
    }
    // A step records its source and whether it goes into the jar.
    mutating func apply(_ step: Int) -> Int? {
        guard (0...12).contains(step) else { return nil }
        let src = step % 7
        guard let id = exposed(src) else { return nil }
        if step >= 7 {
            guard jar == nil else { return nil }
            jar = id
        } else {
            guard accepts(id) else { return nil }
            lamps[id / 9].append(id)
        }
        if src == 6 { jar = nil } else { columns[src].removeLast() }
        return id
    }
}

struct Round: Codable, Equatable {
    let seed: UInt64
    var moves = [Int]()
    var played = false
    var credited = false
    var lit = [Int: Int]() // lamp -> local day first lit, retained through undo
    func replay() -> Board? {
        var board = Board(columns: Deal(seed: seed).columns)
        for step in moves {
            guard board.apply(step) != nil else { return nil }
        }
        return board
    }
}

struct Journal: Codable, Equatable {
    var regular: Round
    var daily: Round?
    var onDaily = false
    var played = 0
    var wins = 0
    var dailyWins = 0
    var tally = [Int: Int]()
    var current: Round {
        get { onDaily ? daily! : regular }
        set { if onDaily { daily = newValue } else { regular = newValue } }
    }
    static func day(_ date: Date, zone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c = calendar.dateComponents([.year,.month,.day], from: date)
        return c.year! * 10000 + c.month! * 100 + c.day!
    }
    static func fresh() -> Round { Round(seed: .random(in: 100000000...UInt64.max)) }
    mutating func today(_ day: Int) {
        if daily?.seed != UInt64(day) { daily = Round(seed: UInt64(day)) }
        onDaily = true
    }
    mutating func newDeal() {
        regular = Self.fresh()
        onDaily = false
    }
    var percentage: Int { played == 0 ? 0 : Int((100 * Double(wins) / Double(played)).rounded()) }
    mutating func push(_ step: Int, board: inout Board, day: Int) -> Bool {
        guard let id = board.apply(step) else { return false }
        var round = current
        round.moves.append(step)
        if !round.played { played += 1; round.played = true }
        let s = id / 9
        if board.lamps[s].count == 9 && round.lit[s] == nil {
            round.lit[s] = day
            tally[day, default: 0] += 1
            if tally.count > 32 { tally.removeValue(forKey: tally.keys.min()!) }
        }
        if board.won && !round.credited {
            round.credited = true
            wins += 1
            if onDaily { dailyWins += 1 }
        }
        current = round
        return true
    }
    mutating func undo() -> Board? {
        guard !current.moves.isEmpty else { return nil }
        current.moves.removeLast()
        return current.replay()
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ string: String) throws -> Journal {
        let j = try JSONDecoder().decode(Journal.self, from: Data(string.utf8))
        let rounds = [j.regular, j.daily].compactMap { $0 }
        guard !j.onDaily || j.daily != nil, j.dailyWins >= 0, j.wins >= j.dailyWins,
              j.played >= j.wins, j.played < 1000000000,
              j.tally.values.allSatisfy({ (0...4000000000).contains($0) }),
              rounds.allSatisfy({ r in
                  guard let b = r.replay() else { return false }
                  return (r.moves.isEmpty || r.played) && (!b.won || r.credited)
                      && r.lit.keys.allSatisfy { (0...3).contains($0) }
              }) else { throw CocoaError(.fileReadCorruptFile) }
        return j
    }
}
