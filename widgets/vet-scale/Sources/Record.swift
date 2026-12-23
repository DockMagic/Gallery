import Foundation
import DockMagicKit
import Combine

enum Pet: String, Codable, CaseIterable {
    case cat = "Cat", dog = "Dog"

    func cues(_ score: Int) -> [String] {
        let cats = [
            ["Very prominent", "Extremely narrow", "Very deep tuck, no pad"],
            ["Easy to see in short fur", "Very narrow", "Deep tuck, no pad"],
            ["Easy to feel, barely covered", "Quite distinct", "Very little padding"],
            ["Very little cover", "Clearly visible", "Slight tuck, tiny pad"],
            ["Light cover, easy to feel", "Gentle curve", "Small fat pad"],
            ["A little extra cover", "Subtle curve", "No tuck, small pad"],
            ["Hard to feel", "Hard to see", "Fuller pad, may round out"],
            ["Hidden under thick padding", "No indentation", "Rounded with a large pad"],
            ["Buried under heavy padding", "No indentation", "Very full and distended"]
        ]
        let dogs = [
            ["Stand out from a distance", "Extremely narrow", "Very deep tuck"],
            ["Easily seen, no padding", "Very narrow", "Deep tuck"],
            ["May show, no padding", "Very distinct", "Obvious tuck"],
            ["Easy to feel, thin cover", "Clear from above", "Clear tuck"],
            ["Easy to feel under light cover", "Curves in behind ribs", "Tucked from the side"],
            ["A little extra cover", "Slight curve", "Tuck still visible"],
            ["Hard to feel", "Faint or absent", "Some tuck may remain"],
            ["Very hard to feel", "No indentation", "No tuck, may bulge"],
            ["Very heavy padding", "No indentation", "Pronounced bulge"]
        ]
        guard (1...9).contains(score) else { return [] }
        return (self == .cat ? cats : dogs)[score - 1]
    }
}

// Civil dates stay fixed when the clock or time zone changes.
struct Day: Codable, Comparable, Hashable {
    let key: Int
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? cal.timeZone
        return cal
    }
    static func local(_ date: Date = Date(), zone: TimeZone = .current) -> Day {
        var cal = calendar
        cal.timeZone = zone
        return from(date, in: cal)
    }
    static func from(_ date: Date, in cal: Calendar = calendar) -> Day {
        let parts = cal.dateComponents([.year, .month, .day], from: date)
        return Day(key: (parts.year ?? 0)*10000 + (parts.month ?? 0)*100 + (parts.day ?? 0))
    }
    static func < (a: Day,b: Day) -> Bool { a.key < b.key }
    var month: Int { key / 100 }
    var first: Day { Day(key: month*100+1) }
    var date: Date {
        calendarDate ?? Date(timeIntervalSince1970: 0)
    }
    private var calendarDate: Date? {
        guard (10000101...99991231).contains(key) else { return nil }
        return Self.calendar.date(from: DateComponents(year: key/10000, month: month%100, day: key%100))
    }
    var valid: Bool { calendarDate.map { Self.from($0) == self } ?? false }
    func adding(months: Int = 0, days: Int = 0) -> Day {
        let cal = Self.calendar
        let date1 = cal.date(byAdding: .month, value: months, to: date) ?? date
        return Self.from(cal.date(byAdding: .day, value: days, to: date1) ?? date1)
    }
    static let months = ["January","February","March","April","May","June","July","August","September","October","November","December"]
    var monthName: String { Self.months[max(0,min(11,month%100-1))] }
    var label: String { "\(monthName.prefix(3)) \(key%100), \(key/10000)" }
}

// Whole hundredths of a kilogram, including both sides of a subtraction.
enum Mass {
    static let maximum = 99999
    static func read(_ raw: String) -> Int? {
        guard raw.utf8.count <= 64 else { return nil }
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 1 || parts.count == 2,
              parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let whole = Int(parts[0].isEmpty ? "0" : String(parts[0])), whole <= maximum/100 else { return nil }
        let cents = parts.count == 2 ? String(parts[1]) : ""
        guard cents.count <= 2, parts.count == 1 || !cents.isEmpty else { return nil }
        let n = whole*100 + (Int(cents) ?? 0)*(cents.count == 1 ? 10 : 1)
        return (1...maximum).contains(n) ? n : nil
    }
    static func number(_ value: Int) -> String {
        let n = value.magnitude, fraction = n%100
        let tail = fraction == 0 ? "" : fraction%10 == 0 ? ".\(fraction/10)" : (fraction < 10 ? ".0\(fraction)" : ".\(fraction)")
        return (value < 0 ? "−" : "") + "\(n/100)" + tail
    }
    static func kg(_ n: Int, signed: Bool = false) -> String {
        (signed && n > 0 ? "+" : "") + number(n) + " kg"
    }
    static func percent(_ n: Int, from previous: Int) -> String {
        guard previous > 0, n > 0 else { return "—" }
        let p = (Double(n) - Double(previous)) * 100 / Double(previous)
        if abs(p) < 0.05 && n != previous { return (n > previous ? "+" : "−") + "<0.1%" }
        return (p > 0 ? "+" : p < 0 ? "−" : "") + String(format:"%.1f",abs(p)) + "%"
    }
}

struct Reading: Codable, Equatable, Identifiable {
    var id = UUID()
    var day: Day
    var weight: Int
    var score: Int?
    var valid: Bool { day.valid && (1...Mass.maximum).contains(weight) && (1...9).contains(score ?? 1) }
}
struct Band: Codable, Equatable {
    var low: Int
    var high: Int
    var valid: Bool { low > 0 && low < high && high <= Mass.maximum }
    var label: String { "\(Mass.number(low))–\(Mass.kg(high))" }
}

struct Note: Codable, Equatable {
    var editing: UUID?
    var day: Day
    var direct = ""
    var holding = false
    var together = ""
    var alone = ""
    var score: Int?
    init(day: Day, entry: Reading? = nil) {
        editing = entry?.id
        self.day = entry?.day ?? day
        score = entry?.score
        if let entry { direct = Mass.number(entry.weight) }
    }
    var weight: Int? {
        if !holding { return Mass.read(direct) }
        guard let a = Mass.read(together), let b = Mass.read(alone), a > b else { return nil }
        return a-b
    }
    var error: String? {
        if holding, let a = Mass.read(together), let b = Mass.read(alone), a <= b { return "Combined weight must exceed your weight." }
        if holding ? together.isEmpty && alone.isEmpty : direct.isEmpty { return nil }
        if weight == nil { return "Use 0.01–999.99 kg, up to two decimal places." }
        return nil
    }
}
struct RangeNote: Codable, Equatable {
    var low = ""
    var high = ""
    init(_ band: Band?) {
        if let band { low = Mass.number(band.low); high = Mass.number(band.high) }
    }
    var band: Band? {
        guard let a = Mass.read(low), let b = Mass.read(high), a < b else { return nil }
        return Band(low: a, high: b)
    }
}

struct Journal: Codable, Equatable {
    var entries: [Reading] = []
    var target: Band?
    var note: Note?
    var rangeNote: RangeNote?
    var latest: Reading? { entries.last }
    var valid: Bool {
        entries.allSatisfy(\.valid) && Set(entries.map(\.id)).count == entries.count &&
        (target?.valid ?? true) && (note?.day.valid ?? true) && (1...9).contains(note?.score ?? 1)
        && (note?.editing.map { id in entries.contains { $0.id == id } } ?? true)
    }
    mutating func commit(today: Day) {
        guard let note, let weight = note.weight, note.day <= today else { return }
        let entry = Reading(id: note.editing ?? UUID(),day: note.day,weight: weight,score: note.score)
        guard entry.valid else { return }
        if let id = note.editing {
            guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
            entries[index] = entry
        } else { entries.append(entry) }
        entries.sort { $0.day < $1.day }
        self.note = nil
    }
    mutating func remove(_ id: UUID) {
        entries.removeAll { $0.id == id }
        if note?.editing == id { note = nil }
    }
    func baseline(_ today: Day) -> Reading? {
        let boundary = today.adding(months: -3)
        guard let latest, latest.day > boundary else { return nil }
        return entries.last { $0.day <= boundary }
    }
    var monthEnds: [Int:Int] {
        var ends = [Int:Int]()
        for item in entries { ends[item.day.month] = item.weight }
        return ends
    }
    func change(_ entry: Reading, ends: [Int:Int]) -> String {
        guard let prev = ends[entry.day.first.adding(months: -1).month] else { return "—" }
        return Mass.percent(entry.weight, from: prev)
    }
    func report(_ pet: Pet, today: Day) -> String {
        let ends = monthEnds
        var lines = ["Vet Scale • \(pet.rawValue)", "Vet target: \(target?.label ?? "Not set")"]
        if let last = latest, let base = baseline(today) {
            lines.append("Three-month change: \(Mass.kg(last.weight-base.weight,signed:true)) since \(base.day.label)")
        }
        lines.append("Date\tWeight\tBody condition (self-scored)\tChange vs last weighing in prior month")
        for item in entries {
            lines.append([item.day.label,Mass.kg(item.weight),item.score.map { "\($0)/9" } ?? "—",change(item,ends:ends)].joined(separator:"\t"))
        }
        return lines.joined(separator:"\n")
    }
}

struct Book: Codable, Equatable {
    var version = 2
    var pet = Pet.cat
    var cat = Journal()
    var dog = Journal()
    var current: Journal {
        get { pet == .cat ? cat : dog }
        set { if pet == .cat { cat = newValue } else { dog = newValue } }
    }
    static func example(_ today: Day, dog: Bool = false) -> Book {
        var b = Book()
        if dog { b.pet = .dog }
        let values = dog ? [2010,1975,1990,1930,1860,1875,1810] : [513,501,508,485,493,468,455]
        b.current.target = dog ? Band(low:1750, high:1850) : Band(low:440, high:470)
        b.current.entries = values.enumerated().map { index, weight in
            Reading(day: today.adding(months:index-6),weight:weight,score: index < 4 ? 6 : 5)
        }
        return b
    }
}

enum ArchiveError: Error { case unreadable, locked, full }
struct Archive {
    private(set) var ready = false
    private struct Header: Decodable { var version: Int? }
    mutating func read(_ saved: String?) throws -> Book {
        ready = false
        guard let saved else { ready = true; return Book() }
        let data = Data(saved.utf8), decoder = JSONDecoder()
        var b: Book
        switch try decoder.decode(Header.self,from:data).version ?? 1 {
        case 1: // Original single cat journal
            b = Book()
            b.cat = try decoder.decode(Journal.self,from:data)
        case 2: b = try decoder.decode(Book.self,from:data)
        default: throw ArchiveError.unreadable
        }
        guard b.cat.valid && b.dog.valid else { throw ArchiveError.unreadable }
        b.cat.entries.sort { $0.day < $1.day }
        b.dog.entries.sort { $0.day < $1.day }
        ready = true
        return b
    }
    func save(_ book: Book) throws -> String {
        guard ready else { throw ArchiveError.locked }
        let data = try JSONEncoder().encode(book)
        guard data.count < 500_000 else { throw ArchiveError.full }
        return String(decoding:data,as:UTF8.self)
    }
}

@MainActor final class ScaleStore: ObservableObject {
    static let shared = ScaleStore()
    enum Status { case loading, ready, failed }
    @Published private(set) var status = Status.loading
    @Published private(set) var book = Book()
    @Published private(set) var unsaved = false
    @Published private(set) var today = Day.local()
    private var archive = Archive()
    private var writing = false
    private var revision = 0
    private var observers = Set<AnyCancellable>()
    private let key = "vet-scale.journals"
    private init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.checkDay() }.store(in:&observers)
        }
        Task { await load() }
    }
    func checkDay() {
        let day = Day.local()
        if day != today { today = day }
    }
    func load() async {
        guard !archive.ready else { return }
        status = .loading
        do {
            let saved = try await DM.storageGet(key)
            book = try archive.read(saved)
            status = .ready
        } catch { status = .failed }
    }
    func update(_ change: (inout Book) -> Void) {
        guard status == .ready && archive.ready else { return }
        var b = book
        change(&b)
        guard b != book else { return }
        book = b
        revision &+= 1
        flush()
    }
    func flush() {
        guard archive.ready && !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let current = revision
                do {
                    let encoded = try archive.save(book)
                    try await DM.storageSet(key, encoded)
                    if unsaved { unsaved = false }
                } catch { unsaved = true }
                if revision == current { break }
            }
        }
    }
}
