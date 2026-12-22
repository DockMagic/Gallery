import Foundation
import DockMagicKit
import Combine

// Scanline union. Integrate intersection over union so that extra shadow costs
// as much as missing shadow and overlapping pieces never count twice.
struct Mask {
    struct Span { let left: Double; var right: Double }
    var rows = [[Span]](repeating: [], count: 160)
    var area = 0.0

    init(_ polygons: [[CGPoint]]) {
        for points in polygons {
            let ys = points.map(\.y)
            let first = max(0,Int((ys.min()!+5)*16))
            let last = min(rows.count,Int(ceil((ys.max()!+5)*16)))
            guard first < last else { continue }
            var hits: [Double] = []
            for i in first..<last {
                let y = (Double(i)+0.5)/16-5
                hits.removeAll(keepingCapacity: true)
                var a = points.last!
                for b in points {
                    if (a.y > y) != (b.y > y) {
                        hits.append(a.x + (y-a.y)*(b.x-a.x)/(b.y-a.y))
                    }
                    a = b
                }
                hits.sort()
                for j in stride(from: 1, to: hits.count, by: 2) {
                    rows[i].append(Span(left: hits[j-1], right: hits[j]))
                }
            }
        }
        for i in rows.indices where !rows[i].isEmpty {
            var merged: [Span] = []
            for span in rows[i].sorted(by: { $0.left < $1.left }) {
                if let end = merged.last?.right, end >= span.left {
                    merged[merged.count-1].right = max(end,span.right)
                } else { merged.append(span) }
            }
            for span in merged { area += span.right-span.left }
            rows[i] = merged
        }
    }

    func match(_ other: Mask) -> Int {
        var shared = 0.0
        for i in rows.indices {
            for a in rows[i] {
                for b in other.rows[i] {
                    shared += max(0, min(a.right,b.right)-max(a.left,b.left))
                }
            }
        }
        let total = area + other.area - shared
        guard total > 0 else { return 0 }
        if total-shared < 0.000001 { return 100 }
        return min(99,Int((100*shared/total).rounded()))
    }
}

struct Game: Codable, Equatable {
    var level = 0
    var stars: Set<Int> = []
    var boards: [Int:[Pose]] = [:]
    var puzzle: Puzzle { Puzzle.all[level] }
    var poses: [Pose] { boards[level] ?? puzzle.start }
    var score: Int { puzzle.score(poses) }

    mutating func set(_ index: Int, _ pose: Pose) {
        var next = poses
        next[index] = puzzle.blocks[index].settled(pose)
        boards[level] = next
        if score == 100 { stars.insert(level) }
    }

    mutating func hint() -> Int? {
        guard score != 100 else { return nil }
        let current = poses
        // A rectangle can already be home after a half turn.
        guard let i = current.indices.first(where: { index in
            let block = puzzle.blocks[index]
            if current[index] == block.home { return false }
            let placed = block.polygon(current[index])
            let wanted = block.polygon(block.home)
            guard let start = placed.firstIndex(of:wanted[0]) else { return true }
            return wanted.indices.contains { placed[($0+start)%placed.count] != wanted[$0] }
        }) else { return nil }
        set(i, puzzle.blocks[i].home)
        return i
    }

    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func restore(_ string: String?) -> Game {
        guard let string, var g = try? JSONDecoder().decode(Game.self, from: Data(string.utf8)) else { return Game() }
        let levels = Puzzle.all.indices
        if !levels.contains(g.level) { g.level = 0 }
        g.stars = g.stars.filter { levels.contains($0) }
        g.boards = g.boards.filter { index, poses in
            guard levels.contains(index) else { return false }
            let blocks = Puzzle.all[index].blocks
            return blocks.count == poses.count && zip(blocks,poses).allSatisfy { b,p in
                (0..<4).contains(p.turn) && b.settled(p) == p
            }
        }
        return g
    }
}

final class Play: ObservableObject {
    static let shared = Play()
    @Published var game = Game()
    @Published var ready = false
    @Published var failed = false
    private var saving = false
    private var pending: String?

    private init() { Task { await load() } }

    @MainActor func load() async {
        failed = false
        do {
            game = Game.restore(try await DM.storageGet("shadowMatch1"))
            ready = true
        } catch { failed = true }
    }

    @MainActor func update(_ next: Game) {
        guard ready, game != next else { return }
        game = next
        pending = next.encoded
        guard !saving else { return }
        saving = true
        Task {
            while let value = pending {
                pending = nil
                do {
                    try await DM.storageSet("shadowMatch1",value)
                    failed = false
                } catch { failed = true }
            }
            saving = false
        }
    }
}
