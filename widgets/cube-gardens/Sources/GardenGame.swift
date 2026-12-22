import Foundation
import DockMagicKit
import Combine

enum PlantTool: Equatable {
    case grow, pencil(Int), erase
}

struct GardenGame: Codable, Equatable {
    let n: Int
    let seed: Int
    // Positive entries are heights, negative entries are pencil bit sets.
    private(set) var beds: [Int]
    private struct Edit: Codable, Equatable {
        let index: Int
        let previous: Int
    }
    private var history: [Edit] = []
    var canUndo: Bool { !history.isEmpty }
    var planted: Int { beds.filter { $0 > 0 }.count }

    init(_ size: Int, seed: Int) {
        n = size
        self.seed = seed
        beds = Array(repeating: 0, count: n*n)
    }

    var valid: Bool {
        guard (4...6).contains(n), (0...999_999_999).contains(seed),
              beds.count == n*n, history.count <= 512 else { return false }
        let range = (1 - (1 << n))...n
        return beds.allSatisfy(range.contains) && history.allSatisfy {
            beds.indices.contains($0.index) && range.contains($0.previous)
        }
    }

    var answer: [Int] {
        let bank = GardenBank.boards[n-4]
        let source = bank[seed % bank.count].compactMap(\.wholeNumberValue)
        let symmetry = (seed / bank.count) % 8
        return beds.indices.map { i in
            let r = symmetry & 1 == 0 ? i/n : n-1-i/n
            let c = symmetry & 2 == 0 ? i%n : n-1-i%n
            return source[symmetry & 4 == 0 ? r*n+c : c*n+r]
        }
    }

    // Edges in clockwise order, beginning on the upper right.
    func line(_ clue: Int) -> [Int] {
        let offset = clue % n
        return (0..<n).map { step -> Int in
            switch clue / n {
            case 0: return step*n + offset
            case 1: return offset*n + n-1-step
            case 2: return (n-1-step)*n + offset
            default: return offset*n + step
            }
        }
    }

    func visible(_ clue: Int, in heights: [Int]) -> [Int] {
        var tallest = 0
        return line(clue).filter { i in
            guard heights[i] > tallest else { return false }
            tallest = heights[i]
            return true
        }
    }

    var clues: [Int] {
        let solution = answer
        return (0..<4*n).map { visible($0, in: solution).count }
    }

    var mistakes: Set<Int> {
        let solution = answer
        return Set(beds.indices.filter { beds[$0] > 0 && beds[$0] != solution[$0] })
    }
    var solved: Bool { planted == beds.count && beds == answer }

    mutating func play(_ index: Int, _ tool: PlantTool) {
        guard beds.indices.contains(index) else { return }
        let old = beds[index]
        let new: Int
        switch tool {
        case .grow: new = (max(0, old) + 1) % (n+1)
        case .erase: new = 0
        case .pencil(let value):
            guard old <= 0, (1...n).contains(value) else { return }
            new = -((-old) ^ (1 << (value-1)))
        }
        guard new != old else { return }
        history.append(Edit(index: index, previous: old))
        if history.count > 512 { history.removeFirst() }
        beds[index] = new
    }

    mutating func undo() {
        if let edit = history.popLast() { beds[edit.index] = edit.previous }
    }

    static func preview(_ example: String?, empty: Bool) -> GardenGame {
        let size = example == "Pencil" ? 6 : example == "Sightline" ? 5 : 4
        var game = GardenGame(size, seed: 0)
        guard !empty else { return game }
        let solution = game.answer
        for i in solution.indices {
            if example == "Solved" || ![1,4,6,8,11,13,14,18,21,27,29,32,35].contains(i) {
                for _ in 0..<solution[i] { game.play(i, .grow) }
            } else if i == 6 || example == "Pencil" {
                let options = example == "Pencil" && i == 6 ? Array(1...size) : [solution[i],solution[i] % size + 1]
                for v in options { game.play(i, .pencil(v)) }
            }
        }
        if example == "Check" { game.play(0, .grow) }
        return game
    }
}

struct GardenBook: Codable {
    var size = 4
    var daily = false
    private(set) var day: Int
    private var games: [GardenGame]

    static func localDay(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        // Count local civil dates from 0001-01-01, independent of historical
        // calendar cutovers and the number of hours in this particular day.
        let wallTime = date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))
        return Int(floor(wallTime / 86400)) + 719163
    }
    static func dailyGame(_ size: Int, day: Int) -> GardenGame {
        GardenGame(size, seed: (day * 137 + size * 23) % (GardenBank.boards[size-4].count * 8))
    }

    init(day: Int = localDay()) {
        self.day = day
        games = (4...6).map { GardenGame($0, seed: 0) } +
            (4...6).map { Self.dailyGame($0, day: day) }
    }

    private var slot: Int { size - 4 + (daily ? 3 : 0) }
    var current: GardenGame {
        get { games[slot] }
        set { games[slot] = newValue }
    }

    mutating func rollover(_ today: Int) {
        guard today != day else { return }
        day = today
        for n in 4...6 { games[n-1] = Self.dailyGame(n, day: day) }
    }

    mutating func fresh() {
        guard !daily else { return }
        let count = GardenBank.boards[size-4].count * 8
        let next = (current.seed + 137) % count
        current = GardenGame(size, seed: next)
    }

    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func restore(_ data: String) throws -> GardenBook {
        let b = try JSONDecoder().decode(Self.self, from: Data(data.utf8))
        guard (4...6).contains(b.size), (1...9_999_999).contains(b.day), b.games.count == 6,
              b.games.enumerated().allSatisfy({ i,g in
                  g.valid && g.n == 4+i%3 && (i < 3 || g.seed == dailyGame(g.n, day: b.day).seed)
              }) else { throw CocoaError(.fileReadCorruptFile) }
        return b
    }
}

@MainActor final class GardenModel: ObservableObject {
    static let shared = GardenModel()
    @Published private(set) var book = GardenBook()
    @Published private(set) var ready = false
    @Published private(set) var failed = false
    private let key = "height-garden-v1"
    private var observers = Set<AnyCancellable>()
    private var saving = false
    private var dirty = false

    private init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.syncDay() }.store(in: &observers)
        }
        retry()
    }

    func retry() {
        failed = false
        if ready { save(); return }
        Task {
            do {
                if let saved = try await DM.storageGet(key) { book = try GardenBook.restore(saved) }
                ready = true
                syncDay()
            } catch { failed = true }
        }
    }

    func syncDay() {
        let day = GardenBook.localDay()
        if ready && day != book.day { update { $0.rollover(day) } }
    }

    func update(_ edit: (inout GardenBook) -> Void) {
        guard ready else { return }
        var next = book
        edit(&next)
        book = next
        save()
    }

    // Coalesce rapid clicks, keeping writes in order.
    private func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, book.encode())
                    failed = false
                } catch { failed = true }
            }
        }
    }
}
