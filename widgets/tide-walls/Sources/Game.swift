import SwiftUI
import DockMagicKit

struct Wave: Codable, Equatable {
    let lane, power: Int
}

struct Beach: Codable, Equatable {
    var version: Int? = 1
    var best: Int?
    var waves = [Wave]()
    var cells = Array(repeating: 1, count: 15)
    var placements = [Int]()
    var round = 0
    var lost = false
    var started: Date?
    var playing: Bool { !lost && waves.indices.contains(round) }
    var next: Wave? { playing ? waves[round] : nil }
    var blocks: Int { cells.reduce(0,+) }
    var record: String { "Best " + (best.map(String.init) ?? "—") }

    mutating func start(now: Date = Date()) {
        guard !playing else { return }
        self = Beach(best: best)
        started = now
        // Each consecutive pair can be defended even on bare sand.
        for _ in 0..<5 {
            let p = Int.random(in: 3...4)
            for power in [p,8-p] {
                waves.append(Wave(lane: Int.random(in: 0..<5), power: power))
            }
        }
    }

    mutating func add(_ i: Int) {
        guard playing, cells.indices.contains(i), placements.count < 4, cells[i] < 4 else { return }
        cells[i] += 1
        placements.append(i)
    }
    mutating func undo() {
        guard playing, let i = placements.popLast() else { return }
        cells[i] -= 1
    }
    mutating func hit() {
        guard let wave = next else { return }
        var remaining = wave.power
        for row in 0..<3 where remaining > 0 {
            let i = row*5 + wave.lane
            let damage = min(cells[i],remaining)
            cells[i] -= damage
            remaining -= damage
            for lane in [wave.lane-1,wave.lane+1] where (0..<5).contains(lane) {
                let j = row*5 + lane
                cells[j] = max(0,cells[j]-remaining/2)
            }
        }
        placements.removeAll()
        lost = remaining > 0
        round += 1
        if !lost && round == 10 { best = max(best ?? 0,blocks) }
    }

    enum Problem: Error { case invalid }
    func save() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ raw: String?) throws -> Beach {
        guard let raw else { return Beach() }
        if let old = Int(raw), (0...60).contains(old) { return Beach(best: old) }
        let b = try JSONDecoder().decode(Beach.self,from: Data(raw.utf8))
        guard (0...1).contains(b.version ?? 0), (0...60).contains(b.best ?? 0),
              b.cells.count == 15, b.cells.allSatisfy({ (0...4).contains($0) }),
              b.waves.isEmpty || b.waves.count == 10,
              b.waves.allSatisfy({ (0..<5).contains($0.lane) && (1...12).contains($0.power) }),
              (0...b.waves.count).contains(b.round), !b.lost || b.round > 0,
              b.placements.count <= 4, b.playing || b.placements.isEmpty,
              b.placements.allSatisfy({ b.cells.indices.contains($0) }) else { throw Problem.invalid }
        for i in b.cells.indices where b.placements.filter({ $0 == i }).count > b.cells[i] { throw Problem.invalid }
        return b
    }
}

@MainActor final class Shore: ObservableObject {
    static let shared = Shore()
    @Published var game = Beach()
    enum State { case loading, ready, failed, unsaved }
    @Published var state = State.loading
    private var writing = false
    private let key = "tide-walls.game"
    private init() { load() }
    func load() {
        state = .loading
        Task {
            do {
                game = try Beach.read(try await DM.storageGet(key))
                state = .ready
            } catch { state = .failed }
        }
    }
    func update(_ action: (inout Beach)->Void) {
        guard state == .ready || state == .unsaved else { return }
        action(&game)
        if writing { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while true {
                    let snapshot = game
                    try await DM.storageSet(key,try snapshot.save())
                    if snapshot == game { break }
                }
                state = .ready
            } catch { state = .unsaved }
        }
    }
    func face(_ preview: Bool, _ phase: PreviewState, _ example: String?) -> (Beach, State) {
        guard preview else { return (game,state) }
        if phase == .empty { return (Beach(),.ready) }
        if phase == .failed { return (Beach(),.failed) }
        if phase == .loading { return (Beach(),.loading) }
        var b = Beach(best: 14)
        b.waves = Array(repeating: Wave(lane: 2,power: 4),count:10)
        b.waves[4] = Wave(lane: 4,power: 3)
        b.waves[5] = Wave(lane: 1,power: 5)
        b.round = 3
        b.cells = [0,1,2,0,1, 1,0,1,1,3, 1,1,1,0,4]
        if example == "Victory" { b.round = 10; b.cells[14] = 1; b.cells[9] = 2 }
        if example == "Defeat" { b.cells[2] = 0; b.hit() }
        return (b,.ready)
    }
}
