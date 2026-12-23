import Foundation

enum StoryRules {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }

    static func day(_ date: Date) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    static func date(_ day: Int) -> Date? {
        guard (10000101...99991231).contains(day),
              let d = calendar.date(from: DateComponents(year: day/10000, month: day/100%100, day: day%100, hour: 12)),
              self.day(d) == day else { return nil }
        return d
    }

    static func shift(_ day: Int, days: Int = 0, months: Int = 0) -> Int? {
        guard (-4000000...4000000).contains(days), (-120000...120000).contains(months),
              let base = date(day),
              let d = calendar.date(byAdding: DateComponents(month: months, day: days), to: base),
              calendar.component(.era, from: d) == 1 else { return nil }
        let result = self.day(d)
        return date(result) == nil ? nil : result
    }

    static func stamp(_ day: Int, _ pattern: String = "MMM d, yyyy") -> String {
        guard let date = date(day) else { return "Unknown date" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.dateFormat = pattern
        return f.string(from: date)
    }

    static func relative(_ day: Int, today: Int) -> String {
        if day == today { return "Today" }
        if day == shift(today, days: -1) { return "Yesterday" }
        if day == shift(today, days: 1) { return "Tomorrow" }
        return stamp(day)
    }

    static func number(_ n: Int) -> String {
        n.formatted(.number.locale(Locale(identifier: "en_US")))
    }
    static func books(_ n: Int) -> String { number(n) + (n == 1 ? " book" : " books") }
    static func nights(_ n: Int) -> String { number(n) + (n == 1 ? " night" : " nights") }

    static func title(_ raw: String) -> String? {
        let value = raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !value.isEmpty, value.count <= 300, value.utf8.count <= 2400,
              value.unicodeScalars.contains(where: { !$0.properties.isDefaultIgnorableCodePoint }),
              !value.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) else { return nil }
        return value
    }

    static func key(_ title: String) -> String {
        title.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    static func goal(_ raw: String) -> Int? {
        guard raw.utf8.count < 64 else { return nil }
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.range(of: #"^([0-9]+|[1-9][, .][0-9]{3})$"#, options: .regularExpression) != nil,
              let value = Int(s.filter(\.isNumber)), (1...9999).contains(value) else { return nil }
        return value
    }
}

struct Reading: Codable, Identifiable, Equatable {
    var id: UUID
    var title: String
    var day: Int
    init(title: String, day: Int) {
        id = UUID()
        self.title = title
        self.day = day
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        // The first format had only the title and the calendar day.
        id = try box.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try box.decode(String.self, forKey: .title)
        day = try box.decode(Int.self, forKey: .day)
    }
    var key: String { StoryRules.key(title) }
}

struct StoryDraft: Codable, Equatable {
    var title = ""
    var day: Int?
    var editID: UUID?
    var goal: String?
    var pendingTitle: String?
    var pendingDay: Int?

    mutating func begin(_ reading: Reading) {
        pendingTitle = title
        pendingDay = day
        title = reading.title
        day = reading.day
        editID = reading.id
    }

    mutating func finish() {
        self = StoryDraft(title: pendingTitle ?? "", day: pendingDay)
    }
}

enum JournalError: Error { case invalid, tooLarge }

struct Journal: Equatable, Codable {
    var entries = [Reading]()
    var goal = 1000
    var pins = Set<String>()
    var draft = StoryDraft()
    var version = 2

    init() {}
    enum CodingKeys: CodingKey { case entries, goal, pins, draft, version }
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        let v = try box.decodeIfPresent(Int.self, forKey: .version) ?? 1
        guard v == 1 || v == 2 else { throw JournalError.invalid }
        entries = try box.decode([Reading].self, forKey: .entries)
        goal = try box.decodeIfPresent(Int.self, forKey: .goal) ?? 1000
        pins = try box.decodeIfPresent(Set<String>.self, forKey: .pins) ?? []
        draft = try box.decodeIfPresent(StoryDraft.self, forKey: .draft) ?? StoryDraft()
        guard (1...9999).contains(goal), Set(entries.map(\.id)).count == entries.count,
              draft.pendingDay.map({ StoryRules.date($0) != nil }) ?? true,
              draft.day.map({ StoryRules.date($0) != nil }) ?? true else { throw JournalError.invalid }
        for i in entries.indices {
            guard let clean = StoryRules.title(entries[i].title), StoryRules.date(entries[i].day) != nil else {
                throw JournalError.invalid
            }
            entries[i].title = clean
        }
    }

    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count < 4_900_000 else { throw JournalError.tooLarge }
        return data
    }

    var left: Int { max(0, goal - entries.count) }
    mutating func remove(_ id: UUID) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        let key = entries.remove(at: i).key
        if !entries.contains(where: { $0.key == key }) { pins.remove(key) }
        if draft.editID == id { draft.finish() }
    }

    mutating func record(_ raw: String, on day: Int, today: Int, replacing id: UUID? = nil) -> String? {
        guard let title = StoryRules.title(raw) else { return "Enter a title of 1 to 300 characters." }
        guard day >= 19000101, day <= today, StoryRules.date(day) != nil else {
            return "Pick today or an earlier date from 1900 onward."
        }
        if let id {
            guard let i = entries.firstIndex(where: { $0.id == id }) else { return "That reading was removed." }
            let old = entries[i].key
            entries[i].title = title
            entries[i].day = day
            if pins.contains(old), !entries.contains(where: { $0.key == old }) {
                pins.remove(old)
                pins.insert(entries[i].key)
            }
        } else {
            entries.append(Reading(title: title, day: day))
        }
        return nil
    }
}

struct Favourite: Identifiable {
    var reading: Reading
    var count: Int
    var id: String { reading.key }
}

struct StoryStats {
    static let minimumNights = 7
    static let windowNights = 28
    let sorted: [Reading]
    let months: [Int]
    let piles: [Int:[Reading]]
    let ranked: [Favourite]
    let streak: Int
    let recent: Int
    let paceDays: Int
    let forecast: Int?
    let reached: Int?

    var finishText: String {
        if let date = reached ?? forecast { return StoryRules.stamp(date) }
        return paceDays < Self.minimumNights ? "After \(StoryRules.nights(Self.minimumNights))" : "No estimate"
    }

    var periodText: String {
        switch paceDays {
        case 0: return "Books read"
        case 1: return "Today"
        case Self.windowNights: return "Last 4 weeks"
        default: return "Last \(StoryRules.nights(paceDays))"
        }
    }

    init(_ journal: Journal, today: Int) {
        let ordered = journal.entries.reversed().sorted { $0.day > $1.day }
        sorted = ordered
        let groups = Dictionary(grouping: ordered) { $0.day / 100 * 100 + 1 }
        piles = groups
        months = groups.keys.sorted(by: >)
        let counts = Dictionary(grouping: ordered, by: \.key)
        ranked = counts.values.compactMap { list in
            list.first.map { Favourite(reading: $0, count: list.count) }
        }.sorted { a,b in
            if a.count != b.count { return a.count > b.count }
            if a.reading.day != b.reading.day { return a.reading.day > b.reading.day }
            return a.id < b.id
        }
        let days = Set(ordered.map(\.day))
        var end = days.contains(today) ? today : StoryRules.shift(today, days: -1)
        var length = 0
        while let d = end, days.contains(d) {
            length += 1
            end = StoryRules.shift(d, days: -1)
        }
        streak = length
        // The earliest reading can be backdated. Count calendar days, including
        // both endpoints and every quiet night, even across daylight saving.
        let cutoff = StoryRules.shift(today, days: 1 - Self.windowNights) ?? today
        let start = max(ordered.last?.day ?? today, cutoff)
        if !ordered.isEmpty, start <= today,
           let first = StoryRules.date(start), let last = StoryRules.date(today),
           let elapsed = StoryRules.calendar.dateComponents([.day], from: first, to: last).day {
            paceDays = min(Self.windowNights, elapsed + 1)
        } else {
            paceDays = 0
        }
        let n = ordered.filter { $0.day >= start && $0.day <= today }.count
        recent = n
        reached = journal.left == 0 ? ordered[ordered.count - journal.goal].day : nil
        // Ceiling of remaining books divided by readings per calendar day.
        forecast = paceDays >= Self.minimumNights && n > 0 && journal.left > 0
            ? StoryRules.shift(today, days: (journal.left * paceDays + n - 1) / n) : nil
    }
}
