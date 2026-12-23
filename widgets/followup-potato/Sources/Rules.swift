import Foundation

// An action belongs to a civil date, even across time zones or a DST change.
struct Day: Codable, Comparable, Hashable {
    private let stamp: Int
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_US_POSIX")
        cal.timeZone = .autoupdatingCurrent
        return cal
    }
    var year: Int { stamp / 10000 }
    var month: Int { stamp / 100 % 100 }
    var day: Int { stamp % 100 }
    init(_ date: Date = Date()) {
        let parts = Self.calendar.dateComponents([.year,.month,.day], from: date)
        stamp = min(9999,max(1,parts.year ?? 1970))*10000 + (parts.month ?? 1)*100 + (parts.day ?? 1)
    }
    init?(_ y: Int, _ m: Int, _ d: Int) {
        guard (1...9999).contains(y), (1...12).contains(m), (1...31).contains(d) else { return nil }
        stamp = y*10000 + m*100 + d
        guard let date, Day(date) == self else { return nil }
    }
    init(from decoder: Decoder) throws {
        let i = try decoder.singleValueContainer().decode(Int.self)
        guard let valid = Day(i/10000, i/100%100, i%100) else { throw Issue("Invalid saved date.") }
        self = valid
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(stamp)
    }
    static func < (l: Day,r: Day) -> Bool { l.stamp < r.stamp }
    var date: Date? { Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) }
    var weekday: Int { date.map { Self.calendar.component(.weekday, from:$0) } ?? 1 }
    func plus(_ count: Int, unit: Calendar.Component = .day) -> Day {
        guard (-3660000...3660000).contains(count), (unit == .day || unit == .month),
              let date, let result = Self.calendar.date(byAdding:unit,value:count,to:date),
              Self.calendar.component(.era,from:result) == 1, Self.calendar.component(.year,from:result) <= 9999
        else { return self }
        return Day(result)
    }
    func until(_ end: Day) -> Int {
        guard let a = date, let b = end.date else { return 0 }
        return Self.calendar.dateComponents([.day],from:a,to:b).day ?? 0
    }
    static let months = "January February March April May June July August September October November December".components(separatedBy:" ")
    static let weekdays = "Sunday Monday Tuesday Wednesday Thursday Friday Saturday".components(separatedBy:" ")
    var monthName: String { Self.months[month-1] }
    var short: String { "\(monthName.prefix(3)) \(day)" }
    var full: String { "\(short), \(year)" }
    var label: String { "\(Self.weekdays[weekday-1].prefix(3)), \(full)" }

    static func startsDate(_ phrase: String) -> Bool {
        if phrase.first?.isNumber == true { return true }
        let first = phrase.prefix(while: \.isLetter).lowercased()
        if ["today","tomorrow","yesterday","next"].contains(first) { return true }
        return (weekdays + months).contains {
            $0.lowercased() == first || $0.prefix(3).lowercased() == first
        }
    }

    func resolve(_ phrase: String) -> Day? {
        let word = phrase.lowercased().trimmingCharacters(in: CharacterSet(charactersIn:".! "))
        if word == "today" { return self }
        if word == "tomorrow" { return plus(1) }
        if word == "yesterday" { return plus(-1) }
        let next = word.hasPrefix("next ")
        let name = next ? String(word.dropFirst(5)) : word
        if let i = Self.weekdays.firstIndex(where: { $0.lowercased() == name || $0.prefix(3).lowercased() == name }) {
            let delta = (i+1-weekday+7)%7
            return plus(next && delta == 0 ? 7 : delta)
        }
        let p = word.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map(String.init)
        guard (2...3).contains(p.count), let index = Self.months.firstIndex(where: {
            $0.lowercased() == p[0] || $0.prefix(3).lowercased() == p[0]
        }), let d = Int(p[1]) else { return nil }
        if p.count == 3 { return Int(p[2]).flatMap { Day($0,index+1,d) } }
        // The earliest matching day in this window can be in the previous year.
        let earliest = plus(-3,unit:.month)
        for y in earliest.year...min(9999,year+8) {
            if let match = Day(y,index+1,d), match >= earliest { return match }
        }
        return nil
    }
}

struct Issue: Error {
    let message: String
    init(_ message: String) { self.message = message }
}
extension String {
    var clean: String { trimmingCharacters(in:.whitespacesAndNewlines) }
    var personKey: String { split(whereSeparator:\.isWhitespace).joined(separator:" ").lowercased() }
}

enum Heat: Int { case finished, idle, cool, warm, hot, late }

struct Handoff: Codable, Equatable {
    let from: String
    let to: String
    let day: Day
}

struct Potato: Codable, Equatable, Identifiable {
    var id = UUID()
    var owner: String
    var title: String
    var meeting: String
    var due: Day
    var deferred: Day?
    var finished: Day?
    var trail: [Handoff]?
    var target: Day { deferred ?? due }
    var onTime: Bool { finished.map { $0 <= due } ?? false }
    func heat(_ now: Day) -> Heat {
        if finished != nil { return .finished }
        switch now.until(target) {
        case ..<0: return .late
        case 0: return .hot
        case 1...2: return .warm
        default: return .cool
        }
    }
    func status(_ now: Day) -> String {
        if finished != nil { return onTime ? "On time" : "Finished late" }
        let d = now.until(target)
        if d < 0 { return "\(-d) day\(d == -1 ? "" : "s") late" }
        if d == 0 { return "Due today" }
        if d == 1 { return "Tomorrow" }
        return "In \(d) days"
    }
    mutating func pass(to name:String, on day:Day) throws {
        guard finished == nil, !name.clean.isEmpty, name.personKey != owner.personKey else {
            throw Issue("Choose a different holder.")
        }
        trail = (trail ?? []) + [Handoff(from:owner,to:name.clean,day:day)]
        owner = name.clean
    }
    mutating func snooze(to day:Day, today:Day) throws {
        guard finished == nil, day > max(today,target) else { throw Issue("Pick a later date.") }
        deferred = day
    }
}

enum Capture {
    static func parse(_ lines:String, meeting:String, fallback:Day, today:Day) throws -> [Potato] {
        guard !meeting.clean.isEmpty else { throw Issue("Give the meeting a name.") }
        var result = [Potato]()
        let rows = lines.split(omittingEmptySubsequences:false,whereSeparator:\.isNewline)
        for (n,raw) in rows.enumerated() {
            let line = String(raw)
            if line.clean.isEmpty { continue }
            // Both strings are stored for each action. Reject a paste that would
            // exceed the local budget before expanding a repeated meeting name.
            if result.count >= Ledger.limit / max(100,meeting.utf8.count) {
                throw Issue("This batch is too large for local storage. Try fewer lines.")
            }
            let bad = Issue("Line \(n+1) needs a name, a colon and an action.")
            guard let colon = line.firstIndex(of:":") else { throw bad }
            let owner = String(line[..<colon]).clean
            var title = String(line[line.index(after:colon)...]).clean
            var due = fallback
            if let r = title.range(of:" by ",options:[.backwards,.caseInsensitive]) {
                let phrase = String(title[r.upperBound...]).clean
                if Day.startsDate(phrase) {
                    guard let parsed = today.resolve(phrase) else {
                        throw Issue("Check the date on line \(n+1). Use “by Friday” or remove the date to use the picker.")
                    }
                    title = String(title[..<r.lowerBound]).clean
                    due = parsed
                }
            }
            guard !owner.isEmpty, !title.isEmpty else { throw bad }
            result.append(Potato(owner:owner,title:title,meeting:meeting.clean,due:due))
        }
        guard !result.isEmpty else { throw Issue("Add at least one action.") }
        return result
    }
}

struct Draft: Codable, Equatable {
    var meeting = ""
    var lines = ""
    var date: Day?
    var editID: UUID?
    var owner = ""
}

struct Book: Codable, Equatable {
    var version = 2
    var items = [Potato]()
    var draft: Draft?
    var edits: [UUID:Draft]?
    var recipients: [UUID:String]?
    func list(person:String? = nil, done:Bool = false) -> [Potato] {
        items.filter {
            ($0.finished != nil) == done && (person == nil || $0.owner.personKey == person?.personKey)
        }.sorted { a,b in
            if let first = a.finished, let second = b.finished { return first > second }
            return a.target < b.target
        }
    }
    var people: [String] {
        var names = [String:String]()
        for p in items {
            for h in p.trail ?? [] { names[h.from.personKey] = h.from }
            names[p.owner.personKey] = p.owner
        }
        return names.values.sorted { $0.personKey < $1.personKey }
    }
    func nudge(_ person:String) -> String? {
        let tasks = list(person:person)
        guard !tasks.isEmpty else { return nil }
        let lines = tasks.map { p in
            let date = p.deferred == nil ? "due \(p.due.full)" : "follow up \(p.target.full), originally due \(p.due.full)"
            return "• \(p.title) (\(p.meeting), \(date))"
        }
        return "Hi \(person.clean), could you please share an update on these open actions?\n\n" + lines.joined(separator:"\n") + "\n\nThank you."
    }
    func onTime(_ name:String) -> Int { list(person:name,done:true).filter(\.onTime).count }
    func overdue(_ today:Day) -> Int { items.filter { $0.finished == nil && $0.target < today }.count }
}

// A nil read is the only signal for first run. A failed read never opens the write gate.
struct Ledger {
    private(set) var ready = false
    static let limit = 500_000
    mutating func read(_ text:String?) throws -> Book {
        ready = false
        var book = Book()
        if let text {
            let data = Data(text.utf8)
            let decoder = JSONDecoder()
            if text.clean.hasPrefix("[") { book.items = try decoder.decode([Potato].self,from:data) }
            else { book = try decoder.decode(Book.self,from:data) }
            guard (1...2).contains(book.version), Set(book.items.map(\.id)).count == book.items.count,
                  book.items.allSatisfy({ !$0.owner.clean.isEmpty && !$0.title.clean.isEmpty }) else {
                throw Issue("Unrecognized saved actions.")
            }
            book.version = 2
        }
        ready = true
        return book
    }
    func save(_ book:Book) throws -> String {
        guard ready else { throw Issue("Read your actions first.") }
        let data = try JSONEncoder().encode(book)
        guard data.count <= Self.limit else { throw Issue("Storage is full. Shorten the draft or remove an old action.") }
        return String(decoding:data,as:UTF8.self)
    }
}
