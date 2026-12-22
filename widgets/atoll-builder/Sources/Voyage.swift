import Foundation

struct Hex: Hashable, Codable, Comparable {
    let q, r: Int
    init(_ q: Int, _ r: Int) { self.q = q; self.r = r }
    static let home = Hex(0, 0)
    static let sea = (-3...3).flatMap { r in
        (-3...3).compactMap { q in abs(q+r) <= 3 ? Hex(q,r) : nil }
    }
    static func < (a: Self, b: Self) -> Bool { (a.r,a.q) < (b.r,b.q) }
    var around: [Hex] {
        [Hex(q+1,r), Hex(q,r+1), Hex(q-1,r+1), Hex(q-1,r), Hex(q,r-1), Hex(q+1,r-1)]
    }
}

enum Isle: Int, Codable, CaseIterable {
    case reef, grove, village, dock, volcano, beacon, falls, shrine, home
    var name: String {
        ["Reef","Palm grove","Village","Dock","Volcano","Lighthouse","Waterfall","Temple","Home"][rawValue]
    }
    var rule: String {
        ["+3 per nearby reef","+2 per grove or reef","+3 per grove or dock","+3 per village or reef",
         "+1 per open side","+5 per dock","+4 per grove or volcano","+2 per adjacent tile","Your starting tile"][rawValue]
    }
    func bonus(_ neighbors: [Isle]) -> Int {
        func count(_ kinds: Isle...) -> Int { neighbors.filter { kinds.contains($0) }.count }
        switch self {
        case .reef: return 3 * count(.reef)
        case .grove: return 2 * count(.grove,.reef)
        case .village: return 3 * count(.grove,.dock)
        case .dock: return 3 * count(.village,.reef)
        case .volcano: return 6 - neighbors.count
        case .beacon: return 5 * count(.dock)
        case .falls: return 4 * count(.grove,.volcano)
        case .shrine: return 2 * neighbors.count
        case .home: return 0
        }
    }
}

struct Move: Codable, Equatable {
    let at: Hex
    let kind: Isle
}

struct Logbook: Codable, Equatable {
    let seed: Int
    let daily: Bool
    var moves = [Move]()
    var title: String { (daily ? "Daily" : "Random") + " · \(seed)" }
    var file: String { "island-\(seed).png" }
    static func day(_ date: Date, zone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year,.month,.day], from: date)
        return (parts.year ?? 2000) * 10000 + (parts.month ?? 1) * 100 + (parts.day ?? 1)
    }
    static func today() -> Self { Self(seed: day(Date()), daily: true) }
    static func random() -> Self { Self(seed: Int.random(in: 100000...999999), daily: false) }
}

// Stable draws across launches, including after an undo. Separate streams for weather and hands.
private struct Draw {
    var state: UInt64
    init(_ seed: Int, _ turn: Int, _ stream: Int) {
        state = UInt64(truncatingIfNeeded: seed) &* 1009 &+ UInt64(turn * 3 + stream)
    }
    mutating func take<T>(_ pool: inout [T]) -> T {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return pool.remove(at: Int((z ^ (z >> 31)) % UInt64(pool.count)))
    }
}

struct Voyage {
    static let limit = 24
    static let rewards: [Isle] = [.beacon,.falls,.shrine]
    private(set) var log: Logbook
    private(set) var board: [Hex:Isle] = [.home:.home]
    private(set) var score = 0
    private(set) var hand = [Isle]()
    private(set) var frontier = [Hex]()
    private(set) var storm = Set<Hex>()
    private(set) var rings = Set<Hex>()
    private(set) var gained = 0
    private(set) var unlocked = [Isle]()
    var left: Int { Self.limit - log.moves.count }
    var over: Bool { left == 0 }
    var legal: [Hex] { frontier.filter { !storm.contains($0) } }

    init(seed: Int, daily: Bool) {
        log = Logbook(seed: seed, daily: daily)
        deal()
    }
    init?(_ book: Logbook) {
        guard (1...99999999).contains(book.seed), book.moves.count <= Self.limit else { return nil }
        self.init(seed: book.seed, daily: book.daily)
        for move in book.moves {
            guard place(move.kind, at: move.at) else { return nil }
        }
    }
    func goal(_ kind: Isle) -> (label: String, count: Int, target: Int) {
        switch kind {
        case .beacon: return ("Build docks",board.values.filter { $0 == .dock }.count,2)
        case .falls: return ("Plant groves",board.values.filter { $0 == .grove }.count,3)
        default: return ("Surround home",Hex.home.around.filter { board[$0] != nil }.count,6)
        }
    }
    func earned(_ kind: Isle) -> Bool { goal(kind).count >= goal(kind).target }
    private mutating func deal() {
        hand = []
        frontier = []
        storm = []
        guard !over else { return }
        let turn = log.moves.count
        var pool: [Isle] = [.reef,.grove,.village,.dock,.volcano] + Self.rewards.filter(earned)
        var draws = Draw(log.seed,turn,0)
        for new in unlocked {
            hand.append(new)
            pool.removeAll { $0 == new }
        }
        while hand.count < 3 { hand.append(draws.take(&pool)) }
        frontier = Hex.sea.filter { pos in
            board[pos] == nil && pos.around.contains { board[$0] != nil }
        }
        var weather = Draw(log.seed,turn / 6,1)
        var offsets = [3,4,5]
        if turn % 6 == weather.take(&offsets), frontier.count > 1 {
            var targets = frontier
            var wind = Draw(log.seed,turn,2)
            for _ in 0..<min(targets.count-1, max(1,targets.count/3)) {
                storm.insert(wind.take(&targets))
            }
        }
    }
    private func closes(_ pos: Hex) -> [Hex] {
        ([pos] + pos.around.filter { board[$0] != nil }).filter { h in
            h.around.allSatisfy { $0 == pos || board[$0] != nil }
        }
    }
    func points(_ kind: Isle, at pos: Hex) -> Int {
        1 + kind.bonus(pos.around.compactMap { board[$0] }) + 6 * closes(pos).count
    }
    @discardableResult mutating func place(_ kind: Isle, at pos: Hex) -> Bool {
        guard hand.contains(kind), legal.contains(pos) else { return false }
        let waiting = Self.rewards.filter { !earned($0) }
        gained = points(kind,at: pos)
        score += gained
        rings.formUnion(closes(pos))
        board[pos] = kind
        log.moves.append(Move(at: pos,kind: kind))
        unlocked = waiting.filter(earned)
        deal()
        return true
    }
    mutating func undo() {
        var old = log
        guard old.moves.popLast() != nil, let restored = Voyage(old) else { return }
        self = restored
    }
    static func example(_ count: Int = 13, seed: Int = 20260718) -> Self {
        var v = Self(seed: seed,daily: true)
        let types: [Isle] = [.grove,.village,.dock,.reef,.volcano,.grove,.reef,.village,.grove,.dock,.falls,.beacon,.reef]
        for i in 0..<min(count,limit) {
            let tile = v.hand.contains(types[i%types.count]) ? types[i%types.count] : v.hand[0]
            let open = v.legal.filter { Hex.home.around.contains($0) }
            let options = open.isEmpty ? v.legal : open
            v.place(tile, at: options[(i*7 + 1) % options.count])
        }
        return v
    }
}

struct Atlas: Codable {
    var run: Logbook
    var best = [Logbook]()
    mutating func record(_ v: Voyage) {
        run = v.log
        guard v.over else { return }
        if let old = best.first(where: { $0.seed == v.log.seed }), let game = Voyage(old), game.score >= v.score { return }
        best.removeAll { $0.seed == v.log.seed }
        best.append(v.log)
        let scores = best.map { ($0,Voyage($0)?.score ?? 0) }
        best = scores.sorted { $0.1 > $1.1 }.prefix(6).map(\.0)
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self),as: UTF8.self) }
    static func read(_ string: String) throws -> Self {
        let a = try JSONDecoder().decode(Self.self,from: Data(string.utf8))
        guard Voyage(a.run) != nil, a.best.count <= 6, Set(a.best.map(\.seed)).count == a.best.count,
              a.best.allSatisfy({ Voyage($0)?.over == true }) else { throw CocoaError(.coderReadCorrupt) }
        return a
    }
}
