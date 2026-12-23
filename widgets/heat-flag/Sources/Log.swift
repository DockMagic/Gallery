import Foundation
import Combine
import DockMagicKit

enum Scale: String, Codable, CaseIterable {
    case fahrenheit = "°F", celsius = "°C"
    func toF(_ value: Double) -> Double { self == .fahrenheit ? value : value * 9 / 5 + 32 }
    var bounds: ClosedRange<Double> { self == .fahrenheit ? -40...140 : -40...60 }
}

enum Band: String, CaseIterable {
    case below = "Below caution", caution = "Caution", watch = "Extreme caution"
    case danger = "Danger", extreme = "Extreme danger"
    init(_ degrees: Double) {
        switch degrees {
        case 125...: self = .extreme
        case 103...: self = .danger
        case 90...: self = .watch
        case 80...: self = .caution
        default: self = .below
        }
    }
    var urgent: Bool { self == .danger || self == .extreme }
}

enum Heat {
    // NWS WPC Heat Index Equation, T in Fahrenheit, RH in percent.
    static func index(_ t: Double, _ r: Double) -> Double {
        let simple = 0.5 * (t + 61 + 1.2 * (t - 68) + 0.094 * r)
        let mean = (t + simple) / 2
        guard mean >= 80 else { return mean }
        let tt = t * t, rr = r * r
        var value = -42.379 + 2.04901523*t + 10.14333127*r - 0.22475541*t*r
        value += -0.00683783*tt - 0.05481717*rr + 0.00122874*tt*r
        value += 0.00085282*t*rr - 0.00000199*tt*rr
        if r < 13 && (80...112).contains(t) {
            value -= (13-r)/4 * sqrt((17-abs(t-95))/17)
        } else if r > 85 && (80...87).contains(t) {
            value += (r-85)/10 * (87-t)/5
        }
        return value
    }
    static func parse(_ raw: String, suffix: String) -> Double? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard s.count <= 64 else { return nil }
        let labels = suffix == "%" ? [suffix] : [suffix, String(suffix.suffix(1)), "°"]
        if let label = labels.first(where: { s.hasSuffix($0) }) {
            s.removeLast(label.count)
            s = s.trimmingCharacters(in: .whitespaces)
        }
        s = s.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "−", with: "-")
        guard let end = s.last, end.isNumber, s.allSatisfy({ "0123456789+.-".contains($0) }),
              let number = Double(s), number.isFinite else { return nil }
        return number
    }
    static func number(_ n: Double) -> String {
        n.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(0...2)))
    }
}

struct Reading: Identifiable, Equatable, Codable {
    var id = UUID()
    var date: Date
    var air: Double
    var unit: Scale
    var humidity: Double
    var valid: Bool {
        unit.bounds.contains(air) && (0...100).contains(humidity) && Days.valid(date)
    }
    var index: Double { Heat.index(unit.toF(air), humidity).rounded() }
    var band: Band { Band(index) }
    var display: String { Heat.number(index == 0 ? 0 : index) + "°F" }
    var airLabel: String { Heat.number(air) + unit.rawValue }
    var rhLabel: String { Heat.number(humidity) + "%" }
}

struct Draft: Codable, Equatable {
    var edit: UUID?
    var air = ""
    var unit = Scale.fahrenheit
    var humidity = ""
    var date: Date?
    var started: Bool { edit != nil || !air.isEmpty || !humidity.isEmpty || date != nil }
    init(unit: Scale = .fahrenheit) { self.unit = unit }
    init(_ reading: Reading) {
        edit = reading.id
        air = Heat.number(reading.air)
        unit = reading.unit
        humidity = Heat.number(reading.humidity)
        date = reading.date
    }
    func problem(at now: Date) -> String? {
        guard let t = Heat.parse(air, suffix: unit.rawValue) else { return "Enter the air temperature in " + unit.rawValue + "." }
        guard unit.bounds.contains(t) else { return "Use −40 to " + Heat.number(unit.bounds.upperBound) + unit.rawValue + "." }
        guard let rh = Heat.parse(humidity, suffix: "%"), (0...100).contains(rh) else { return "Enter humidity from 0 to 100%." }
        // Meter-entry sanity check only. This is not a new heat category.
        guard Heat.index(unit.toF(t), rh) <= 200 else {
            return "Outside the estimate range. Check both readings and units."
        }
        guard Days.valid(date ?? now), (date ?? now) <= now else { return "Choose a time that has already passed." }
        return nil
    }
    func reading(at now: Date) -> Reading? {
        guard problem(at: now) == nil, let t = Heat.parse(air, suffix: unit.rawValue),
              let rh = Heat.parse(humidity, suffix: "%") else { return nil }
        return Reading(id: edit ?? UUID(), date: date ?? now, air: t, unit: unit, humidity: rh)
    }
}

enum Days {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }
    static func valid(_ date: Date) -> Bool {
        (-2208988800.0...253402214399.0).contains(date.timeIntervalSince1970)
    }
    static func oldStamp(_ date: Date, now: Date, calendar c: Calendar = calendar) -> String? {
        guard !c.isDate(date, inSameDayAs: now) else { return nil }
        let sameAnniversary = c.component(.month, from: date) == c.component(.month, from: now)
            && c.component(.day, from: date) == c.component(.day, from: now)
        return format(date, sameAnniversary ? "MMM ’yy" : "MMM d", c)
    }
    static func label(_ date: Date, now: Date = Date(), calendar c: Calendar = calendar) -> String {
        let offset = c.dateComponents([.day], from: c.startOfDay(for: date), to: c.startOfDay(for: now)).day
        switch offset {
        case 0: return "Today"
        case 1: return "Yesterday"
        case -1: return "Tomorrow"
        default: return format(date, "MMM d, yyyy", c)
        }
    }
    static func format(_ date: Date, _ pattern: String, _ c: Calendar = calendar) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = c
        f.timeZone = c.timeZone
        f.dateFormat = pattern
        return f.string(from: date)
    }
    static func count(_ n: Int) -> String { "\(n) reading" + (n == 1 ? "" : "s") }
    static func csv(_ rows: [Reading], calendar: Calendar = calendar) -> Data {
        var text = "Local timestamp,Air temperature,Unit,Relative humidity (%),Heat index (F),Category\r\n"
        let clock = ISO8601DateFormatter()
        clock.timeZone = calendar.timeZone
        for row in rows {
            let values = [clock.string(from: row.date), String(row.air), row.unit == .fahrenheit ? "F" : "C",
                          String(row.humidity), Heat.number(row.index), row.band.rawValue]
            text += values.joined(separator: ",") + "\r\n"
        }
        return Data(text.utf8)
    }
}

struct Archive: Codable, Equatable {
    var version = 1
    var rows: [Reading] = []
    var draft = Draft()
    enum Failure: Error { case unreadable, full }
    static func load(_ data: Data?) throws -> Archive {
        guard let data else { return Archive() }
        let decoder = JSONDecoder()
        var book: Archive
        if let old = try? decoder.decode([Reading].self, from: data) {
            book = Archive(rows: old)
        } else {
            book = try decoder.decode(Archive.self, from: data)
        }
        let ids = Set(book.rows.map(\.id))
        guard book.version == 1, book.rows.allSatisfy(\.valid), ids.count == book.rows.count,
              book.draft.date.map(Days.valid) ?? true, book.draft.edit.map(ids.contains) ?? true else { throw Failure.unreadable }
        book.rows.sort { $0.date > $1.date }
        return book
    }
    func save() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 5_000_000 else { throw Failure.full }
        return data
    }
    mutating func record(_ item: Reading) {
        guard item.valid else { return }
        rows.removeAll { $0.id == item.id }
        let i = rows.firstIndex { $0.date <= item.date } ?? rows.endIndex
        rows.insert(item, at: i)
        draft = Draft(unit: item.unit)
    }
    mutating func delete(_ id: UUID) {
        rows.removeAll { $0.id == id }
        if draft.edit == id { draft = Draft(unit: draft.unit) }
    }
    func day(_ date: Date, calendar: Calendar = Days.calendar) -> [Reading] {
        guard let interval = calendar.dateInterval(of: .day, for: date) else { return [] }
        return rows.filter { $0.date >= interval.start && $0.date < interval.end }
    }
}

enum Phase { case loading, ready, failed }

@MainActor
final class HeatLog: ObservableObject {
    static let shared = HeatLog()
    @Published private(set) var book = Archive()
    @Published private(set) var phase = Phase.loading
    @Published private(set) var writeIssue: String?
    @Published var focusDay: Date?
    @Published var notice: String?
    @Published var exporting = false
    private let file = "heat-flag.json"
    private var writing = false
    private var pending = false
    private var reading = false
    private init() { Task { await load() } }

    func load() async {
        guard phase != .ready, !reading else { return }
        phase = .loading
        reading = true
        defer { reading = false }
        do {
            book = try Archive.load(try await DM.dataGet(file))
            phase = .ready
        } catch { phase = .failed }
    }
    func update(_ draft: Draft) {
        guard phase == .ready else { return }
        notice = nil
        book.draft = draft
        queueSave()
    }
    func record(_ item: Reading) {
        guard phase == .ready, item.valid, item.date <= Date() else { return }
        // Keep space for an unfinished draft even when the archive is nearly full.
        if book.rows.count > 20_000 {
            var proposed = book
            proposed.record(item)
            guard let data = try? proposed.save(), data.count <= 4_995_000 else {
                notice = "Log full. Export CSV and remove old readings first."
                return
            }
        }
        book.record(item)
        notice = nil
        focusDay = Days.calendar.isDateInToday(item.date) ? nil : item.date
        queueSave()
    }
    func delete(_ id: UUID) {
        guard phase == .ready else { return }
        book.delete(id)
        notice = nil
        queueSave()
    }
    // Serialize writes. A change during an await is saved next, never overtaken.
    func queueSave() {
        guard phase == .ready else { return }
        pending = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while pending {
                pending = false
                do {
                    let snapshot = book
                    let data = try await Task.detached { try snapshot.save() }.value
                    try await DM.dataSet(file, data)
                    writeIssue = nil
                } catch Archive.Failure.full {
                    writeIssue = "Log full. Export CSV, then remove old rows."
                } catch { writeIssue = "Changes unsaved. Keep the app open." }
            }
        }
    }
    func export(_ rows: [Reading], date: Date?) {
        guard !rows.isEmpty, !exporting else { return }
        notice = nil
        exporting = true
        let name = "Heat Flag " + (date.map { Days.format($0, "yyyy-MM-dd") } ?? "all days") + ".csv"
        Task {
            defer { exporting = false }
            do {
                try await DM.saveFile(name: name, data: Days.csv(rows))
                notice = "CSV saved."
            } catch DMError.cancelled { notice = nil }
            catch DMError.permissionDenied { notice = "Allow file saving to export CSV." }
            catch { notice = "Couldn’t save CSV. Try again." }
        }
    }
}
