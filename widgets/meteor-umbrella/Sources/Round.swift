import SwiftUI
import DockMagicKit
import Combine

enum Kind: Codable { case star, gold, stone }
struct Drop: Codable {
    var kind: Kind
    var x, y, speed: Double
}
struct Round: Codable {
    var elapsed = 0.0, next = 0.0, center = 184.0
    var score = 0, charge = 0
    var slow = 0.0, bounce = 0.0, sway = 0.0
    var drops = [Drop]()
    var pile = [Kind]()
    var done: Bool { elapsed >= 60 }
    var lip: Double { 216 + Double(min(score,15))*0.85 + 7*sin((0.55-bounce)*16)*bounce/0.55 }

    mutating func move(_ x: Double) {
        let target = min(306,max(62,x))
        sway = min(5,max(-5,sway + (center-target)*0.14))
        center = target
    }
    mutating func catchDrop(_ kind: Kind) {
        bounce = 0.55
        if kind == .stone {
            score = max(0,score-1)
            if pile.count > score { pile.removeLast() }
            return
        }
        score += 1
        if pile.count == 15 { pile.removeFirst() }
        pile.append(kind)
        if kind == .gold {
            charge += 1
            if charge == 3 { slow = 5; charge = 0 }
        }
    }
    mutating func step(_ delta: Double) {
        guard !done, delta > 0, delta <= 0.5 else { return }
        let dt = min(delta,60-elapsed)
        let oldLip = lip
        elapsed += dt
        bounce = max(0,bounce-dt)
        sway *= exp(-9*dt)
        let fall = dt - min(dt,slow)*0.55
        slow = max(0,slow-dt)
        if elapsed >= next {
            let roll = Int.random(in: 0..<10)
            let kind: Kind = roll < 2 ? .stone : roll < 4 ? .gold : .star
            drops.append(Drop(kind:kind,x:.random(in:22...346),y:-14,speed:.random(in:85...172)))
            next += 0.66
        }
        let edge = lip
        for i in drops.indices.reversed() {
            let d = drops[i]
            drops[i].y += fall*d.speed
            if d.y+9 < oldLip && drops[i].y+9 >= edge && abs(d.x-center) <= 59 {
                catchDrop(d.kind)
                drops.remove(at:i)
            } else if drops[i].y > 348 { drops.remove(at:i) }
        }
    }
}
struct Record: Codable {
    var best = 0
    var round: Round?
    var encoded: String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func read(_ value:String?) throws -> Self {
        guard let value else { return Self() }
        let r = try JSONDecoder().decode(Self.self,from:Data(value.utf8))
        guard (0...99).contains(r.best), (0...60).contains(r.round?.elapsed ?? 0),
              (0...99).contains(r.round?.score ?? 0), (0...2).contains(r.round?.charge ?? 0)
        else { throw CocoaError(.fileReadCorruptFile) }
        return r
    }
}
@MainActor final class Scores: ObservableObject {
    static let shared = Scores()
    @Published var record = Record()
    @Published var ready = false
    @Published var error = false
    private var pending: Task<Void,Never>?
    private let key = "canopy-round"
    func load() async {
        guard !ready else { return }
        do {
            let value = try await DM.storageGet(key)
            guard !ready else { return }
            record = try Record.read(value)
            ready = true
            error = false
        } catch { self.error = true }
    }
    func save(_ round: Round) {
        guard ready else { return }
        record = Record(best:round.done ? max(record.best,round.score) : record.best,round:round.done ? nil : round)
        let value = record.encoded
        let previous = pending
        pending = Task {
            await previous?.value
            do { try await DM.storageSet(key,value); self.error = false }
            catch { self.error = true }
        }
    }
}
