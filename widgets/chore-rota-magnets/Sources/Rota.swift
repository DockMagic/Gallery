import Foundation
import Combine
import DockMagicKit

// Integer dates count civil days. Only the conversion from a live clock uses local time.
enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }
    static func local(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        var c = calendar
        c.timeZone = zone
        let parts = c.dateComponents([.year, .month, .day], from: date)
        return Int(calendar.date(from: parts)!.timeIntervalSince1970 / 86400)
    }
    static func monday(_ d: Int) -> Int { d - ((d + 3) % 7 + 7) % 7 }
    static func parts(_ d: Int) -> DateComponents {
        calendar.dateComponents([.day, .month, .year], from: Date(timeIntervalSince1970: Double(d) * 86400))
    }
    static func month(_ d: Int) -> Int { d + 1 - parts(d).day! }
    static func label(_ d: Int) -> String {
        let p = parts(d)
        return "\(months[p.month! - 1].prefix(3)) \(p.day!)"
    }
    static let months = "January February March April May June July August September October November December".components(separatedBy: " ")
    static let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
}

struct Person: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    var active = true
}
struct Round: Codable {
    let from: Int
    let order: [Int]
}
struct Tick: Codable {
    let who: Int
    let when: Int
}
struct Chore: Identifiable, Codable {
    let id: Int
    let title: String
    let start: Int
    let interval: Int
    var end: Int?
    var rounds: [Round] = []
    var swaps: [Int:Int] = [:]
    var ticks: [Int:Tick] = [:]
    var frequency: String { interval == 1 ? "Daily" : interval == 7 ? "Weekly" : "Every \(interval) days" }

    func owner(_ day: Int) -> Int? {
        guard day >= start, day < (end ?? Int.max), (day-start) % interval == 0 else { return nil }
        if let t = ticks[day] { return t.who }
        if let s = swaps[day] { return s }
        guard let r = rounds.last(where: { $0.from <= day }), !r.order.isEmpty else { return nil }
        return r.order[((day - r.from) / interval) % r.order.count]
    }

    func trade(on day: Int, with other: Int, today: Int, count: Int) -> Int? {
        guard let who = owner(day), who != other, ticks[day] == nil, end == nil else { return nil }
        var next = day + interval * max(1, (today-day+interval-1)/interval)
        // Each exceptional turn can displace at most one visit in the new round.
        for _ in 0..<(count * (2 + swaps.count + ticks.count)) {
            if owner(next) == other && ticks[next] == nil { return next }
            next += interval
        }
        return nil
    }
}

struct Rota: Codable {
    var people: [Person] = []
    var chores: [Chore] = []
    var me: Int?
    var name = ""
    var title = ""
    var every = "1"
    var starts: Int?
    private var serial = 0
    var members: [Person] { people.filter(\.active) }
    var active: [Chore] { chores.filter { $0.end == nil } }
    var needsSetup: Bool { members.isEmpty || active.isEmpty }
    func person(_ id: Int?) -> Person? { people.first { $0.id == id } }
    static func clean(_ s: String) -> String {
        s.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    static func parse(_ s: String) -> Int? {
        let raw = clean(s)
        guard raw.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(raw), (1...365).contains(n) else { return nil }
        return n
    }
    var validName: Bool {
        let n = Self.clean(name)
        return !n.isEmpty && n.count <= 18 && !members.contains { $0.name.caseInsensitiveCompare(n) == .orderedSame }
    }
    var validTitle: Bool {
        let t = Self.clean(title)
        return !members.isEmpty && !t.isEmpty && t.count <= 36 && Self.parse(every) != nil &&
            !active.contains { $0.title.caseInsensitiveCompare(t) == .orderedSame }
    }
    func due(_ day: Int) -> [Chore] { chores.filter { $0.owner(day) != nil } }
    struct Slot {
        let day: Int
        let job: Chore?
    }
    func weekRows(starting first: Int) -> [Slot] {
        var rows: [Slot] = []
        for d in first..<(first+7) {
            let list = due(d)
            if list.isEmpty { rows.append(Slot(day:d,job:nil)) }
            rows += list.map { Slot(day:d,job:$0) }
        }
        return rows
    }
    func mine(_ day: Int) -> [Chore] { due(day).filter { $0.owner(day) == me } }
    func scores(_ today: Int) -> [(Person, Int)] {
        let first = Day.month(today)
        var totals = [Int:Int]()
        for task in chores {
            for tick in task.ticks.values where (first...today).contains(tick.when) {
                totals[tick.who, default: 0] += 1
            }
        }
        return people.compactMap { p in
            let n = totals[p.id, default: 0]
            return p.active || n > 0 ? (p,n) : nil
        }
    }
    // Freeze the past. A new round starts on the first uncompleted occurrence.
    private mutating func arrange(_ index: Int, today: Int) {
        var job = chores[index]
        let ids = members.map(\.id)
        let n = job.interval
        var day = job.start + n * max(0,(today - job.start + n - 1) / n)
        if job.ticks[day] != nil { day += n }
        let previous = job.owner(day - n)
        job.rounds.removeAll { $0.from >= day }
        job.swaps = job.swaps.filter { $0.key < day }
        var offset = 0
        if let previous, let last = ids.firstIndex(of: previous) {
            offset = (last + 1) % ids.count
        } else if !ids.isEmpty {
            // Stagger new jobs, preferring the lightest load on their first day.
            var load = [Int:Int]()
            for other in active where other.id != job.id {
                if let id = other.owner(day) { load[id,default: 0] += 1 }
            }
            let start = index % ids.count
            offset = (start..<(start + ids.count)).min {
                load[ids[$0 % ids.count],default: 0] < load[ids[$1 % ids.count],default: 0]
            }! % ids.count
        }
        job.rounds.append(Round(from: day, order: Array(ids.dropFirst(offset) + ids.prefix(offset))))
        chores[index] = job
    }
    private mutating func regroup(_ today: Int) {
        // Rebuild upcoming assignments in order, ignoring stale loads.
        for i in chores.indices where chores[i].end == nil {
            chores[i].rounds.removeAll { $0.from >= today }
            chores[i].swaps = chores[i].swaps.filter { $0.key < today }
        }
        for i in chores.indices where chores[i].end == nil { arrange(i, today: today) }
    }
    mutating func addPerson(_ today: Int) {
        guard validName else { return }
        serial += 1
        people.append(Person(id: serial, name: Self.clean(name)))
        if me == nil { me = serial }
        name = ""
        regroup(today)
    }
    mutating func removePerson(_ id: Int, _ today: Int) {
        guard let i = people.firstIndex(where: { $0.id == id && $0.active }) else { return }
        people[i].active = false
        if me == id { me = members.first?.id }
        regroup(today)
    }
    mutating func addChore(_ today: Int) {
        guard validTitle, let n = Self.parse(every) else { return }
        serial += 1
        chores.append(Chore(id: serial, title: Self.clean(title), start: max(today, starts ?? today), interval: n))
        arrange(chores.count-1, today: today)
        title = ""
        starts = nil
    }
    mutating func retire(_ id: Int, _ today: Int) {
        guard let i = chores.firstIndex(where: { $0.id == id && $0.end == nil }) else { return }
        chores[i].end = chores[i].ticks[today] == nil ? today : today+1
    }
    mutating func tick(_ id: Int, day: Int, today: Int) {
        guard day <= today, let i = chores.firstIndex(where: { $0.id == id }), let who = chores[i].owner(day) else { return }
        if chores[i].ticks.removeValue(forKey: day) == nil {
            chores[i].ticks[day] = Tick(who: who, when: today)
        } else if day == today {
            if chores[i].end != nil { chores[i].end = today }
            else if !members.contains(where: { $0.id == who }) { arrange(i, today: today) }
        }
    }
    mutating func swap(_ id: Int, day: Int, other: Int, today: Int) {
        guard let i = chores.firstIndex(where: { $0.id == id }), let who = chores[i].owner(day),
              person(who)?.active == true, person(other)?.active == true,
              let next = chores[i].trade(on: day, with: other, today: today, count: members.count) else { return }
        chores[i].swaps[day] = other
        chores[i].swaps[next] = who
    }
    func encoded() throws -> Data { try JSONEncoder().encode(self) }
    static func decode(_ data: Data?) throws -> Rota {
        guard let data else { return Rota() }
        let result = try JSONDecoder().decode(Rota.self, from: data)
        guard result.chores.allSatisfy({ (1...365).contains($0.interval) }) else { throw CocoaError(.fileReadCorruptFile) }
        return result
    }
}

final class Kitchen: ObservableObject {
    static let shared = Kitchen()
    @Published var rota = Rota()
    @Published var today = Day.local()
    @Published var ready = false
    @Published var error = false
    private var bag = Set<AnyCancellable>()
    private var writing = false
    private var pending = false
    private let file = "chore-rota.json"
    private init() {
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.today = Day.local() }.store(in: &bag)
        Task { await load() }
    }
    @MainActor func load() async {
        guard !ready else { return }
        error = false
        do {
            rota = try Rota.decode(try await DM.dataGet(file))
            ready = true
        } catch { self.error = true }
    }
    func edit(_ change: (inout Rota) -> Void) {
        guard ready else { return }
        change(&rota)
        pending = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while pending {
                pending = false
                do {
                    try await DM.dataSet(file, rota.encoded())
                    error = false
                } catch { self.error = true }
            }
            writing = false
        }
    }
}
