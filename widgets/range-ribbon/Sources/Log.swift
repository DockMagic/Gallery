import Foundation
import DockMagicKit
import Combine

enum UnitChoice: String, Codable, CaseIterable {
    case mg = "mg/dL", mmol = "mmol/L"

    // Values are stored in tenths of a mg/dL. A tenth of a mmol/L is exactly 18 ticks.
    func parse(_ raw: String) -> Int? {
        guard raw.utf8.count <= 48 else { return nil }
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              parts.count == 1 || parts.last?.count == 1,
              let n = Int(s.replacingOccurrences(of: ".", with: "")), n <= 99990 else { return nil }
        let value = n * (parts.count == 1 ? 10 : 1) * (self == .mg ? 1 : 18)
        return Self.valid(value) ? value : nil
    }
    static func valid(_ ticks: Int) -> Bool { (10...99990).contains(ticks) }
    func show(_ ticks: Int) -> String { average(Double(ticks)) }
    func average(_ ticks: Double) -> String {
        guard ticks.isFinite, (10...99990).contains(ticks) else { return "—" }
        let value = Int((ticks / (self == .mg ? 1 : 18)).rounded())
        return self == .mg && value % 10 == 0 ? String(value / 10) : "\(value / 10).\(value % 10)"
    }
    var hint: String { self == .mg ? "1–9999 mg/dL" : "0.1–555.5 mmol/L" }
}
enum Meal: String, Codable, CaseIterable {
    case before = "Before meal", after = "After meal", bed = "Bedtime", other = "Other"
}
enum Band: String, CaseIterable {
    case below = "Below", inside = "In range", above = "Above"
}
struct Target: Codable, Equatable {
    var low = 700
    var high = 1800
    var valid: Bool { UnitChoice.valid(low) && UnitChoice.valid(high) && low < high }
    func band(_ n: Int) -> Band { n < low ? .below : n > high ? .above : .inside }
}
struct Reading: Codable, Identifiable, Equatable {
    var id = UUID()
    var ticks: Int
    var time: Date
    var meal: Meal
    func hour(_ calendar: Calendar = .current) -> Double {
        Double(calendar.component(.hour, from: time)) + Double(calendar.component(.minute, from: time)) / 60
    }
}
struct EntryField: Codable, Equatable {
    var text = ""
    var exact: Int?
    func value(_ unit: UnitChoice) -> Int? { exact ?? unit.parse(text) }
    mutating func display(_ ticks: Int, _ unit: UnitChoice) {
        text = unit.show(ticks)
        exact = ticks
    }
}
struct Draft: Codable, Equatable {
    var field = EntryField()
    var time: Date?
    var meal = Meal.other
    var editing: UUID?
    var lower = EntryField()
    var upper = EntryField()
}
struct Book: Codable, Equatable {
    var version = 2
    var readings = [Reading]()
    var target = Target()
    var unit = UnitChoice.mg
    var draft = Draft()
    enum Fault: Error { case invalid, locked, full }
    init() {}
    enum CodingKeys: String, CodingKey { case version, readings, target, unit, draft }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        guard (1...2).contains(version) else { throw Fault.invalid }
        readings = try c.decode([Reading].self, forKey: .readings)
        target = try c.decodeIfPresent(Target.self, forKey: .target) ?? Target()
        unit = try c.decodeIfPresent(UnitChoice.self, forKey: .unit) ?? .mg
        draft = try c.decodeIfPresent(Draft.self, forKey: .draft) ?? Draft()
        version = 2
        guard valid else { throw Fault.invalid }
    }
    var valid: Bool {
        let dates = readings.map(\.time) + [draft.time].compactMap { $0 }
        return target.valid && Set(readings.map(\.id)).count == readings.count &&
            readings.allSatisfy { UnitChoice.valid($0.ticks) } &&
            dates.allSatisfy { (-2208988800...253402300799).contains($0.timeIntervalSince1970) } &&
            [draft.field,draft.lower,draft.upper].allSatisfy { $0.text.utf8.count <= 192 && ($0.exact.map(UnitChoice.valid) ?? true) } &&
            (draft.editing == nil || readings.contains { $0.id == draft.editing })
    }
    mutating func changeUnit(_ next: UnitChoice) -> Bool {
        var changed = draft
        for key in [\Draft.field, \.lower, \.upper] where !draft[keyPath:key].text.isEmpty {
            guard let ticks = draft[keyPath:key].value(unit) else { return false }
            changed[keyPath:key].display(ticks, next)
        }
        unit = next
        draft = changed
        return true
    }
    mutating func cancelEntry() {
        draft.field = EntryField()
        draft.meal = .other
        draft.editing = nil
        draft.time = nil
    }
    mutating func remove(_ id: UUID) {
        readings.removeAll { $0.id == id }
        if draft.editing == id { cancelEntry() }
    }
    mutating func record(now: Date) -> UUID? {
        guard let ticks = draft.field.value(unit), UnitChoice.valid(ticks), (draft.time ?? now) <= now else { return nil }
        let item = Reading(id: draft.editing ?? UUID(), ticks: ticks, time: draft.time ?? now, meal: draft.meal)
        if let edit = draft.editing {
            guard let i = readings.firstIndex(where: { $0.id == edit }) else { return nil }
            readings[i] = item
        } else { readings.append(item) }
        cancelEntry()
        return item.id
    }
}
struct Summary {
    let items: [Reading]
    let target: Target
    let unit: UnitChoice
    init(_ book: Book, now: Date, calendar: Calendar = .current) {
        let start = calendar.date(byAdding: .day, value: -13, to: calendar.startOfDay(for: now)) ?? now
        items = book.readings.filter { $0.time >= start && $0.time <= now }.reversed().sorted { $0.time > $1.time }
        target = book.target
        unit = book.unit
    }
    func percent(_ band: Band) -> String {
        guard !items.isEmpty else { return "—" }
        let n = items.filter { target.band($0.ticks) == band }.count
        return "\(Int((100 * Double(n) / Double(items.count)).rounded()))%"
    }
    func mean(_ meal: Meal) -> String {
        let group = items.filter { $0.meal == meal }
        guard !group.isEmpty else { return "—" }
        return unit.average(group.reduce(0.0) { $0 + Double($1.ticks) } / Double(group.count))
    }
    var latest: String { items.first.map { unit.show($0.ticks) + " " + unit.rawValue } ?? "—" }
}
struct Archive {
    var read: () async throws -> Data?
    var write: (Data) async throws -> Void
    private(set) var ready = false
    mutating func load() async throws -> Book {
        ready = false
        let saved = try await read()
        let book = try saved.map { try JSONDecoder().decode(Book.self, from: $0) } ?? Book()
        ready = true
        return book
    }
    func save(_ book: Book) async throws {
        guard ready, book.valid, book.version == 2 else { throw Book.Fault.locked }
        let data = try JSONEncoder().encode(book)
        guard data.count < 5_000_000 else { throw Book.Fault.full }
        try await write(data)
    }
}

struct Pull: Equatable {
    let began = Date()
    let id: UUID
    let revision: Int
}
enum Phase { case ready, loading, failed, unsaved }
final class LoomModel: ObservableObject {
    static let shared = LoomModel()
    @Published private(set) var book = Book()
    @Published private(set) var phase = Phase.loading
    @Published private(set) var summary = Summary(Book(), now: Date())
    @Published private(set) var pull: Pull?
    private var archive = Archive(read: { try await DM.dataGet("ribbon.json") }, write: { try await DM.dataSet("ribbon.json", $0) })
    private var saving = false
    private var revision = 0
    private var listeners = Set<AnyCancellable>()
    init(preview: Book? = nil, state: Phase = .ready) {
        if let preview {
            book = preview
            phase = state
            summary = Summary(book, now: Date())
            return
        }
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: event).receive(on: RunLoop.main).sink { [weak self] _ in
                self?.refresh()
            }.store(in: &listeners)
        }
        load()
    }
    func refresh() { summary = Summary(book, now: Date()) }
    func load() {
        phase = .loading
        Task { @MainActor in
            var disk = archive
            do {
                book = try await disk.load()
                archive = disk
                refresh()
                phase = .ready
            } catch { phase = .failed }
        }
    }
    func update(_ next: Book, stitch: UUID? = nil) {
        guard archive.ready, phase == .ready || phase == .unsaved else { return }
        let recalc = book.readings != next.readings || book.target != next.target || book.unit != next.unit
        book = next
        if recalc { refresh() }
        if let stitch, summary.items.contains(where: { $0.id == stitch }) { pull = Pull(id: stitch, revision: revision) }
        revision += 1
        flush()
    }
    func flush() {
        guard !saving, archive.ready else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while true {
                let current = revision
                do {
                    try await archive.save(book)
                    if current == revision { phase = .ready; return }
                } catch {
                    if current == revision { phase = .unsaved; return }
                }
            }
        }
    }
}
