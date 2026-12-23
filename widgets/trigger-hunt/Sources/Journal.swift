import Foundation
import SwiftUI
import DockMagicKit

enum RecordKind: String, Codable { case meal, symptom }

struct Entry: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: RecordKind
    var time: Date
    var foods: [String] = []
    var strength: Int = 3
}

enum FoodTags {
    static func key(_ label: String) -> String {
        label.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    static func parse(_ input: String) -> [String] {
        var seen = Set<String>()
        return input.components(separatedBy: CharacterSet(charactersIn: ",;，；").union(.newlines))
            .compactMap {
                let tag = $0.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
                guard !tag.isEmpty, seen.insert(key(tag)).inserted else { return nil }
                return tag
            }
    }
}

enum Clock {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "en_US")
        c.timeZone = .current
        return c
    }

    static func label(_ date: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.dateFormat = format
        return f.string(from: date)
    }

    static func minute(_ date: Date) -> Date {
        calendar.dateInterval(of: .minute, for: date)?.start ?? date
    }

    static func changingDay(_ time: Date, to day: Date) -> Date {
        let c = calendar
        return c.date(bySettingHour: c.component(.hour, from: time), minute: c.component(.minute, from: time), second: 0, of: day) ?? day
    }

    static func setting(_ component: Calendar.Component, to value: Int, on time: Date,
                        in c: Calendar = calendar) -> Date? {
        let h = component == .hour ? value : c.component(.hour, from: time)
        let m = component == .minute ? value : c.component(.minute, from: time)
        guard (0..<24).contains(h), (0..<60).contains(m),
              let result = c.date(bySettingHour:h, minute:m, second:0, of:time),
              c.isDate(result, inSameDayAs:time), c.component(.hour,from:result) == h,
              c.component(.minute,from:result) == m else { return nil }
        return result
    }

    static func stepMinute(_ time: Date, by delta: Int, in c: Calendar = calendar) -> Date? {
        guard delta == -1 || delta == 1 else { return nil }
        return c.date(byAdding:.minute, value:delta, to:time)
    }
}

struct Draft: Codable, Equatable {
    var original: UUID?
    var kind: RecordKind
    var time: Date
    var text = ""
    var strength = 3

    init(_ kind: RecordKind, now: Date = Date()) {
        self.kind = kind
        time = Clock.minute(now)
    }
    init(editing entry: Entry) {
        original = entry.id
        kind = entry.kind
        time = entry.time
        text = entry.foods.joined(separator: ", ")
        strength = entry.strength
    }

    var tags: [String] { FoodTags.parse(text) }
    func problem(now: Date) -> String? {
        guard time <= now else { return "Choose a time that has already passed." }
        if kind == .meal {
            if tags.isEmpty { return "Enter at least one food." }
            if text.utf8.count > 32768 { return "Please shorten this meal to 32 KB." }
        } else if !(1...5).contains(strength) { return "Choose a strength from 1 to 5." }
        return nil
    }
}

struct Journal: Equatable, Codable {
    var entries: [Entry] = []
    var hours = 24
    var draft: Draft?
    static let file = "trigger-hunt.json"
    enum Problem: Error { case invalid, full }
    enum CodingKeys: String, CodingKey { case version, entries, hours, draft }

    init() {}
    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        guard try data.decodeIfPresent(Int.self, forKey: .version) ?? 1 <= 2 else { throw Problem.invalid }
        entries = try data.decode([Entry].self, forKey: .entries)
        hours = Self.window(try data.decodeIfPresent(Int.self, forKey: .hours) ?? 24)
        draft = try data.decodeIfPresent(Draft.self, forKey: .draft)
        var ids = Set<UUID>()
        for i in entries.indices {
            guard ids.insert(entries[i].id).inserted, Self.valid(entries[i].time) else { throw Problem.invalid }
            entries[i].strength = min(5, max(1, entries[i].strength))
            if entries[i].kind == .meal {
                entries[i].foods = FoodTags.parse(entries[i].foods.joined(separator: ","))
                if entries[i].foods.isEmpty { throw Problem.invalid }
            }
        }
        if let d = draft {
            guard Self.valid(d.time), d.original.map(ids.contains) ?? true else { throw Problem.invalid }
            draft?.strength = min(5, max(1, d.strength))
        }
    }

    func encode(to encoder: Encoder) throws {
        var data = encoder.container(keyedBy: CodingKeys.self)
        try data.encode(2, forKey: .version)
        try data.encode(entries, forKey: .entries)
        try data.encode(hours, forKey: .hours)
        try data.encodeIfPresent(draft, forKey: .draft)
    }

    static func valid(_ date: Date) -> Bool {
        date >= Date.distantPast && date <= Date.distantFuture
    }
    static func window(_ value: Int) -> Int { min(168, max(1, value)) }
    func saved() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count < 4_950_000 else { throw Problem.full }
        return data
    }
    static func read(_ data: Data?) throws -> Journal {
        guard let data else { return Journal() }
        if let old = try? JSONDecoder().decode([Entry].self, from: data) {
            var journal = Journal()
            journal.entries = old
            return try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(journal))
        }
        return try JSONDecoder().decode(Journal.self, from: data)
    }

    @discardableResult mutating func commit(now: Date = Date()) -> Bool {
        guard let d = draft, d.problem(now: now) == nil, Self.valid(d.time) else { return false }
        let record = Entry(id: d.original ?? UUID(), kind: d.kind, time: d.time,
                           foods: d.kind == .meal ? d.tags : [], strength: d.strength)
        if let id = d.original {
            guard let i = entries.firstIndex(where: { $0.id == id }) else { return false }
            entries[i] = record
        } else { entries.append(record) }
        draft = nil
        return true
    }
    mutating func delete(_ id: UUID) {
        entries.removeAll { $0.id == id }
        if draft?.original == id { draft = nil }
    }
}

struct FoodResult: Identifiable {
    let id: String
    let name: String
    var meals = 0
    var waiting = 0
    var matches = 0
    var otherMeals = 0
    var otherMatches = 0
    var rate: Double { meals > 0 ? Double(matches) / Double(meals) : 0 }
    static func percent(_ hits: Int, _ count: Int) -> String {
        guard count > 0 else { return "No meals" }
        return "\(Int((Double(min(count,max(0,hits))) / Double(count) * 100).rounded()))%"
    }
    var percent: String { Self.percent(matches, meals) }
}

struct Findings {
    static let minimum = 5
    var days = 0
    var meals = 0
    var waiting = 0
    var nextChange: Date?
    var waitingLabel: String { "\(waiting) " + (waiting == 1 ? "meal" : "meals") + " still waiting" }
    var matched = 0
    var results: [FoodResult] = []
    var pending: [FoodResult] = []
    var leader: FoodResult? { results.first.flatMap { $0.matches > 0 ? $0 : nil } }
    var closest: FoodResult? { pending.first }
    var daysLabel: String { "\(days) " + (days == 1 ? "day" : "days") }
    var needed: Int { Self.minimum - (closest?.meals ?? 0) }

    init(_ book: Journal, calendar: Calendar = Clock.calendar, now: Date = Date()) {
        let ordered = book.entries.filter { $0.time <= now }.sorted { $0.time < $1.time }
        days = Set(ordered.map { calendar.startOfDay(for: $0.time) }).count
        nextChange = book.entries.lazy.map(\.time).filter { $0 > now }.min()
        let onsets = ordered.filter { $0.kind == .symptom }.map(\.time)
        var cursor = 0
        var totals = [String: FoodResult]()
        let span = Double(Journal.window(book.hours)) * 3600
        for e in ordered where e.kind == .meal {
            while cursor < onsets.count && onsets[cursor] <= e.time { cursor += 1 }
            let hit = cursor < onsets.count && onsets[cursor].timeIntervalSince(e.time) <= span
            // Only known outcomes belong in either denominator. Count the
            // waiting meal once here, even if it has several food tags.
            let closes = e.time.addingTimeInterval(span)
            let open = !hit && now < closes
            if open {
                waiting += 1
                nextChange = min(nextChange ?? closes, closes)
            } else {
                meals += 1
            }
            if hit { matched += 1 }
            var seen = Set<String>()
            for tag in e.foods {
                let key = FoodTags.key(tag)
                guard seen.insert(key).inserted else { continue }
                var item = totals[key] ?? FoodResult(id: key, name: tag)
                if open { item.waiting += 1 } else { item.meals += 1 }
                if hit { item.matches += 1 }
                totals[key] = item
            }
        }
        for var item in totals.values {
            if item.meals >= Self.minimum {
                item.otherMeals = meals - item.meals
                item.otherMatches = matched - item.matches
                results.append(item)
            } else {
                item.matches = 0
                pending.append(item)
            }
        }
        results.sort {
            if $0.rate != $1.rate { return $0.rate > $1.rate }
            return $0.meals != $1.meals ? $0.meals > $1.meals : $0.id < $1.id
        }
        pending.sort {
            if $0.meals != $1.meals { return $0.meals > $1.meals }
            return $0.waiting != $1.waiting ? $0.waiting > $1.waiting : $0.id < $1.id
        }
    }
}

enum FileState { case loading, ready, failed, unsaved, full }

final class CaseFile: ObservableObject {
    static let shared = CaseFile()
    @Published private(set) var book = Journal()
    @Published private(set) var stats = Findings(Journal())
    @Published private(set) var state: FileState = .loading
    private var sampleOnly = false
    private var reading = false
    private var writing = false
    private var dirty = false
    private var deadlineTask: Task<Void, Never>?

    @MainActor func load() async {
        refreshIfDue()
        guard !sampleOnly, !reading, state == .loading || state == .failed else { return }
        reading = true
        state = .loading
        defer { reading = false }
        do {
            book = try Journal.read(try await DM.dataGet(Journal.file))
            recount()
            state = .ready
        } catch { state = .failed }
    }
    @MainActor func refreshIfDue() {
        let now = Date()
        guard !sampleOnly, let deadline = stats.nextChange, now >= deadline else { return }
        recount()
    }

    // The journal has just one pending wake, shared by all views. A new
    // outcome or window setting supersedes the previous deadline.
    @MainActor private func recount() {
        deadlineTask?.cancel()
        deadlineTask = nil
        stats = Findings(book)
        guard !sampleOnly, let deadline = stats.nextChange else { return }
        deadlineTask = Task { [weak self] in
            do {
                let delay = deadline.timeIntervalSinceNow
                if delay > 0 { try await Task.sleep(for: .seconds(delay)) }
            } catch { return }
            guard !Task.isCancelled else { return }
            self?.recount()
        }
    }
    @MainActor func update(recount: Bool = true, _ edit: (inout Journal) -> Void) {
        guard state != .loading && state != .failed else { return }
        edit(&book)
        if recount { self.recount() }
        save()
    }
    @MainActor func save() {
        guard !sampleOnly else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    let bytes = try book.saved()
                    try await DM.dataSet(Journal.file, bytes)
                    if state != .ready { state = .ready }
                } catch Journal.Problem.full { state = .full }
                catch { state = .unsaved }
            }
        }
    }

    static func forView(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> CaseFile {
        guard preview else { return shared }
        let file = CaseFile()
        file.sampleOnly = true
        if state == .loading { return file }
        if state == .failed { file.state = .failed; return file }
        file.state = .ready
        if state == .empty { return file }
        let start = Date(timeIntervalSince1970: 1767268800)
        for i in 0..<(example == "Gathering" ? 3 : 10) {
            let date = start.addingTimeInterval(Double(i) * 86400)
            var foods = [i < 6 ? "Milk" : "Oats", i % 2 == 0 ? "Toast" : "Rice"]
            if i == 9 { foods.append("Pear") }
            if example == "Long food" { foods[0] = "Homemade sourdough bread with roasted garlic" }
            file.book.entries.append(Entry(kind: .meal, time: date, foods: foods))
            if example != "No matches" && [0,1,2,3,5,8].contains(i) {
                file.book.entries.append(Entry(kind: .symptom, time: date.addingTimeInterval(7200), strength: 1 + i % 5))
            }
        }
        if example == "Waiting" {
            file.book.entries.append(Entry(kind:.meal,time:start.addingTimeInterval(10*86400),foods:["Milk","Oats"]))
            file.book.entries.append(Entry(kind:.meal,time:start.addingTimeInterval(10*86400+7200),foods:["Toast"]))
        }
        if example == "Meal" || example == "Symptom" || example == "Time" || example == "Hour" {
            file.book.draft = Draft(example == "Meal" ? .meal : .symptom, now: start)
            if example == "Meal" { file.book.draft?.text = "Toast, Milk, Pear" }
        }
        file.stats = Findings(file.book,now:start.addingTimeInterval(10*86400+14400))
        return file
    }
}
