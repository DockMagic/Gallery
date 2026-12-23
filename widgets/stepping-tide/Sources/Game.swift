import Foundation
import SwiftUI
import DockMagicKit

struct Position: Hashable {
    var x = 0
    var tide: Int
}

struct Crossing {
    // Digits are stone. Letters a through e are rafts with supports 0 through 4.
    let deck: [Character]
    let start: Position
    init(_ water: Int, _ layout: String) {
        deck = Array(layout)
        start = Position(tide: water)
    }
    static let all = [
        Crossing(0,"1a3a2"), Crossing(3,"0a2b4"), Crossing(1,"4b2a0"),
        Crossing(4,"1ca3a1"), Crossing(0,"2b4a2a0"), Crossing(2,"0a2c4b1"),
        Crossing(1,"3ab1a4a2"), Crossing(4,"2c4a1ba3"), Crossing(0,"1a4ca0a2"),
        Crossing(3,"4a0b3ac1"), Crossing(2,"0a3b1a4c2"), Crossing(1,"2c4b0a3a0"),
        Crossing(4,"1ab4a0ac4"), Crossing(0,"4ca1a4ba0"), Crossing(2,"0a4b1ca4a1"),
        Crossing(4,"0ba3c1a4a0"), Crossing(0,"4b0ac4a0a3"), Crossing(3,"1a4ca0a4b1"),
        Crossing(0,"4ca0b4a1a4a0"), Crossing(4,"0a4ba0ac4a0a4")
    ]
    func base(_ i: Int) -> Int {
        guard deck.indices.contains(i) else { return 0 }
        return deck[i].wholeNumberValue ?? Array("abcde").firstIndex(of: deck[i]) ?? 0
    }
    func height(_ i: Int, _ water: Double) -> Double {
        guard deck.indices.contains(i) else { return 0 }
        return max(Double(base(i)), deck[i].isNumber ? 0 : water)
    }
    func move(_ p: Position, _ action: Character) -> Position? {
        guard deck.indices.contains(p.x), p.x < deck.count-1, (0...4).contains(p.tide) else { return nil }
        var q = p
        switch action {
        case "u": q.tide += 1
        case "d": q.tide -= 1
        case "l": q.x -= 1
        case "r": q.x += 1
        default: return nil
        }
        guard (0...4).contains(q.tide), deck.indices.contains(q.x),
              abs(height(p.x,Double(p.tide))-height(q.x,Double(q.tide))) <= 1 else { return nil }
        return q
    }
    func solve() -> String? {
        var seen: Set = [start]
        var queue = [(start,"")]
        var i = 0
        while i < queue.count {
            let (p,path) = queue[i]
            i += 1
            if p.x == deck.count-1 { return path }
            for a in "rudl" {
                if let q = move(p,a), seen.insert(q).inserted { queue.append((q,path+String(a))) }
            }
        }
        return nil
    }
    static let targets = all.map { $0.solve()?.count ?? 0 }
}

struct Game: Codable {
    var level = 0
    var paths = [String](repeating:"",count: Crossing.all.count)
    var scores = [Int](repeating:0,count: Crossing.all.count)
    var board: Crossing { Crossing.all[level] }
    var path: String { paths[level] }
    var position: Position { path.reduce(board.start) { board.move($0,$1) ?? $0 } }
    var won: Bool { position.x == board.deck.count-1 }
    mutating func select(_ i: Int) {
        if Crossing.all.indices.contains(i) { level = i }
    }
    mutating func play(_ a: Character) {
        switch a {
        case "z": _ = paths[level].popLast()
        case "s": paths[level] = ""
        default:
            guard path.utf8.count < 10000, let next = board.move(position,a) else { return }
            paths[level].append(a)
            if next.x == board.deck.count-1 {
                let count = path.count
                if scores[level] == 0 || scores[level] > count { scores[level] = count }
            }
        }
    }
    func saved() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw: String?) throws -> Game {
        guard let raw else { return Game() }
        struct Archive: Decodable { var level: Int?; var paths: [String]?; var scores: [Int]? }
        let old = try JSONDecoder().decode(Archive.self,from: Data(raw.utf8))
        var g = Game()
        guard let index = old.level, Crossing.all.indices.contains(index) else { throw CocoaError(.fileReadCorruptFile) }
        for (i,score) in (old.scores ?? []).enumerated() where Crossing.all.indices.contains(i) {
            if (Crossing.targets[i]...10000).contains(score) { g.scores[i] = score }
        }
        for (i,path) in (old.paths ?? []).enumerated() where Crossing.all.indices.contains(i) {
            guard path.utf8.count <= 10000 else { throw CocoaError(.fileReadCorruptFile) }
            g.select(i)
            var p = g.board.start
            for a in path {
                guard let next = g.board.move(p,a) else { throw CocoaError(.fileReadCorruptFile) }
                p = next
            }
            g.paths[i] = path
        }
        g.select(index)
        return g
    }
}

final class Lagoon: ObservableObject {
    static let shared = Lagoon()
    @Published var game = Game()
    @Published var ready = false
    @Published var error = false
    private var busy = false
    private let key = "stepping-tide-v1"
    @MainActor func load() async {
        guard !busy, !ready else { return }
        busy = true
        do {
            game = try Game.read(try await DM.storageGet(key))
            ready = true
            error = false
        } catch { self.error = true }
        busy = false
    }
    @MainActor func save() {
        guard ready, !busy else { return }
        busy = true
        Task {
            do {
                while true {
                    let snapshot = try game.saved()
                    try await DM.storageSet(key,snapshot)
                    if try game.saved() == snapshot { break }
                }
                error = false
            } catch { self.error = true }
            busy = false
        }
    }
}
