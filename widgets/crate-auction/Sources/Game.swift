import Foundation
import DockMagicKit
import SwiftUI

struct Sale: Codable, Equatable {
    static let names = ["You","Moss","Flint"]
    var round = 1
    var coins = [50,50,50]
    var clues = (0..<3).map { _ in Int.random(in: 1...10) }
    var draft = 0
    var beaten = false
    var bids: [Int]?
    var winner: Int?
    var version: Int? = 1
    // Missing rolls preserve the offers in saves from the original auction.
    var rolls: [Int]? = Sale.deal()
    static func deal() -> [Int] { (0..<2).map { _ in Int.random(in: 0..<20) } }
    static func swing(_ roll:Int, bold:Bool) -> Int {
        if roll >= 18 { return bold ? 5 : 4 }
        return roll % 5 - 2
    }
    var value: Int { clues.reduce(0,+) }
    var done: Bool { round == 8 && winner != nil }
    var leaders: String {
        coins.indices.filter { coins[$0] == coins.max() }.map { Self.names[$0] }.joined(separator:" & ")
    }
    func offers(_ amount: Int) -> [Int] {
        let r = rolls ?? [2,2]
        let moss = clues[1]+6+Self.swing(r[0],bold:false)
        let flint = clues[2]+(beaten ? 13 : 9)+Self.swing(r[1],bold:true)
        return [amount,min(coins[1],moss),min(coins[2],flint)]
    }
    mutating func step(_ change:Int) {
        let (amount,overflow) = draft.addingReportingOverflow(change)
        edit(overflow ? coins[0] : amount)
    }
    var openingCoins:[Int] {
        var result = coins
        if let winner, let bids { result[winner] += bids[winner]-value }
        return result
    }
    mutating func edit(_ amount: Int) {
        if winner == nil { draft = min(coins[0],max(0,amount)) }
    }
    mutating func seal(_ amount: Int) {
        guard winner == nil, (0...coins[0]).contains(amount) else { return }
        let all = offers(amount)
        guard let i = all.indices.filter({all[$0] == all.max()}).randomElement() else { return }
        draft = amount
        bids = all
        winner = i
        coins[i] += value - all[i]
    }
    mutating func next() {
        guard let i = winner, round < 8 else { return }
        beaten = i != 2
        round += 1
        let fresh = Sale()
        clues = fresh.clues
        rolls = fresh.rolls
        draft = 0
        winner = nil
        bids = nil
    }
    var valid: Bool {
        guard (version ?? 1) == 1, (1...8).contains(round), coins.count == 3,
              coins.allSatisfy({(0...290).contains($0)}), clues.count == 3,
              clues.allSatisfy({(1...10).contains($0)}), (0...290).contains(draft) else { return false }
        if let rolls, rolls.count != 2 || !rolls.allSatisfy({ (0..<20).contains($0) }) { return false }
        var before = coins
        if let i = winner {
            guard let b = bids, b.count == 3, b.indices.contains(i),
                  b.allSatisfy({(0...290).contains($0)}), b[i] == b.max() else { return false }
            before[i] += b[i] - value
            var prior = self
            prior.coins = before
            guard prior.offers(draft) == b else { return false }
        } else if bids != nil { return false }
        return before.allSatisfy { (0...(50+30*(round-1))).contains($0) } && draft <= before[0]
    }
    func saved() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String) throws -> Sale {
        let s = try JSONDecoder().decode(Sale.self,from:Data(raw.utf8))
        guard s.valid else { throw CocoaError(.fileReadCorruptFile) }
        return s
    }
    static func example(_ reveal:Bool) -> Sale {
        var s = Sale(round:4,coins:[62,54,47],clues:[8,3,5],draft:15,rolls:[2,2])
        if reveal { s.seal(15) }
        return s
    }
}

enum Face: Equatable {
    case loading, empty, failed, game(Sale)
    var sale:Sale? { if case let .game(s) = self { return s }; return nil }
    func display(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Face {
        guard preview else { return self }
        switch state {
        case .loading: return .loading
        case .failed: return .failed
        case .empty: return .empty
        default: return .game(.example(example == "Reveal"))
        }
    }
}

@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var face = Face.loading
    enum Phase { case idle, turning, opening, rising }
    @Published private(set) var phase = Phase.idle
    func seal(_ sale:Sale, instant:Bool) {
        guard phase == .idle, face.sale == sale, sale.winner == nil else { return }
        var result = sale
        result.seal(sale.draft)
        if !instant { phase = .turning }
        save(result)
        guard !instant else { return }
        // Persist the settlement first. Only the presentation waits.
        Task {
            try? await Task.sleep(for:.milliseconds(730))
            phase = .opening
            try? await Task.sleep(for:.milliseconds(200))
            phase = .rising
            try? await Task.sleep(for:.milliseconds(380))
            phase = .idle
        }
    }
    private let key = "crate.sale"
    private var busy = false
    private var pending:Sale?
    func load() async {
        guard !busy, face == .loading || face == .failed else { return }
        if let pending { save(pending); return }
        busy = true
        defer { busy = false }
        do {
            if let raw = try await DM.storageGet(key) { face = .game(try Sale.read(raw)) }
            else { face = .empty }
        } catch { face = .failed }
    }
    func save(_ s:Sale) {
        pending = s
        face = .game(s)
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while let latest = pending {
                do {
                    try await DM.storageSet(key,latest.saved())
                    if pending == latest { pending = nil }
                } catch { face = .failed; return }
            }
        }
    }
}
