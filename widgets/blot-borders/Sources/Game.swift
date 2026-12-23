import SwiftUI
import DockMagicKit

struct Drop: Codable, Equatable {
    let at, size: Int
}
struct Front {
    let distance, parent: Int
}
struct Sheet {
    static let holes = [12,25,37,43,55,68]
    var cells = (0..<81).map { holes.contains($0) ? -1 : 0 }
    var stock = [[4,4,4],[4,4,4]]
    var moves = [Drop]()
    var wave = [Int:Front]()
    var turn = 1
    var done: Bool { turn == 0 }
    func score(_ who: Int) -> Int { cells.filter{$0 == who}.count }
    var result: String { "\(score(1))–\(score(2))" }
    var available: [Int] { done ? [] : (1...3).filter { stock[turn-1][$0-1] > 0 } }
    func spread(_ d: Drop) -> [Int:Front] {
        guard cells.indices.contains(d.at), cells[d.at] == 0, available.contains(d.size) else { return [:] }
        var seen = [d.at:Front(distance:0,parent:d.at)]
        var queue = [d.at]
        for step in 1...d.size {
            var next = [Int]()
            for i in queue {
                for j in [i-9,i+9,i-1,i+1] where cells.indices.contains(j) && abs(i%9-j%9) <= 1 {
                    if seen[j] == nil && (cells[j] == 0 || cells[j] == turn) {
                        seen[j] = Front(distance:step,parent:i)
                        next.append(j)
                    }
                }
            }
            queue = next
        }
        return seen.filter { cells[$0.key] == 0 }
    }
    @discardableResult mutating func play(_ d: Drop) -> Bool {
        let fresh = spread(d)
        guard !fresh.isEmpty else { return false }
        wave = fresh
        for i in fresh.keys { cells[i] = turn }
        moves.append(d)
        stock[turn-1][d.size-1] -= 1
        turn = 3-turn
        if available.isEmpty { turn = 3-turn }
        if available.isEmpty || !cells.contains(0) { turn = 0 }
        return true
    }
    func best() -> Drop? {
        var top: Drop?
        var high = 0
        for s in available {
            for i in cells.indices where cells[i] == 0 {
                let d = Drop(at:i,size:s)
                let n = spread(d).count
                if n > high { high = n; top = d }
            }
        }
        return top
    }
    static func replay(_ log: [Drop]) -> Sheet? {
        var sheet = Sheet()
        guard log.count <= 24 else { return nil }
        for d in log where !sheet.play(d) { return nil }
        return sheet
    }
}
struct Match {
    var board = Sheet()
    var previous: Sheet?
    var local = false
    var last: Sheet? { board.done ? board : previous }
    var cpu: Bool { !local && board.turn == 2 }
    func canSwitch(to shared: Bool) -> Bool { shared != local }
    mutating func restart(_ shared: Bool) {
        previous = last
        board = Sheet()
        local = shared
    }
    mutating func undo() {
        var log = board.moves
        guard !log.isEmpty else { return }
        log.removeLast()
        if !local && !log.count.isMultiple(of:2) { log.removeLast() }
        if let old = Sheet.replay(log) { board = old }
    }
    struct Record: Codable {
        var moves: [Drop]
        var previous: [Drop]?
        var local: Bool?
    }
    func save() -> String? {
        guard let data = try? JSONEncoder().encode(Record(moves:board.moves,previous:previous?.moves,local:local)) else { return nil }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw: String) -> Match? {
        guard let record = try? JSONDecoder().decode(Record.self,from:Data(raw.utf8)),
              let game = Sheet.replay(record.moves) else { return nil }
        var match = Match(board:game,local:record.local ?? false)
        if let log = record.previous {
            guard let old = Sheet.replay(log), old.done else { return nil }
            match.previous = old
        }
        return match
    }
    static func sample(_ shared: Bool) -> Match {
        var m = Match()
        while let d = m.board.best() { m.board.play(d) }
        if shared { return Match(board:m.board,local:true) }
        m.restart(false)
        for d in [Drop(at:29,size:2),Drop(at:51,size:3),Drop(at:14,size:1),Drop(at:63,size:2)] { m.board.play(d) }
        return m
    }
}

@MainActor final class Inkwell: ObservableObject {
    static let shared = Inkwell()
    @Published var match = Match()
    @Published var failed = false
    @Published var busy = false
    @Published var stamp = 0
    let key = "blot-borders.moves"
    @Published var loading = true
    var writes: Task<Void,Never>?
    @Published var writeError = false
    init() { restore() }
    func restore() {
        loading = true
        failed = false
        Task {
            defer { loading = false }
            do {
                if let raw = try await DM.storageGet(key) {
                    if let saved = Match.read(raw) { match = saved }
                    else { failed = true }
                }
            } catch { failed = true }
        }
    }
    func commit(_ m: Match) {
        guard let raw = m.save() else { failed = true; return }
        let prior = writes
        writes = Task {
            await prior?.value
            do { try await DM.storageSet(key,raw) }
            catch { writeError = true; failed = true }
        }
        writeError = false
        match = m
        failed = false
    }
    func drop(_ d: Drop, reduced: Bool) {
        guard !loading, !busy, !failed else { return }
        var m = match
        guard m.board.play(d) else { return }
        busy = true
        commit(m)
        stamp += 1
        Task {
            try? await Task.sleep(for:.milliseconds(reduced ? 220 : m.board.dryAt * 200 + 30))
            busy = false
            respond(reduced)
        }
    }
    func respond(_ reduced: Bool) {
        if !busy && match.cpu, let d = match.board.best() { drop(d,reduced:reduced) }
    }
}
