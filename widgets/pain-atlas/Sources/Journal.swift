import SwiftUI
import Combine
import DockMagicKit

// A civil day keeps its label when the user travels or changes clocks.
enum Days {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return c
    }()
    static let range = -730485...2921573
    static func number(_ date: Date, zone: TimeZone = .current) -> Int {
        guard date.timeIntervalSinceReferenceDate.isFinite,
              abs(date.timeIntervalSinceReferenceDate) < 3e11 else { return 0 }
        var local = calendar
        local.timeZone = zone
        let parts = local.dateComponents([.year,.month,.day], from: date)
        guard let midnight = calendar.date(from: parts) else { return 0 }
        return Int((midnight.timeIntervalSinceReferenceDate / 86400).rounded())
    }
    static func date(_ n: Int) -> Date {
        Date(timeIntervalSinceReferenceDate: Double(min(range.upperBound,max(range.lowerBound,n))) * 86400)
    }
    static func label(_ n: Int, _ format: String = "d MMM yyyy") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = format
        return f.string(from:date(n))
    }
    static func first(_ n: Int) -> Int {
        let bounded = min(range.upperBound,max(range.lowerBound,n))
        return bounded - calendar.component(.day, from:date(bounded)) + 1
    }
    static func shiftMonth(_ n: Int, _ amount: Int) -> Int {
        guard (-120000...120000).contains(amount), let result = calendar.date(byAdding:.month,value:amount,to:date(first(n))) else { return n }
        return number(result,zone:calendar.timeZone)
    }
}

struct Region: Identifiable, Hashable {
    let id: String
    let title: String
    let back: Bool
    let x, y: CGFloat
    var face: String { back ? "Back" : "Front" }
    var point: CGPoint { CGPoint(x:x,y:y) }
    static let all: [Region] = [false,true].flatMap { rear -> [Region] in
        var result = [Region]()
        func add(_ name: String, _ offset: CGFloat, _ y: CGFloat) {
            for sign: CGFloat in (offset == 0 ? [0] : [-1,1]) {
                let prefix = sign == 0 ? "" : (sign < 0) != rear ? "Right " : "Left "
                let label = prefix + (prefix.isEmpty ? name : name.lowercased())
                result.append(Region(id:(rear ? "B-" : "F-") + label,title:label,back:rear,x:100+offset*sign,y:y))
            }
        }
        add("Head",0,29)
        add("Neck",0,59)
        add("Shoulder",48,84)
        if rear {
            add("Upper back",0,88)
            add("Shoulder blade",24,106)
            add("Mid back",0,132)
            add("Lower back",0,169)
            add("Tailbone",0,201)
            add("Buttock",19,217)
        } else {
            add("Chest",0,104)
            add("Ribs",26,131)
            add("Abdomen",0,156)
            add("Pelvis",0,196)
        }
        add("Upper arm",55,118)
        add("Elbow",61,151)
        add("Forearm",70,178)
        add("Wrist",77,207)
        add("Hand",84,230)
        add("Hip",33,193)
        add("Thigh",24,257)
        add("Knee",25,309)
        add(rear ? "Calf" : "Shin",25,353)
        add("Ankle",23,402)
        add("Foot",30,425)
        return result
    }
    static func find(_ id: String) -> Region? { all.first { $0.id == id } }
    static func nearest(_ p: CGPoint, back: Bool) -> Region? {
        func distance(_ r: Region) -> CGFloat { hypot(p.x-r.x,p.y-r.y) }
        guard let r = all.filter({ $0.back == back }).min(by:{distance($0)<distance($1)}),
              distance(r) <= 32 else { return nil }
        return r
    }
}
enum Feeling: String, Codable, CaseIterable {
    case aching = "Aching", sharp = "Sharp", burning = "Burning", stiff = "Stiff"
}
struct Record: Codable, Identifiable, Equatable {
    var day: Int
    var place: String
    var score: Int
    var feeling: Feeling?
    var id: String { "\(day)|\(place)" }
    var region: Region? { Region.find(place) }
    var detail: String { feeling?.rawValue ?? "No pain" }
    var valid: Bool {
        Days.range.contains(day) && region != nil && (0...10).contains(score) && ((score == 0) == (feeling == nil))
    }
}
enum AtlasError: Error { case invalid, duplicate, full, missing }
struct Journal: Codable, Equatable {
    private(set) var records = [Record]()
    private var version = 1
    static let limit = 4_900_000
    func packed() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.limit else { throw AtlasError.full }
        return data
    }
    static func read(_ data: Data?) throws -> Self {
        guard let data else { return Self() }
        let decoder = JSONDecoder()
        var book = Journal()
        if let old = try? decoder.decode([Record].self, from:data) {
            book.records = old
        } else { book = try decoder.decode(Self.self, from:data) }
        guard book.version == 1, book.records.allSatisfy(\.valid),
              Set(book.records.map(\.id)).count == book.records.count else { throw AtlasError.invalid }
        return book
    }
    mutating func update(_ new: Record?, replacing old: Record?, today: Int) throws {
        guard let new else {
            guard let old, let index = records.firstIndex(of:old) else { throw AtlasError.missing }
            records.remove(at:index)
            return
        }
        guard new.valid, new.day <= today else { throw AtlasError.invalid }
        guard !records.contains(where:{ $0.id == new.id && $0 != old }) else { throw AtlasError.duplicate }
        if let old {
            guard let index = records.firstIndex(of:old) else { throw AtlasError.missing }
            records[index] = new
        } else { records.append(new) }
    }
    func on(_ day: Int) -> [Record] {
        records.filter { $0.day == day }.sorted { $0.score > $1.score }
    }
    func month(_ end: Int) -> [Record] {
        guard Days.range.contains(end) else { return [] }
        return records.filter { $0.day <= end && $0.day > end-30 }.sorted { $0.day > $1.day }
    }
    static func example(_ today: Int) -> Journal {
        var book = Journal()
        for (key, values) in [("F-Left shoulder",[7,5,6,3,4,2,3]),("F-Right knee",[4,3,2,6,6]),("B-Lower back",[6,6,5,4,5,4]),("B-Right elbow",[0,1,2]),("F-Left ankle",[0,2,4,3])] {
            for (i,value) in values.enumerated() {
                let offset = [0,2,4,9,16,21,27][i] + (key.hasSuffix("ankle") || key.hasSuffix("elbow") ? 1 : 0)
                let feeling: Feeling = key.contains("back") ? .stiff : key.contains("knee") ? .sharp : .aching
                book.records.append(Record(day:today-offset,place:key,score:value,feeling:value == 0 ? nil : feeling))
            }
        }
        return book
    }
}

struct Summary: Identifiable {
    let region: Region
    let entries: [Record]
    let end: Int
    var id: String { region.id }
    var count: Int { entries.filter { $0.score > 0 }.count }
    static func mean(_ list: [Record]) -> Double? {
        guard !list.isEmpty else { return nil }
        return list.reduce(0.0) { $0 + Double($1.score) } / Double(list.count)
    }
    static func format(_ value: Double) -> String {
        String(format:"%.1f",locale:Locale(identifier:"en_US_POSIX"),value)
    }
    var average: String { Self.mean(entries).map(Self.format) ?? "—" }
    var trend: String {
        guard Days.range.contains(end), let before = Self.mean(entries.filter({$0.day <= end-15})),
              let after = Self.mean(entries.filter({$0.day > end-15})) else { return "More data needed" }
        let diff = after-before
        return abs(diff) < 0.05 ? "Steady" : (diff > 0 ? "Up " : "Down ") + Self.format(abs(diff))
    }
    static func list(_ entries: [Record], end: Int) -> [Summary] {
        let grouped = Dictionary(grouping:entries,by:\.place)
        return Region.all.compactMap { region -> Summary? in
            guard let rows = grouped[region.id] else { return nil }
            return Summary(region:region,entries:rows,end:end)
        }.sorted { $0.count > $1.count }
    }
    static func report(_ book: Journal, ending end: Int) -> String {
        guard Days.range.contains(end) else { return "Date unavailable" }
        let rows = book.month(end)
        let lines = list(rows,end:end).map { "\($0.region.title) (\($0.region.face)) • \($0.count) pain days • average \($0.average)/10 • \($0.trend)" }
        let log = rows.compactMap { row -> String? in
            guard let r = row.region else { return nil }
            return "\(Days.label(row.day)) • \(r.title) (\(r.face)) • \(row.score)/10 • \(row.detail)"
        }
        return (["Pain Atlas", Days.label(end-29)+" – "+Days.label(end),
                 "Averages include recorded zeros. Trend compares the last 15 days with the first 15. Unlogged days excluded.",""] + lines + ["","Daily entries"] + log).joined(separator:"\n")
    }
}

@MainActor final class AtlasStore: ObservableObject {
    static let shared = AtlasStore()
    @Published var journal = Journal()
    @Published var ready = false
    @Published var failed = false
    @Published var saving = false
    @Published var issue = ""
    @Published var today = Days.number(Date())
    @Published var draft: Record?
    var original: Record?
    private let key = "pain-atlas.json"
    private var loading = false
    private init() {
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.today = Days.number(Date()) }.store(in:&bag)
        }
    }
    private var bag = Set<AnyCancellable>()
    func load() async {
        let day = Days.number(Date())
        if day != today { today = day }
        guard !loading && !ready else { return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            let names = try await DM.dataNames()
            let data = names.contains(key) ? try await DM.dataGet(key) : nil
            if names.contains(key), data == nil { throw AtlasError.missing }
            journal = try Journal.read(data)
            ready = true
        } catch { failed = true }
    }
    func commit(_ entry: Record?, original old: Record?) async -> Bool {
        guard ready && !saving else { return false }
        saving = true
        defer { saving = false }
        var next = journal
        do {
            try next.update(entry,replacing:old,today:Days.number(Date()))
            let data = try next.packed()
            try await DM.dataSet(key,data)
            journal = next
            draft = nil
            original = nil
            issue = ""
            return true
        } catch AtlasError.duplicate { issue = "Already logged here. Pick another spot or date." }
          catch AtlasError.full { issue = "Journal full. Export before removing old entries." }
          catch { issue = "Couldn’t save. Check the date and try again." }
        return false
    }
}
