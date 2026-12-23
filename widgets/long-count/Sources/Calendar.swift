import Foundation
import SwiftUI
import Combine
import DockMagicKit

func cycle(_ n: Int, _ size: Int) -> Int {
    (n % size + size) % size
}

// Proleptic Gregorian, with 0 standing for 1 BCE internally.
struct CivilDay: Codable, Equatable {
    let year: Int
    let month: Int
    let day: Int
    static let months = ["January","February","March","April","May","June","July","August","September","October","November","December"]
    static let years = -9998...9999

    static func length(_ y: Int, _ m: Int) -> Int {
        guard years.contains(y), (1...12).contains(m) else { return 0 }
        switch m {
        case 2: return y % 4 == 0 && (y % 100 != 0 || y % 400 == 0) ? 29 : 28
        case 4,6,9,11: return 30
        default: return 31
        }
    }
    init?(_ y: Int, _ m: Int, _ d: Int) {
        guard d > 0, d <= Self.length(y,m) else { return nil }
        year = y
        month = m
        day = d
    }
    enum Keys: String, CodingKey { case year, month, day }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let valid = try CivilDay(c.decode(Int.self, forKey: .year), c.decode(Int.self, forKey: .month), c.decode(Int.self, forKey: .day)) else { throw DayError.invalid }
        self = valid
    }
    static func local(_ date: Date = Date(), in zone: TimeZone = .autoupdatingCurrent) -> CivilDay? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let v = cal.dateComponents([.era,.year,.month,.day], from: date)
        guard let y = v.year, let m = v.month, let d = v.day, (1...9999).contains(y) else { return nil }
        return CivilDay(v.era == 0 ? 1-y : y,m,d)
    }
    var jdn: Int {
        // Shift Jan and Feb to the end of the previous March-based year.
        let a = (14-month)/12
        let y = year + 14800 - a
        let m = month + 12*a - 3
        return day + (153*m+2)/5 + 365*y + y/4 - y/100 + y/400 - 32045 - 25*146097
    }
    var firstWeekday: Int { cycle(jdn-day+2,7) }
    var displayYear: Int { year > 0 ? year : 1-year }
    var label: String { "\(Self.months[month-1]) \(day), \(displayYear)" + (year <= 0 ? " BCE" : "") }
    func setting(year y: Int, month m: Int) -> CivilDay? {
        CivilDay(y,m,min(day,Self.length(y,m)))
    }
    func enteringYear(_ text: String) -> CivilDay? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...4).contains(trimmed.utf8.count),
              trimmed.utf8.allSatisfy({ (48...57).contains($0) }),
              let y = Int(trimmed), y > 0 else { return nil }
        return setting(year: year > 0 ? y : 1-y, month: month)
    }

    func adjacent(_ step: Int) -> CivilDay? {
        guard step == 1 || step == -1 else { return nil }
        let m = month+step
        return setting(year: year + (m == 13 ? 1 : m == 0 ? -1 : 0),month: cycle(m-1,12)+1)
    }
}

struct Maya {
    static let correlation = 584283
    static let baktun = 144_000
    static let era = 13 * baktun
    static let piktun = 20 * baktun
    var periods: [String] {
        (days >= Self.piktun ? ["Piktun"] : []) + ["Baktun","Katun","Tun","Winal","Kin"]
    }
    static let signs = ["Imix","Ik’","Ak’bal","K’an","Chikchan","Kimi","Manik’","Lamat","Muluk","Ok","Chuwen","Eb","Ben","Ix","Men","Kib","Kaban","Etz’nab","Kawak","Ajaw"]
    static let months = ["Pop","Wo","Sip","Sotz’","Sek","Xul","Yaxk’in","Mol","Ch’en","Yax","Sak’","Keh","Mak","K’ank’in","Muwan","Pax","K’ayab","Kumk’u","Wayeb’"]
    let date: CivilDay
    init(_ date: CivilDay) { self.date = date }
    var days: Int { date.jdn - Self.correlation }
    var parts: [Int] {
        // Only earlier eras wrap. Keep the GMT offset for both Calendar Round cycles.
        let n = days < 0 ? cycle(days, Self.era) : days
        let high = n >= Self.piktun ? [n / Self.piktun] : []
        let first = n == 0 ? 13 : n / Self.baktun % 20
        return high + [first,n/7200%20,n/360%20,n/20%18,n%20]
    }
    var long: String { parts.map(String.init).joined(separator: ".") }
    var sideLines: (top: String, bottom: String) {
        let values = parts.map(String.init)
        return (values.dropLast(3).joined(separator:"."),values.suffix(3).joined(separator:"."))
    }
    var sign: Int { cycle(days+19,20) }
    var tone: Int { cycle(days+3,13)+1 }
    var solar: Int { cycle(days+348,365) }
    var month: Int { solar/20 }
    var position: Int { solar%20 }
    var tzolkin: String { "\(tone) \(Self.signs[sign])" }
    var haab: String { "\(position) \(Self.months[month])" }
    var spoken: String {
        zip(periods,parts).map { "\($0) \($1)" }.joined(separator:", ")
    }
    var result: String {
        "\(date.label)\nLong Count: \(long)\(days < 0 ? " (Previous era)" : "")\nTzolk’in: \(tzolkin)\nHaab’: \(haab)\nGMT \(Self.correlation)"
    }
}

enum DayError: Error { case invalid, unread }
struct Selection: Codable, Equatable {
    let version: Int
    let date: CivilDay?
    init(_ date: CivilDay?) { version = 1; self.date = date }
    enum Keys: String, CodingKey { case version, date }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        version = try c.decode(Int.self, forKey: .version)
        guard version == 1 else { throw DayError.invalid }
        date = try c.decode(CivilDay?.self, forKey: .date)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(version, forKey: .version)
        try c.encode(date, forKey: .date)
    }
}

struct DayStore {
    private(set) var ready = false
    mutating func read(_ raw: String?) throws -> CivilDay? {
        ready = false
        guard let raw else { ready = true; return nil }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        let saved: CivilDay?
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String:Any] else { throw DayError.invalid }
        if object["version"] == nil {
            saved = try decoder.decode(CivilDay.self, from: data)
        } else {
            saved = try decoder.decode(Selection.self, from: data).date
        }
        ready = true
        return saved
    }
    func write(_ day: CivilDay?) throws -> String {
        guard ready else { throw DayError.unread }
        return String(decoding: try JSONEncoder().encode(Selection(day)), as: UTF8.self)
    }
}

@MainActor final class Almanac: ObservableObject {
    static let shared = Almanac()
    private let key = "long-count.selection"
    @Published private(set) var today = CivilDay.local()
    @Published private(set) var chosen: CivilDay?
    @Published private(set) var undo: CivilDay?
    @Published private(set) var busy = false
    @Published private(set) var failed = false
    @Published private(set) var unsaved = false
    private var store = DayStore()
    private var pending = false
    private var saving = false
    private var watches = Set<AnyCancellable>()
    private init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange, NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.publisher(for: name).sink { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }.store(in: &watches)
        }
    }
    func refresh() {
        let now = CivilDay.local()
        if now != today { today = now }
    }
    func load() {
        refresh()
        guard !busy, !store.ready else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let data = try await DM.storageGet(key)
                chosen = try store.read(data)
                failed = false
            } catch { failed = true }
        }
    }
    func select(_ day: CivilDay?) {
        guard store.ready, chosen != day else { return }
        undo = day == nil ? chosen : nil
        chosen = day
        save()
    }
    func save() {
        guard store.ready else { return }
        pending = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while pending {
                pending = false
                do {
                    let data = try store.write(chosen)
                    try await DM.storageSet(key,data)
                    unsaved = false
                } catch { unsaved = true }
            }
        }
    }
}
