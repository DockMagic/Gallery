import Foundation
import DockMagicKit
import SwiftUI

// Signed answers: positive is heavy. Signed outcomes: positive is left down.
struct Reading: Codable, Equatable {
    var left: [Int]
    var right: [Int]
    var result: Int
    var label: String { result == 0 ? "Balanced" : result > 0 ? "Left down" : "Right down" }
    func outcome(_ answer: Int) -> Int {
        let side = left.contains(abs(answer)) ? 1 : right.contains(abs(answer)) ? -1 : 0
        return ((left.count - right.count) * 10 + side * answer.signum()).signum()
    }
}

struct Assay: Codable {
    var count = 12
    var solved = 0
    var streak = 0
    var lastSolved: Date?
    var history: [Reading] = []
    var left: [Int] = []
    var right: [Int] = []
    var guess: Int?
    var showing = false
    var coins: [Int] { [8,9,12].contains(count) ? Array(1...count) : [] }
    var possible: [Int] {
        coins.flatMap { [$0, -$0] }.filter { a in history.allSatisfy { $0.outcome(a) == $0.result } }
    }
    var won: Bool { guess != nil && possible == [guess ?? 0] }
    var truth: Int? { possible.first { $0 != guess } ?? possible.first }
    var editable: Bool { guess == nil && history.count < 3 && !showing }
    var canWeigh: Bool { editable && !left.isEmpty && !right.isEmpty }
    mutating func place(_ coin: Int, _ side: Int) {
        guard editable, coins.contains(coin), (-1...1).contains(side) else { return }
        left.removeAll { $0 == coin }
        right.removeAll { $0 == coin }
        if side == 1 { left.append(coin) }
        if side == -1 { right.append(coin) }
    }
    mutating func weigh() {
        guard canWeigh else { return }
        var r = Reading(left:left.sorted(),right:right.sorted(),result:0)
        let groups = Dictionary(grouping: possible, by:r.outcome)
        guard let best = [0,1,-1].max(by:{ (groups[$0]?.count ?? 0) < (groups[$1]?.count ?? 0) }),
              groups[best] != nil else { return }
        r.result = best
        history.append(r)
        showing = true
    }
    mutating func clear() {
        guard guess == nil else { return }
        showing = false
        left = []
        right = []
    }
    mutating func call(_ answer:Int, now:Date = Date()) {
        guard guess == nil, coins.contains(answer) || coins.contains(-1 &* answer) else { return }
        guess = answer
        if won {
            if solved < Int.max { solved += 1 }
            if streak < Int.max { streak += 1 }
            lastSolved = now
        } else { streak = 0 }
    }
    mutating func start(_ size:Int) {
        guard [8,9,12].contains(size) else { return }
        self = Assay(count:size, solved:solved, streak:guess == nil && !history.isEmpty ? 0 : streak, lastSolved:lastSolved)
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ string:String) throws -> Assay {
        struct Legacy: Decodable { var solved:Int; var streak:Int }
        let data = Data(string.utf8)
        let game:Assay
        if let current = try? JSONDecoder().decode(Assay.self,from:data) { game = current }
        else if let dict = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                Set(dict.keys) == ["solved","streak"] {
            let old = try JSONDecoder().decode(Legacy.self,from:data)
            game = Assay(solved:old.solved,streak:old.streak)
        } else { throw Failure.invalid }
        func valid(_ list:[Int]) -> Bool {
            list.count <= game.count && Set(list).count == list.count && list.allSatisfy(game.coins.contains)
        }
        guard !game.coins.isEmpty, game.streak >= 0, game.solved >= game.streak,
              valid(game.left + game.right), game.history.count <= 3,
              game.guess.map({ game.coins.contains($0.magnitude > 12 ? 0 : abs($0)) }) ?? true else { throw Failure.invalid }
        var replay = Assay(count:game.count)
        for r in game.history {
            guard valid(r.left + r.right) else { throw Failure.invalid }
            replay.left = r.left
            replay.right = r.right
            replay.weigh()
            guard replay.history.last == r, replay.showing else { throw Failure.invalid }
            replay.clear()
        }
        if game.showing {
            guard let r = game.history.last, r.left == game.left.sorted(), r.right == game.right.sorted() else { throw Failure.invalid }
        }
        return game
    }
    enum Failure:Error { case invalid }
}

@MainActor final class Mint: ObservableObject {
    static let shared = Mint()
    @Published var game = Assay()
    @Published var ready = false
    @Published var failed = false
    private var busy = false
    private var revision:UInt = 0
    private let key = "false-coin.assay"
    func load() async {
        guard !busy, !ready else { return }
        busy = true
        failed = false
        defer { busy = false }
        do {
            if let raw = try await DM.storageGet(key) { game = try Assay.read(raw) }
            ready = true
        } catch { failed = true }
    }
    func save(_ new:Assay) {
        guard ready else { return }
        game = new
        revision &+= 1
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            repeat {
                let version = revision
                do {
                    try await DM.storageSet(key,game.encoded())
                    failed = false
                } catch { failed = true }
                if version == revision { break }
            } while true
        }
    }
}
