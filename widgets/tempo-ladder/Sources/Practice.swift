import Foundation

enum PracticeDay {
    // Local civil dates, represented at UTC noon so day arithmetic never hits a DST gap.
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return cal
    }

    static func local(_ instant: Date = Date(), zone: TimeZone = .current) -> Date {
        var local = calendar
        local.timeZone = zone
        var components = local.dateComponents([.year, .month, .day], from: instant)
        components.hour = 12
        return calendar.date(from: components) ?? instant
    }

    static func offset(_ day: Date, _ amount: Int) -> Date {
        calendar.date(byAdding: .day, value: amount, to: day) ?? day
    }

    static func key(_ day: Date) -> String {
        let cal = calendar
        return String(format: "%04d-%02d-%02d", cal.component(.year, from: day),
                      cal.component(.month, from: day), cal.component(.day, from: day))
    }

    static func parse(_ key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3, let y = Int(parts[0]), (1...9999).contains(y),
              let m = Int(parts[1]), (1...12).contains(m),
              let d = Int(parts[2]), (1...31).contains(d),
              let date = calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12)),
              self.key(date) == key else { return nil }
        return date
    }

    static func label(_ day: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.dateFormat = "MMM d"
        return format.string(from: day)
    }
}

struct Settings: Codable, Equatable {
    var start: Int
    var goal: Int
    var step: Int
    var beats: Int

    var valid: Bool {
        (20...300).contains(start) && (start...300).contains(goal)
            && (1...280).contains(step) && (1...16).contains(beats)
    }
}

struct Draft: Codable {
    var editing: UUID?
    var name = ""
    var start = "60"
    var goal = "120"
    var step = "4"
    var beats = "4"

    init(_ p: Passage? = nil) {
        if let p {
            editing = p.id
            name = p.name
            start = String(p.settings.start)
            goal = String(p.settings.goal)
            step = String(p.settings.step)
            beats = String(p.settings.beats)
        }
    }

    var title: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var settings: Settings? {
        guard let a = Int(start), let b = Int(goal), let s = Int(step), let n = Int(beats) else { return nil }
        let values = Settings(start: a, goal: b, step: s, beats: n)
        return values.valid ? values : nil
    }

    func warning(_ passages: [Passage]) -> String? {
        if title.isEmpty { return "Give this passage a name to save it." }
        if title.count > 60 { return "Keep the name to 60 characters or fewer." }
        if passages.contains(where: { $0.id != editing && $0.name.caseInsensitiveCompare(title) == .orderedSame }) {
            return "Choose a different name for this passage."
        }
        if settings == nil { return "Use whole numbers in range, with goal at least start." }
        return nil
    }
}

struct Passage: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var settings: Settings
    var tempo: Int
    var streak = 0
    var best: Int
    var history: [String: Int] = [:]

    init(name: String, settings: Settings) {
        self.name = name
        self.settings = settings
        tempo = settings.start
        best = tempo
    }

    mutating func record(_ day: Date) {
        let key = PracticeDay.key(day)
        history[key] = max(tempo, history[key] ?? 0)
        best = max(best, tempo)
    }

    mutating func rate(clean: Bool, on day: Date) {
        record(day)
        streak = clean ? streak + 1 : 0
        if !clean {
            tempo = max(settings.start, tempo - settings.step)
        } else if streak == 3 {
            tempo = min(settings.goal, tempo + settings.step)
            streak = 0
        }
        record(day)
    }

    func earlier(than first: Date) -> Date? {
        let key = PracticeDay.key(first)
        return history.keys.filter { $0 < key }.max().flatMap(PracticeDay.parse)
    }

    enum CodingKeys: String, CodingKey {
        case id, name, settings, tempo, streak, best, history
    }

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        id = try data.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try data.decode(String.self, forKey: .name)
        settings = try data.decode(Settings.self, forKey: .settings)
        guard settings.valid else { throw ArchiveError.invalid }
        let oldTempo = try data.decodeIfPresent(Int.self, forKey: .tempo) ?? settings.start
        tempo = min(settings.goal, max(settings.start, oldTempo))
        let oldStreak = try data.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        streak = (0...2).contains(oldStreak) ? oldStreak : 0
        history = try data.decodeIfPresent([String: Int].self, forKey: .history) ?? [:]
        guard history.allSatisfy({ PracticeDay.parse($0.key) != nil && (1...300).contains($0.value) }) else {
            throw ArchiveError.invalid
        }
        let saved = try data.decodeIfPresent(Int.self, forKey: .best) ?? tempo
        best = max(tempo, history.values.max() ?? 0, (1...300).contains(saved) ? saved : 0)
    }
}

enum ArchiveError: Error { case invalid, full }

struct Notebook: Codable {
    var version = 2
    var passages: [Passage] = []
    var selected: UUID?
    var draft: Draft?

    init() {}

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        version = try data.decodeIfPresent(Int.self, forKey: .version) ?? 1
        passages = try data.decode([Passage].self, forKey: .passages)
        selected = try data.decodeIfPresent(UUID.self, forKey: .selected)
        draft = try data.decodeIfPresent(Draft.self, forKey: .draft)
    }

    var current: Passage? { passages.first { $0.id == selected } ?? passages.first }

    mutating func replace(_ p: Passage) {
        if let index = passages.firstIndex(where: { $0.id == p.id }) {
            passages[index] = p
        } else {
            passages.append(p)
        }
        selected = p.id
    }

    mutating func commit(_ form: Draft) {
        guard let settings = form.settings, form.warning(passages) == nil else { return }
        var p = Passage(name: form.title, settings: settings)
        if let id = form.editing {
            guard let existing = passages.first(where: { $0.id == id }) else { return }
            p = existing
            p.name = form.title
            if settings != p.settings {
                p.tempo = settings.start == p.settings.start ? min(p.tempo, settings.goal) : settings.start
                p.best = max(p.best, p.tempo)
                p.streak = 0
                p.settings = settings
            }
        }
        replace(p)
        draft = nil
    }

    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count < 5_000_000 else { throw ArchiveError.full }
        return data
    }

    static func read(_ data: Data?) throws -> Notebook {
        guard let data else { return Notebook() }
        let decoder = JSONDecoder()
        var book = Notebook()
        if let old = try? decoder.decode([Passage].self, from: data) {
            book.passages = old
        } else {
            book = try decoder.decode(Notebook.self, from: data)
        }
        let ids = Set(book.passages.map(\.id))
        guard (1...2).contains(book.version), ids.count == book.passages.count else { throw ArchiveError.invalid }
        if let target = book.draft?.editing, !ids.contains(target) { throw ArchiveError.invalid }
        book.selected = book.current?.id
        book.version = 2
        return book
    }
}
