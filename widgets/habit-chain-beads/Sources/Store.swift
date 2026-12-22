import Foundation
import DockMagicKit
import Combine
import AVFoundation

enum Day {
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }
    static func number(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        Int(floor((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))) / 86400))
    }
    static func date(_ n: Int) -> Date { Date(timeIntervalSince1970: Double(n)*86400) }
    static func weekday(_ n: Int) -> Int { ((n+3)%7+7)%7 }
    static func month(_ n: Int, _ offset: Int) -> Int {
        let start = n - cal.component(.day, from: date(n)) + 1
        return Int(cal.date(byAdding: .month, value: offset, to: date(start))!.timeIntervalSince1970 / 86400)
    }
    static func label(_ n: Int, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = format
        return f.string(from: date(n))
    }
}
struct Cord: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var color = 0
    var days = Set(0..<7)
    var start = Day.number()
    var past = Set<Int>()
    var done = Set<Int>()
    func due(_ d: Int) -> Bool { d < start ? past.contains(d) : days.contains(Day.weekday(d)) }
    var first: Int { past.min() ?? start }
    func runs(_ today: Int) -> (Int,Int) {
        var now = 0, best = 0
        if first <= today {
            for d in first...today where due(d) {
                if done.contains(d) { now += 1 }
                else if d < today { now = 0 }
                best = max(now,best)
            }
        }
        return (now,best)
    }
    mutating func change(_ draft: Cord, today: Int) {
        name = draft.name.trimmingCharacters(in:.whitespacesAndNewlines)
        color = draft.color
        if days != draft.days {
            if start < today { past.formUnion((start..<today).filter { due($0) }) }
            start = today
            days = draft.days
            if !due(today) { done.remove(today) }
        }
    }
    mutating func toggle(_ d: Int, today: Int) {
        guard d <= today, due(d) else { return }
        if !done.insert(d).inserted { done.remove(d) }
    }
}
struct Journal: Codable {
    var cords = [Cord]()
    var draft: Cord?
    var sound = true
    static func parse(_ s: String) throws -> Journal {
        let j = try JSONDecoder().decode(Journal.self,from:Data(s.utf8))
        guard Set(j.cords.map(\.id)).count == j.cords.count,
              (j.cords + [j.draft].compactMap{$0}).allSatisfy({
                (0..<6).contains($0.color) && $0.days.isSubset(of:Set(0..<7)) && (-100000...100000).contains($0.start) && $0.past.allSatisfy { (-100000...100000).contains($0) }
              }) else { throw CocoaError(.fileReadCorruptFile) }
        return j
    }
    static func sample(_ t:Int) -> Journal {
        var j = Journal()
        for (i,n) in ["Morning walk","Read a chapter","Stretch"].enumerated() {
            var c = Cord(name:n,color:i,start:t-60)
            for d in c.start...t where (t-d+3*i)%9 != 5 && (d != t || i != 1) { c.done.insert(d) }
            j.cords.append(c)
        }
        return j
    }
}
final class BeadStore: ObservableObject {
    static let shared = BeadStore()
    @Published var journal = Journal() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var error = false
    private var loading = false
    private var sub: AnyCancellable?
    private var pending: Task<Void,Never>?
    private lazy var sound = DMResources.url("stone.wav").flatMap { try? AVAudioPlayer(contentsOf:$0) }
    init() {
        sub = DM.tileActions.filter{$0.widget == "habit-beads"}.sink { [weak self] a in
            if let id = UUID(uuidString:a.action) { self?.tap(id,Day.number()) }
        }
    }
    @MainActor func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("beads") { journal = try Journal.parse(raw) }
            ready = true
            error = false
        } catch { self.error = true }
    }
    func save() {
        let prior = pending, value = journal
        pending = Task { @MainActor in
            await prior?.value
            do {
                let raw = String(decoding:try JSONEncoder().encode(value),as:UTF8.self)
                try await DM.storageSet("beads",raw)
                error = false
            } catch { self.error = true }
        }
    }
    func tap(_ id: UUID,_ d:Int) {
        let t = Day.number()
        guard ready, let i = journal.cords.firstIndex(where:{$0.id == id}), journal.cords[i].due(d), d <= t else { return }
        journal.cords[i].toggle(d,today:t)
        if journal.cords[i].done.contains(d), journal.sound {
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(210))
                sound?.currentTime = 0
                sound?.play()
            }
        }
    }
}
