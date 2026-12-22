import Combine
import DockMagicKit
import Foundation

enum Sigil: String, Codable, CaseIterable {
    case flame = "Flame", tide = "Tide", stone = "Stone", wild = "Wild"
    static let deck: [Self] = [.flame, .tide, .stone]
    var prey: Self {
        switch self {
        case .flame: .stone
        case .stone: .tide
        case .tide: .flame
        case .wild: .wild
        }
    }
    func power(against other: Self, previous: Self?) -> Int {
        let edge = self != other && (self == .wild || prey == other)
        return 2 + (edge ? 1 : 0) - (previous == self ? 1 : 0)
    }
}

enum Rival: String, CaseIterable, Codable {
    case watcher = "The Watcher", echo = "The Echo", smith = "The Smith"
    var clue: String {
        switch self {
        case .watcher: "Often counters your last sigil"
        case .echo: "Often copies your last sigil"
        case .smith: "Favors Stone, even on repeats"
        }
    }
    func pick(_ hand: [Sigil], previous: Sigil?, roll: Int) -> Int {
        if let i = hand.firstIndex(of: .wild), roll < 72 { return i }
        if roll < 60 {
            switch self {
            case .watcher:
                if let s = previous, let i = hand.firstIndex(where: { $0.prey == s }) { return i }
            case .echo:
                if let s = previous, let i = hand.firstIndex(of: s) { return i }
            case .smith: return 2
            }
        }
        return roll % 3
    }
}

struct Clash: Equatable, Codable {
    let player, rival: Sigil
    let playerPower, rivalPower: Int
    let playerIndex, rivalIndex: Int
    var shift: Int { playerPower - rivalPower }
    var outcome: String {
        shift == 0 ? "No push" : "\(shift > 0 ? "You push" : "Rival pushes") \(abs(shift))"
    }
    var report: String {
        "\(player.rawValue) \(playerPower) vs \(rival.rawValue) \(rivalPower)   ·   \(outcome)"
    }
}

struct Duel: Codable, Equatable {
    enum Phase: String, Codable { case ready, playing, victory, defeat, draw }
    var phase = Phase.ready
    var rival = Rival.watcher
    var hand = Sigil.deck
    var enemy = Sigil.deck
    var committed = Int.random(in: 0..<3)
    var marker = 0
    var remaining = 120.0
    var last: Clash?
    var streak = 0
    var best = 0
    var ended: Bool { phase != .ready && phase != .playing }
    var time: String {
        let s = Int(remaining.rounded(.up))
        return String(format:"%d:%02d", s / 60, s % 60)
    }
    var result: String {
        switch phase {
        case .victory: "You won"
        case .defeat: "Rival won"
        case .draw: "Draw"
        default: ""
        }
    }
    init(rival: Rival = .watcher, streak: Int = 0, best: Int = 0) {
        self.rival = rival
        self.streak = streak
        self.best = best
        commit()
    }
    mutating func commit() {
        committed = rival.pick(enemy, previous: last?.player, roll: Int.random(in: 0..<100))
    }
    // Each slot belongs to one element. A wild occupies that slot for one play.
    static func refill(_ cards: inout [Sigil], index: Int, rare: Bool) {
        cards[index] = rare && !cards.contains(.wild) ? .wild : Sigil.deck[index]
    }
    mutating func play(_ i: Int, rare: Bool = Int.random(in: 1...12) == 1,
                       enemyRare: Bool = Int.random(in: 1...12) == 1) {
        guard !ended, hand.indices.contains(i) else { return }
        phase = .playing
        let a = hand[i], b = enemy[committed]
        let clash = Clash(player: a, rival: b, playerPower: a.power(against: b, previous: last?.player),
                          rivalPower: b.power(against: a, previous: last?.rival),
                          playerIndex: i, rivalIndex: committed)
        last = clash
        marker = min(5, max(-5, marker + clash.shift))
        if abs(marker) == 5 { finish(); return }
        Self.refill(&hand, index: i, rare: rare)
        Self.refill(&enemy, index: committed, rare: enemyRare)
        commit()
    }
    mutating func advance(_ seconds: Double) {
        guard phase == .playing, seconds > 0, seconds < 4 else { return }
        remaining = max(0, remaining - seconds)
        if remaining == 0 { finish() }
    }
    mutating func finish(concede: Bool = false) {
        guard phase == .playing else { return }
        if concede || marker < 0 {
            phase = .defeat
            streak = 0
        } else if marker > 0 {
            phase = .victory
            streak = min(999999, streak + 1)
            best = max(best, streak)
        } else { phase = .draw }
    }
    mutating func restart() {
        self = Duel(rival: rival, streak: streak, best: best)
    }
    mutating func cycle(_ offset: Int) {
        guard phase == .ready else { return }
        let all = Rival.allCases
        rival = all[((all.firstIndex(of: rival) ?? 0) + offset + all.count) % all.count]
        commit()
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func decode(_ value: String) throws -> Duel {
        let d = try JSONDecoder().decode(Duel.self, from: Data(value.utf8))
        func legal(_ cards: [Sigil]) -> Bool {
            cards.count == 3 && Set(cards).count == 3 &&
                cards.enumerated().allSatisfy { $1 == .wild || $1 == Sigil.deck[$0] }
        }
        guard legal(d.hand), legal(d.enemy), (0..<3).contains(d.committed),
              (-5...5).contains(d.marker), (0...120).contains(d.remaining),
              (0...999999).contains(d.best), (0...d.best).contains(d.streak),
              d.ended || (abs(d.marker) < 5 && d.remaining > 0)
        else { throw CocoaError(.coderReadCorrupt) }
        return d
    }
}

@MainActor final class DuelStore: ObservableObject {
    static let shared = DuelStore()
    enum Status { case loading, ready, failed }
    @Published var status = Status.loading
    @Published var game = Duel()
    @Published var saveFailed = false
    private var pending: Task<Void, Never>?
    private var tick: Date?
    private let key = "duel-v1"
    private init() { load() }
    func load() {
        status = .loading
        Task {
            do {
                if let saved = try await DM.storageGet(key) { game = try Duel.decode(saved) }
                status = .ready
            } catch { status = .failed }
        }
    }
    func save() {
        guard status == .ready else { return }
        let previous = pending, current = game
        pending = Task {
            await previous?.value
            do {
                try await DM.storageSet(key, current.encoded())
                if saveFailed { saveFailed = false }
            } catch { saveFailed = true }
        }
    }
    func resume() { tick = Date() }
    func pause() {
        update()
        tick = nil
        if game.phase == .playing { save() }
    }
    func update() {
        guard let before = tick, game.phase == .playing else { return }
        let now = Date()
        tick = now
        let old = Int(game.remaining / 5)
        game.advance(now.timeIntervalSince(before))
        if game.ended || Int(game.remaining / 5) != old { save() }
    }
}
