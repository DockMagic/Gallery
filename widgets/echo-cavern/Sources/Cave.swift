import Foundation

enum Flight: Int, CaseIterable {
    case north, east, south, west
    var bit: Int { 1 << rawValue }
    var reverse: Flight {
        switch self {
        case .north: .south
        case .east: .west
        case .south: .north
        case .west: .east
        }
    }
}

struct Cave: Codable, Equatable {
    let side: Int
    var passages: [Int]
    var exit: Int
    var moths: Set<Int>

    func neighbor(_ cell: Int, _ direction: Flight) -> Int? {
        guard side > 0, passages.indices.contains(cell) else { return nil }
        switch direction {
        case .north: return cell >= side ? cell - side : nil
        case .south: return cell < passages.count - side ? cell + side : nil
        case .west: return cell % side > 0 ? cell - 1 : nil
        case .east: return cell % side < side - 1 ? cell + 1 : nil
        }
    }

    func step(_ cell: Int, _ direction: Flight) -> Int? {
        guard passages.indices.contains(cell), passages[cell] & direction.bit != 0 else { return nil }
        return neighbor(cell, direction)
    }

    static func size(for level: Int) -> Int { 6 + min(9, max(1, level)) }

    // Growing a tree from visited cells guarantees one route to every cell.
    static func generate<R: RandomNumberGenerator>(level: Int, using rng: inout R) -> Cave {
        let n = size(for: level)
        var cave = Cave(side: n, passages: Array(repeating: 0, count: n*n), exit: 0, moths: [])
        // A four-way junction forces at least four leaves. Even after reserving
        // a start and an exit, two or more dead ends remain for moths.
        let rows = 1..<(n-1)
        let junction = Int.random(in:rows,using:&rng)*n + Int.random(in:rows,using:&rng)
        var frontier: [Int] = []
        for d in Flight.allCases {
            if let next = cave.neighbor(junction,d) {
                cave.passages[junction] |= d.bit
                cave.passages[next] |= d.reverse.bit
                frontier.append(next)
            }
        }
        frontier.shuffle(using:&rng)
        while !frontier.isEmpty {
            let i = Bool.random(using: &rng) ? frontier.count - 1 : Int.random(in: 0..<frontier.count, using: &rng)
            let cell = frontier[i]
            let choices = Flight.allCases.filter {
                guard let next = cave.neighbor(cell, $0) else { return false }
                return cave.passages[next] == 0
            }
            if let d = choices.randomElement(using: &rng), let next = cave.neighbor(cell, d) {
                cave.passages[cell] |= d.bit
                cave.passages[next] |= d.reverse.bit
                frontier.append(next)
            } else { frontier.remove(at: i) }
        }
        var depth = Array(repeating: -1, count: n*n)
        depth[0] = 0
        var pending = [0]
        while let cell = pending.popLast() {
            for d in Flight.allCases {
                if let next = cave.step(cell,d), depth[next] == -1 {
                    depth[next] = depth[cell] + 1
                    pending.append(next)
                }
            }
        }
        let ends = cave.passages.indices.filter { $0 != 0 && cave.passages[$0].nonzeroBitCount == 1 }
        cave.exit = ends.max { depth[$0] < depth[$1] } ?? n*n - 1
        cave.moths = Set(ends.filter { $0 != cave.exit }.shuffled(using: &rng).prefix(n / 2))
        return cave
    }

    var valid: Bool {
        guard (7...15).contains(side), passages.count == side*side,
              passages.indices.contains(exit), exit != 0, moths.count <= side/2,
              moths.allSatisfy({ passages.indices.contains($0) && $0 != 0 && $0 != exit && passages[$0].nonzeroBitCount == 1 }) else { return false }
        var seen: Set<Int> = [0]
        var queue = [0], edges = 0
        while let cell = queue.popLast() {
            guard (0...15).contains(passages[cell]) else { return false }
            for d in Flight.allCases where passages[cell] & d.bit != 0 {
                guard let next = step(cell, d), step(next, d.reverse) == cell else { return false }
                edges += 1
                if seen.insert(next).inserted { queue.append(next) }
            }
        }
        return seen.count == passages.count && edges == 2*(passages.count - 1)
    }
}

struct Echo: Codable, Equatable {
    static let range = 4.6
    static let travel = 0.56
    static let duration = 2.0
    let origin: Int
    let start: Double
    let instant: Bool
    var end: Double { start + (instant ? 0 : Self.travel) + Self.duration }

    func arrival(_ x: Double, _ y: Double, _ n: Int) -> Double? {
        let distance = hypot(x - Double(origin % n), y - Double(origin / n))
        guard distance <= Self.range else { return nil }
        return instant ? start : start + distance * Self.travel / Self.range
    }
}

enum Outcome: String, Codable { case flying, escaped, lost }
enum Event { case step, bump, moth, pulse, finish, ignored }

struct Run: Codable, Equatable {
    let level: Int
    var cave: Cave
    var bat = 0
    var chirps = 12
    var echoes: [Echo] = []
    var outcome = Outcome.flying
    var score: Int { min(26, max(0, chirps)) * cave.passages.count }

    func lit(_ x: Double, _ y: Double, at time: Double) -> Bool {
        echoes.contains {
            guard let hit = $0.arrival(x, y, cave.side) else { return false }
            return time >= hit && time < hit + Echo.duration
        }
    }

    // Keep the last wave alive until it has had its chance to find the gate.
    var deadline: Double? {
        guard chirps == 0, outcome == .flying else { return nil }
        let n = cave.side
        return echoes.map { echo in
            if let hit = echo.arrival(Double(cave.exit % n), Double(cave.exit / n), n) {
                return hit + Echo.duration
            }
            return echo.start + (echo.instant ? 0 : Echo.travel)
        }.max() ?? -.infinity
    }

    mutating func settle(_ time: Double) {
        echoes.removeAll { time >= $0.end || time < $0.start }
        if let limit = deadline, time >= limit { outcome = .lost }
        if outcome != .flying { echoes.removeAll() }
    }

    mutating func act(_ direction: Flight?, at time: Double, instant: Bool = false) -> Event {
        settle(time)
        guard outcome == .flying else { return .ignored }
        let event: Event
        if let direction {
            if let cell = cave.step(bat, direction) {
                bat = cell
                if cell == cave.exit {
                    outcome = .escaped
                    event = .finish
                } else if cave.moths.remove(cell) != nil {
                    chirps += 2
                    event = .moth
                } else { event = .step }
            } else {
                chirps = max(0, chirps - 1)
                event = .bump
            }
        } else {
            guard chirps > 0 else { return .ignored }
            chirps -= 1
            echoes.append(Echo(origin: bat, start: time, instant: instant))
            event = .pulse
        }
        settle(time)
        return event
    }

    var valid: Bool {
        level > 0 && cave.side == Cave.size(for: level) && cave.valid &&
        cave.passages.indices.contains(bat) && !cave.moths.contains(bat) &&
        (0...12 + 2*(cave.side/2 - cave.moths.count)).contains(chirps) &&
        (outcome == .escaped) == (bat == cave.exit) && (outcome != .lost || chirps == 0) &&
        echoes.count <= 26 && echoes.allSatisfy { cave.passages.indices.contains($0.origin) && $0.start.isFinite }
    }
}

struct Journal: Codable, Equatable {
    var deepest = 0
    var muted = false
    var run: Run?
    var version = 1

    init() {}
    enum CodingKeys: String, CodingKey { case deepest, muted, run, version }
    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        let format = try data.decodeIfPresent(Int.self, forKey: .version) ?? 0
        guard (0...1).contains(format) else { throw LoadError.invalid }
        deepest = max(0, try data.decode(Int.self, forKey: .deepest))
        muted = try data.decodeIfPresent(Bool.self, forKey: .muted) ?? false
        run = try data.decodeIfPresent(Run.self, forKey: .run)
        if let run {
            guard run.valid else { throw LoadError.invalid }
            deepest = max(deepest, run.level)
        }
    }
    enum LoadError: Error { case invalid }
    func stored() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ text: String) throws -> Journal {
        try JSONDecoder().decode(Journal.self, from: Data(text.utf8))
    }

    mutating func enter() {
        guard run?.outcome != .flying else { return }
        var level = run?.level ?? 1
        if run?.outcome == .escaped && level < Int.max { level += 1 }
        var rng = SystemRandomNumberGenerator()
        run = Run(level: level, cave: Cave.generate(level: level, using: &rng))
        deepest = max(deepest, level)
    }
}

func levelText(_ level: Int) -> String {
    guard level >= 1000 else { return String(max(0,level)) }
    return level.formatted(.number.locale(Locale(identifier:"en_US")).notation(.compactName).precision(.significantDigits(1...2)))
}
