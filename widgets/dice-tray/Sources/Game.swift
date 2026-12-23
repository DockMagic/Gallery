import Foundation
import Combine
import DockMagicKit

let kinds = [4, 6, 8, 10, 12, 20]
typealias Point = SIMD2<Double>

struct Die: Codable, Equatable {
    var sides: Int
    var value = 0
    var held = false
    var point = Point.zero
    var yaw = 0.0
}

struct ThrowRecord: Codable, Equatable {
    let when: Date
    let dice: [Die]
    var total: Int { dice.reduce(0) { $0 + $1.value } }
    var timestamp: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy  ·  h:mm a"
        return formatter.string(from: when)
    }
}

struct DiceSet: Codable, Equatable {
    var name: String
    var sides: [Int]
}

func formula(_ sides: [Int]) -> String {
    kinds.compactMap { k in
        let count = sides.filter { $0 == k }.count
        return count > 0 ? "\(count)d\(k)" : nil
    }.joined(separator: " + ")
}

struct Game: Codable, Equatable {
    static let limit = 15
    static let historyLimit = 80
    static let setLimit = 40
    var dice: [Die] = []
    var history: [ThrowRecord] = []
    var sets: [DiceSet] = []
    var draft = ""
    var last: Int? { history.first?.total }
    var unlocked: Int { dice.filter { !$0.held }.count }
    var name: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    var existing: Int? { sets.firstIndex { $0.name.lowercased() == name.lowercased() } }
    var canSave: Bool { !dice.isEmpty && !name.isEmpty && (sets.count < Self.setLimit || existing != nil) }

    init(_ sides: [Int] = [6,8,12,20]) { select(sides) }

    mutating func select(_ sides: [Int]) {
        guard sides.count <= Self.limit, sides.allSatisfy(kinds.contains) else { return }
        dice = sides.map { Die(sides: $0) }
        Table.arrange(&dice)
    }

    mutating func change(_ kind: Int, by delta: Int) {
        guard kinds.contains(kind) else { return }
        if delta == 1, dice.count < Self.limit { dice.append(Die(sides: kind)) }
        else if delta == -1, let i = dice.lastIndex(where: { $0.sides == kind && !$0.held }) {
            dice.remove(at: i)
        } else { return }
        Table.arrange(&dice)
    }

    mutating func hold(_ index: Int) {
        guard dice.indices.contains(index), dice[index].value > 0 else { return }
        dice[index].held.toggle()
    }

    mutating func saveSet() {
        guard canSave else { return }
        if let i = existing { sets.remove(at: i) }
        sets.insert(DiceSet(name: name, sides: dice.map(\.sides)), at: 0)
        draft = ""
    }

    mutating func roll(_ velocity: Point, at date: Date = Date()) -> [Frame] {
        guard unlocked > 0 else { return [] }
        let frames = Table.throwDice(dice, velocity)
        guard let end = frames.last else { return [] }
        for i in dice.indices where !dice[i].held {
            dice[i].point = end[i].p
            dice[i].yaw = end[i].yaw
            dice[i].value = Int.random(in: 1...dice[i].sides)
        }
        history.insert(ThrowRecord(when: date, dice: dice), at: 0)
        history = Array(history.prefix(Self.historyLimit))
        return frames
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func restore(_ raw: String?) throws -> Game {
        guard let raw else { return Game() }
        var g = try JSONDecoder().decode(Game.self, from: Data(raw.utf8))
        func valid(_ dice: [Die], rolled: Bool) -> Bool {
            guard dice.count <= limit, !rolled || !dice.isEmpty else { return false }
            let r = Table.radius(dice.count)
            return dice.allSatisfy { d in
                kinds.contains(d.sides) && ((rolled || d.held ? 1 : 0)...d.sides).contains(d.value)
                && abs(d.yaw) < 100 && (r...Table.width-r).contains(d.point.x)
                && (r...Table.height-r).contains(d.point.y)
            }
        }
        guard valid(g.dice, rolled: false), g.history.count <= historyLimit,
              g.history.allSatisfy({ valid($0.dice, rolled: true) }),
              g.sets.count <= setLimit, g.draft.count <= 28,
              g.sets.allSatisfy({ !$0.name.isEmpty && $0.name.count <= 28 && (1...limit).contains($0.sides.count) && $0.sides.allSatisfy(kinds.contains) })
        else { throw CocoaError(.coderReadCorrupt) }
        Table.repairLayout(&g.dice)
        return g
    }

    static var example: Game {
        var g = Game()
        for (i,n) in [5, 7, 11, 18].enumerated() { g.dice[i].value = n }
        g.dice[1].held = true
        g.sets = [DiceSet(name:"Attack", sides:[20,6,6]), DiceSet(name:"Healing", sides:[8,8,4])]
        g.history = [ThrowRecord(when: Date(timeIntervalSince1970: 1768043400), dice:g.dice)]
        return g
    }
}

struct Playback {
    var frames: [Frame]
    var start: Date
    var previous: [Die]
}

final class TrayStore: ObservableObject {
    static let shared = TrayStore()
    @Published private(set) var game = Game()
    @Published private(set) var playback: Playback?
    @Published private(set) var ready = false
    @Published private(set) var failed = false
    @Published private(set) var unsaved = false
    private var revision = 0
    private var writing = false
    private let key = "felt-tray-1"

    private init() { Task { await load() } }
    @MainActor func load() async {
        failed = false
        do {
            game = try Game.restore(try await DM.storageGet(key))
            ready = true
        } catch { failed = true }
    }

    @MainActor func edit(_ update: (inout Game) -> Void) {
        guard ready, playback == nil else { return }
        var next = game
        update(&next)
        game = next
        persist()
    }

    // Serialize writes and coalesce changes made while storage is busy.
    @MainActor func persist() {
        revision += 1
        guard !writing else { return }
        writing = true
        Task {
            while true {
                let saving = revision
                do {
                    try await DM.storageSet(key, game.encoded())
                    unsaved = false
                } catch { unsaved = true }
                if saving == revision { break }
            }
            writing = false
        }
    }

    @MainActor func roll(_ impulse: Point, reduced: Bool) {
        guard ready, playback == nil, game.unlocked > 0 else { return }
        var next = game
        let frames = next.roll(impulse)
        if !reduced {
            playback = Playback(frames: frames, start: Date(), previous: game.dice)
            Task {
                try? await Task.sleep(for: .seconds(Double(frames.count) / Table.fps))
                playback = nil
            }
        }
        game = next
        persist()
    }
}
