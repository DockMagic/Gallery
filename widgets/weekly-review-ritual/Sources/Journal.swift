import Combine
import DockMagicKit
import Foundation

// Number Mondays from 1 Jan 2001. Use civil days so the keys survive travel and DST.
struct Week {
    var calendar: Calendar
    init(_ zone: TimeZone = .current) {
        calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = zone
    }
    private var origin: Date { calendar.date(from: DateComponents(year: 2001, month: 1, day: 1))! }
    func index(_ date: Date) -> Int {
        let days = calendar.dateComponents([.day], from: origin, to: calendar.startOfDay(for: date)).day!
        return Int(floor(Double(days) / 7))
    }
    func date(_ index: Int, day: Int = 0) -> Date {
        calendar.date(byAdding: .day, value: index * 7 + day, to: origin)!
    }
    func fridays(after now: Date) -> [Date] {
        let start = index(now)
        return Array((start...start+4).compactMap {
            calendar.date(bySettingHour: 16, minute: 0, second: 0, of: date($0, day: 4))
        }.filter { $0 > now }.prefix(4))
    }
    func stamp(_ index: Int, short: Bool = false) -> String {
        let d = date(index), end = date(index, day: 6)
        let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
        let m = calendar.component(.month, from: d), n = calendar.component(.month, from: end)
        let first = "\(months[m-1]) \(calendar.component(.day, from: d))"
        if short { return first }
        let last = (m == n ? "–" : " – \(months[n-1]) ") + String(calendar.component(.day, from: end))
        return first + last + ", " + String(calendar.component(.year, from: end))
    }
    func number(_ key: Int) -> String {
        String(format: "%02d", calendar.component(.weekOfYear, from: date(key)))
    }
}

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var headline: String {
        let line = split(whereSeparator: { $0.isNewline }).lazy.map { String($0).clean }
            .first(where: { !$0.isEmpty }) ?? ""
        let stripped = line.drop(while: { "•*-– \t".contains($0) })
        return stripped.isEmpty ? line : String(stripped)
    }
}

struct Entry: Codable, Equatable {
    var wins = ""
    var problems = ""
    var lesson = ""
    var energy: Int?
    var goals = ["", "", ""]
    var page = 0
    var finished = false
    var content: Bool {
        energy != nil || ([wins, problems, lesson] + goals).contains { !$0.clean.isEmpty }
    }
    var title: String { wins.headline.isEmpty ? "A week in review" : wins.headline }
    var seed: Int {
        wins.utf8.reduce(17) { ($0 * 31 + Int($1)) % 997 }
    }
    var valid: Bool {
        goals.count == 3 && (0...4).contains(page) && (energy.map { (1...5).contains($0) } ?? true)
    }
}

struct Journal: Codable, Equatable {
    var entries: [Int: Entry] = [:]
    var reminders = true
    var issues: [Int] { entries.keys.filter { entries[$0]!.content }.sorted(by: >) }
    func priority(_ key: Int) -> (value: String, when: String) {
        for i in [key, key-1] {
            if let first = entries[i]?.goals.first?.clean, !first.isEmpty {
                return (first, i == key ? "Next week" : "This week")
            }
        }
        return ("", "Week Review")
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func decode(_ raw: String?) throws -> Self {
        guard let raw else { return Journal() }
        let result = try JSONDecoder().decode(Self.self, from: Data(raw.utf8))
        guard result.entries.allSatisfy({ (-100000...100000).contains($0.key) && $0.value.valid }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return result
    }
}

@MainActor
final class ReviewStore: ObservableObject {
    static let shared = ReviewStore()
    @Published private(set) var book = Journal()
    @Published private(set) var current = Week().index(.now)
    @Published private(set) var ready = false
    @Published private(set) var loadError = false
    @Published private(set) var saveError = false
    @Published private(set) var saving = false
    @Published private(set) var bell = false
    @Published private(set) var adjusting = false
    @Published private(set) var cancelError = false
    private var loading = false
    private var dirty = false
    private var bag = Set<AnyCancellable>()
    private let key = "week-review-v1"

    private init() {}
    func load() async {
        guard !loading, !ready else { return }
        loading = true
        defer { loading = false }
        loadError = false
        do {
            book = try Journal.decode(try await DM.storageGet(key))
            ready = true
            for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
                NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                    .sink { [weak self] _ in
                        Task { @MainActor in self?.updateDay() }
                    }.store(in: &bag)
            }
            updateDay()
        } catch { loadError = true }
    }
    func updateDay() {
        guard ready else { return }
        current = Week().index(.now)
        if book.reminders { schedule() }
    }
    func edit(_ id: Int, _ change: (inout Entry) -> Void) {
        guard ready else { return }
        change(&book.entries[id, default: Entry()])
        save()
    }
    // Serialize writes and coalesce any edits that arrive while a write is in flight.
    func save() {
        guard ready else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, book.encoded())
                    saveError = false
                } catch { saveError = true }
            }
        }
    }
    func setReminder(_ value: Bool) {
        guard ready, !adjusting else { return }
        book.reminders = value
        save()
        schedule()
    }
    // Four reusable slots stay within the scheduler's 30-day horizon.
    private func schedule() {
        guard !adjusting else { return }
        adjusting = true
        cancelError = false
        Task {
            defer { adjusting = false }
            let week = Week()
            let dates = week.fridays(after: .now)
            if book.reminders {
                do {
                    for date in dates {
                        try await DM.scheduleNotification(id: "review-\(week.index(date) % 4)",
                            title: "Week Review", body: "What went well this week? Take a moment to look back.", at: date)
                    }
                    bell = true
                } catch { bell = false }
            } else {
                for i in 0..<4 {
                    do { try await DM.cancelNotification(id: "review-\(i)") }
                    catch { cancelError = true }
                }
                bell = cancelError
            }
        }
    }
}
