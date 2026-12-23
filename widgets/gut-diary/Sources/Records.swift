import Foundation
import Combine
import DockMagicKit

// Use a fixed Gregorian axis for diary days. A stored local time remains the
// time recorded even if the person later opens the diary in another zone.
enum Days {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return cal
    }
    static func local(_ date: Date = Date(), zone: TimeZone = .current) -> Date {
        date.addingTimeInterval(Double(zone.secondsFromGMT(for: date)))
    }
    static func day(_ date: Date) -> Date { calendar.startOfDay(for: date) }
    static func adding(_ n: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: n, to: date) ?? date
    }
    static func month(_ date: Date, offset: Int = 0) -> Date {
        let first = adding(1 - calendar.component(.day, from: date), to: day(date))
        return calendar.date(byAdding: .month, value: offset, to: first) ?? first
    }
    static func time(_ date: Date, minute: Int) -> Date {
        day(date).addingTimeInterval(Double(min(max(minute,0),1439)) * 60)
    }
    static func minute(_ date: Date) -> Int {
        let c = calendar.dateComponents([.hour,.minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
    static func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = pattern
        return f.string(from: date)
    }
    static let earliest = Date(timeIntervalSince1970: -2208988800) // Jan 1, 1900
    static func label(_ date: Date, today: Date) -> String {
        if day(date) == day(today) { return "Today" }
        if day(date) == adding(-1,to: day(today)) { return "Yesterday" }
        return format(date, "MMM d, yyyy")
    }
}

enum Urgency: String, Codable, CaseIterable {
    case none = "None", low = "Low", medium = "Medium", high = "High"
}

struct Record: Codable, Equatable, Identifiable {
    var id = UUID()
    var date: Date
    var type: Int
    var urgency: Urgency
    var blood: Bool
    var pain: Bool
    var group: Int { type <= 2 ? 0 : type <= 4 ? 1 : 2 }
    var details: String {
        "Type \(type) · Urgency \(urgency.rawValue.lowercased()) · Blood \(blood ? "yes" : "no") · Pain \(pain ? "yes" : "no")"
    }
    static let shapes = ["Hard, separate\nlumps", "Lumpy\nsausage", "Sausage with\ncracks", "Smooth, soft\nsnake", "Soft blobs,\nclear edges", "Fluffy pieces,\nragged edges", "Liquid,\nno solids"]
    var valid: Bool {
        (1...7).contains(type) && date >= Days.earliest && date.timeIntervalSince1970 < 253402300800
    }
    func problem(at now: Date) -> String? {
        guard (1...7).contains(type) else { return "Choose a Bristol type." }
        guard valid, date <= now else { return "Choose a date and time up to now." }
        return nil
    }
}

// A strip selects a day inside the report. Only navigation changes its bounds.
struct ReportWindow {
    private(set) var chosen: Date?
    private(set) var historicalEnd: Date?

    func end(today: Date) -> Date { historicalEnd ?? Days.day(today) }
    func selected(today: Date) -> Date { chosen ?? Days.day(today) }

    mutating func pick(_ date: Date, today: Date) {
        let day = Days.day(date)
        let current = Days.day(today)
        guard day <= current else { return }
        // Adjusting the time alone must keep an older report open.
        if day != selected(today:current) {
            historicalEnd = day < Days.adding(-27,to:current) ? day : nil
        }
        select(day,today:current)
    }

    mutating func select(_ date: Date, today: Date) {
        let day = Days.day(date)
        let last = end(today:today)
        guard day >= Days.adding(-27,to:last), day <= last else { return }
        chosen = day == Days.day(today) ? nil : day
    }

    mutating func showToday() {
        historicalEnd = nil
        chosen = nil
    }
}

struct Report {
    static let labels = ["Types 1–2","Types 3–4","Types 5–7"]
    let days: [Date]
    let entries: [Date:[Record]]
    let counts: [Int]
    init(_ records: [Record], ending: Date) {
        let last = Days.day(ending)
        let first = Days.adding(-27, to: last)
        let end = Days.adding(1, to: last)
        days = (0..<28).map { Days.adding($0, to: first) }
        let included = records.filter { $0.date >= first && $0.date < end && $0.valid }.sorted { $0.date < $1.date }
        let grouped = Dictionary(grouping: included) { Days.day($0.date) }
        entries = grouped
        counts = (0...2).map { g in grouped.values.filter { list in list.contains { $0.group == g } }.count }
    }
    static func dayCount(_ n: Int) -> String { "\(n) " + (n == 1 ? "day" : "days") }
    static func entryCount(_ n: Int) -> String { "\(n) " + (n == 1 ? "entry" : "entries") }
    var range: String {
        guard let a = days.first, let b = days.last else { return "" }
        return Days.format(a, Days.calendar.isDate(a,equalTo:b,toGranularity:.year) ? "MMM d" : "MMM d, yyyy") + " – " + Days.format(b,"MMM d, yyyy")
    }
    var text: String {
        var lines = ["Gut Diary · \(range)", "Days by Bristol type (once per matching group per day)"]
        for (i,label) in Self.labels.enumerated() { lines.append("\(label) · \(Self.dayCount(counts[i]))") }
        lines.append("")
        for d in days {
            let list = entries[d] ?? []
            lines.append(Days.format(d,"EEE, MMM d, yyyy") + " · " + Self.entryCount(list.count))
            for e in list { lines.append("  " + Days.format(e.date,"HH:mm") + " · " + e.details) }
        }
        return lines.joined(separator:"\n")
    }
}

enum DiaryIssue: Error { case damaged, unavailable, tooBig, invalid }

struct Archive: Codable {
    let version: Int
    let entries: [Record]

    static func read(_ data: Data?) throws -> [Record] {
        guard let data else { return [] }
        let decoder = JSONDecoder()
        let records: [Record]
        if let prior = try? decoder.decode([Record].self, from:data) {
            records = prior
        } else {
            let saved = try decoder.decode(Self.self, from:data)
            guard saved.version == 1 else { throw DiaryIssue.damaged }
            records = saved.entries
        }
        guard records.allSatisfy({ $0.valid }), Set(records.map(\.id)).count == records.count else { throw DiaryIssue.damaged }
        return records
    }
    static func write(_ records: [Record]) throws -> Data {
        guard records.allSatisfy({ $0.valid }), Set(records.map(\.id)).count == records.count else { throw DiaryIssue.invalid }
        let data = try JSONEncoder().encode(Self(version:1,entries:records))
        guard data.count <= 5_000_000 else { throw DiaryIssue.tooBig }
        return data
    }
}

enum Phase { case loading, ready, failed }
struct Ledger {
    private(set) var records: [Record] = []
    private(set) var phase = Phase.loading
    mutating func load(_ data: Data?) throws {
        phase = .failed
        records = try Archive.read(data)
        phase = .ready
    }
    func changed(_ record: Record, deleting: Bool, now: Date) throws -> Ledger {
        guard phase == .ready else { throw DiaryIssue.unavailable }
        var copy = self
        if deleting {
            guard records.contains(record) else { throw DiaryIssue.invalid }
            copy.records.removeAll { $0.id == record.id }
        } else {
            guard record.problem(at: now) == nil else { throw DiaryIssue.invalid }
            if let i = records.firstIndex(where:{ $0.id == record.id }) { copy.records[i] = record }
            else { copy.records.append(record) }
        }
        return copy
    }
}

struct Landing {
    let entry: Record
    let token = UUID()
    let start = Date()
}

final class DiaryModel: ObservableObject {
    static let shared = DiaryModel()
    static let file = "gut-diary.json"
    @Published var ledger = Ledger()
    @Published var busy = false
    @Published var today = Days.day(Days.local())
    @Published var notice = ""
    @Published var landing: Landing?
    private var observers = Set<AnyCancellable>()
    private var started = false

    init() {
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.syncDay() }.store(in:&observers)
        }
    }
    func syncDay() {
        let d = Days.day(Days.local())
        if d != today { today = d }
    }
    @MainActor func start(retry: Bool = false) async {
        syncDay()
        guard !started || (retry && ledger.phase == .failed) else { return }
        started = true
        ledger = Ledger()
        var next = Ledger()
        do {
            let names = try await DM.dataNames()
            let data: Data?
            if names.contains(Self.file) {
                guard let existing = try await DM.dataGet(Self.file) else { throw DiaryIssue.unavailable }
                data = existing
            } else { data = nil }
            try next.load(data)
            ledger = next
        } catch {
            // Both unavailable storage and an unsupported archive block writes.
            ledger = Ledger.failed
        }
    }
    @MainActor func commit(_ record: Record, deleting: Bool = false) async -> Bool {
        guard !busy, ledger.phase == .ready else { return false }
        syncDay()
        busy = true
        defer { busy = false }
        do {
            let next = try ledger.changed(record, deleting:deleting, now:Days.local())
            let data = try Archive.write(next.records)
            try await DM.dataSet(Self.file, data)
            ledger = next
            landing = deleting ? nil : Landing(entry:record)
            notice = ""
            return true
        } catch DiaryIssue.tooBig {
            notice = "Diary full. Copy your entries before removing any."
        } catch {
            notice = "Couldn’t save changes. Please try again."
        }
        return false
    }
}
extension Ledger {
    static var failed: Ledger { Ledger(records:[],phase:.failed) }
}
