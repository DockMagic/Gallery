import Foundation
import SwiftUI
import DockMagicKit
import Combine

struct Dice {
    var state: UInt64
    mutating func pick(_ n: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 32) % UInt64(n))
    }
}

struct Sea {
    var tower = 0
    var boats = Set<Int>()
    var prisms = Set<Int>()
    var mirrors = Set<Int>()
    var solution = Set<Int>()
    var initial = Set<Int>()
    var pieces: Set<Int> { mirrors.union(prisms) }

    static func step(_ i:Int, _ d:Int) -> Int? {
        let x = i%6 + [1,0,-1,0][d]
        let y = i/6 + [0,1,0,-1][d]
        return (0..<6).contains(x) && (0..<6).contains(y) ? y*6+x : nil
    }

    init(seed:Int) {
        var rng = Dice(state: UInt64(bitPattern:Int64(seed)))
        tower = (2+rng.pick(2))*6
        let a = tower+1+rng.pick(2), b = tower+3+rng.pick(2)
        prisms = [a,b]
        let top = rng.pick(2)==0 ? a : b
        solution.insert(top)
        mirrors.insert(tower+5)
        let up = rng.pick(2)==0
        if up { solution.insert(tower+5) }
        boats.insert(tower+5+(up ? -6 : 6)*(1+rng.pick(2)))
        var used = Set(tower...tower+5).union([5,11,17,23,29,35])
        for start in [a,b] {
            var pos = start, direction = start==top ? 3 : 1
            let turns = 2+rng.pick(3)
            for turn in 0...turns {
                var choices = [(Int,Int)]()
                var line = [Int]()
                var next = Sea.step(pos,direction)
                while let i = next, !used.contains(i) {
                    line.append(i)
                    for d in [direction ^ 1,direction ^ 3] {
                        if let j = Sea.step(i,d), !used.contains(j) { choices.append((i,d)) }
                    }
                    next = Sea.step(i,direction)
                }
                if choices.isEmpty || turn==turns {
                    boats.insert(line[rng.pick(line.count)])
                    break
                }
                let (i,d) = choices[rng.pick(choices.count)]
                used.formUnion(line.prefix(through:line.firstIndex(of:i)!))
                mirrors.insert(i)
                if direction ^ d == 3 { solution.insert(i) }
                pos = i
                direction = d
            }
        }
        initial = solution.symmetricDifference(prisms)
        for i in mirrors.sorted() where i == tower+5 || rng.pick(3) != 0 { initial.formSymmetricDifference([i]) }
        if trace(initial).hits.count == 3 {
            initial = up ? [] : pieces
        }
        if rng.pick(2)==1 {
            func flip(_ i:Int)->Int { i/6*6+5-i%6 }
            tower = flip(tower)
            boats = Set(boats.map(flip))
            prisms = Set(prisms.map(flip))
            mirrors = Set(mirrors.map(flip))
            solution = pieces.subtracting(solution.map(flip))
            initial = pieces.subtracting(initial.map(flip))
        }
    }

    struct Light {
        var edges = [(Int,Int?,Int,Int)]()
        var hits = [Int:Int]()
        var length:Int { (edges.last?.3 ?? 0)+1 }
    }
    func trace(_ slash:Set<Int>) -> Light {
        var result = Light()
        var queue = [(tower,tower%6==0 ? 0 : 2,0)]
        var seen = Set<Int>()
        while !queue.isEmpty {
            let (i,d,t) = queue.removeFirst()
            guard seen.insert(i*4+d).inserted else { continue }
            let next = Sea.step(i,d)
            result.edges.append((i,next,d,t))
            guard let j = next, j != tower else { continue }
            if boats.contains(j) { result.hits[j] = min(result.hits[j] ?? Int.max,t+1); continue }
            if !mirrors.contains(j) { queue.append((j,d,t+1)) }
            if mirrors.contains(j) || prisms.contains(j) {
                queue.append((j,d ^ (slash.contains(j) ? 3 : 1),t+1))
            }
        }
        return result
    }
}

struct Round: Codable {
    let seed:Int
    var moves = 0
    var slash:Set<Int>
    init(_ seed:Int) { self.seed = seed; slash = Sea(seed:seed).initial }
    var won:Bool { Sea(seed:seed).trace(slash).hits.count == 3 }
    mutating func rotate(_ i:Int) {
        guard !won, Sea(seed:seed).pieces.contains(i) else { return }
        slash.formSymmetricDifference([i])
        moves += 1
    }
}

struct Logbook: Codable {
    var daily:Round
    var extra = Round(-1)
    var days = Set<Int>()
    var practice = false
    var current:Round { practice ? extra : daily }
    var streak:Int {
        var d = daily.seed
        if !days.contains(d) { d -= 1 }
        let end = d
        while days.contains(d) { d -= 1 }
        return end-d
    }
    static func day(_ date:Date = Date(), zone:TimeZone = .current) -> Int {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = TimeZone(secondsFromGMT:0)!
        let local = date.addingTimeInterval(Double(zone.secondsFromGMT(for:date)))
        return cal.ordinality(of:.day,in:.era,for:local)!
    }
    mutating func update(_ d:Int) {
        guard daily.seed != d else { return }
        daily = Round(d)
        if days.contains(d) { daily.slash = Sea(seed:d).solution }
    }
    mutating func rotate(_ i:Int) {
        if practice { extra.rotate(i) }
        else {
            daily.rotate(i)
            if daily.won { days.insert(daily.seed) }
        }
    }
    var json:String {
        get throws { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    }
    static func restore(_ raw:String, day:Int) -> Logbook {
        if var s = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
           s.daily.seed>0, (-1000000000 ..< 0).contains(s.extra.seed),
           [s.daily,s.extra].allSatisfy({ (0..<Int.max).contains($0.moves) && $0.slash.isSubset(of:Sea(seed:$0.seed).pieces) }),
           s.daily.won == s.days.contains(s.daily.seed) {
            s.update(day)
            return s
        }
        return Self(daily:Round(day))
    }
}

final class Keeper: ObservableObject {
    static let shared = Keeper()
    @Published var ready = false
    @Published var failed = false
    private var saving:Task<Void,Never>?
    @Published var book = Logbook(daily:Round(Logbook.day())) {
        didSet {
            guard ready else { return }
            let snapshot = book, previous = saving
            saving = Task { @MainActor in
                await previous?.value
                do {
                    let value = try snapshot.json
                    try await DM.storageSet("logbook",value)
                    failed = false
                } catch {
                    failed = true
                }
            }
        }
    }
    @MainActor func load() async {
        guard !ready else { return }
        do {
            let raw = try await DM.storageGet("logbook") ?? ""
            guard !ready else { return }
            book = Logbook.restore(raw,day:Logbook.day())
            failed = false
            ready = true
        } catch { failed = true }
    }
    var events = Set<AnyCancellable>()
    init() {
        Task { await load() }
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.refresh() }.store(in:&events)
        }
    }
    func refresh() {
        let day = Logbook.day()
        if book.daily.seed != day { book.update(day) }
    }
}
