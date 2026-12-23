import SwiftUI
import Combine
import DockMagicKit

struct Entry: Codable, Identifiable {
    var id = UUID()
    var start: Date
    var duration: Double
    var notes = ""
    var place = ""
    var trigger = ""
    enum CodingKeys: String, CodingKey { case id,start,duration,notes,place,trigger }
    init(_ date: Date, _ seconds: Double) { start = date; duration = seconds }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        start = try c.decode(Date.self, forKey: .start)
        duration = try c.decode(Double.self, forKey: .duration)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        place = try c.decodeIfPresent(String.self, forKey: .place) ?? ""
        trigger = try c.decodeIfPresent(String.self, forKey: .trigger) ?? ""
    }
    var detail: String {
        [notes, place.isEmpty ? "" : "Location: " + place, trigger.isEmpty ? "" : "Possible trigger: " + trigger].filter { !$0.isEmpty }.joined(separator:"\n")
    }
}

func elapsedText(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "Unknown" }
    if seconds >= 864000000 { return "10,000+ days" }
    let s = Int(seconds)
    if s >= 86400 { return "\(s/86400)d " + String(format:"%02d:%02d:%02d",s/3600%24,s/60%60,s%60) }
    return (s >= 3600 ? "\(s/3600):" : "") + String(format:"%02d:%02d",s/60%60,s%60)
}

struct MonthLog: Identifiable {
    let id: Date
    let entries: [Entry]
    var longest: Double { entries.map(\.duration).max() ?? 0 }
    var summary: String { "\(entries.count) \(entries.count == 1 ? "episode" : "episodes")  ·  Longest \(elapsedText(longest))" }
}

func stamp(_ date: Date, month: Bool = false) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = month ? "MMMM yyyy" : "MMM d, yyyy  ·  HH:mm:ss"
    return f.string(from:date)
}

struct Journal: Codable {
    var version: Int? = 1
    var entries = [Entry]()
    var active: Date?
    var editing: UUID?
    mutating func begin(_ date: Date) {
        guard active == nil else { return }
        active = date
    }
    mutating func end(_ date: Date, measured: Double? = nil) {
        guard let start = active else { return }
        let seconds = measured ?? date.timeIntervalSince(start)
        guard seconds.isFinite, seconds >= 0 else { return }
        let entry = Entry(start, seconds)
        entries.insert(entry, at:0)
        editing = entry.id
        active = nil
    }
    mutating func deleteEditing(_ id: UUID) -> Bool {
        guard editing == id, let index = entries.firstIndex(where: { $0.id == id }) else { return false }
        entries.remove(at:index)
        editing = nil
        return true
    }
    func days(_ now: Date, _ cal: Calendar = .current) -> Int? {
        guard let date = entries.first?.start else { return nil }
        return max(0,cal.dateComponents([.day],from:cal.startOfDay(for:date),to:cal.startOfDay(for:now)).day ?? 0)
    }
    func months(_ cal: Calendar = .current) -> [MonthLog] {
        Dictionary(grouping:entries) { cal.dateInterval(of:.month,for:$0.start)?.start ?? $0.start }
            .map { MonthLog(id:$0.key, entries:$0.value.sorted { $0.start > $1.start }) }.sorted { $0.id > $1.id }
    }
    var report: String {
        months().map { m in
            ([stamp(m.id,month:true) + " — " + m.summary] + m.entries.map {
                stamp($0.start) + " — " + elapsedText($0.duration) + "\n" + $0.detail
            }).joined(separator:"\n")
        }.joined(separator:"\n\n")
    }
    enum Problem: Error { case invalid }
    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 4_900_000 else { throw Problem.invalid }
        return data
    }
    static func read(_ data: Data) throws -> Journal {
        let decoder = JSONDecoder()
        var j: Journal
        if let old = try? decoder.decode([Entry].self, from:data) { j = Journal(entries:old) }
        else { j = try decoder.decode(Self.self, from:data) }
        func valid(_ d: Date) -> Bool { (-62135596800..<253402300800).contains(d.timeIntervalSince1970) }
        guard (j.version ?? 0) <= 1, j.active.map(valid) ?? true,
              Set(j.entries.map(\.id)).count == j.entries.count,
              j.entries.allSatisfy({ valid($0.start) && $0.duration.isFinite && $0.duration >= 0 }) else { throw Problem.invalid }
        j.version = 1
        return j
    }
}

struct HandReturn {
    let elapsed: Double
    let started = ContinuousClock.now
    func position(after interval: Double) -> Double {
        let phase = elapsed.truncatingRemainder(dividingBy:60)
        let distance = phase > 30 ? phase - 60 : phase
        return distance * pow(1 - min(1,max(0,interval / 0.6)),3)
    }
    var position: Double {
        let delta = started.duration(to:.now).components
        return position(after:Double(delta.seconds) + Double(delta.attoseconds)/1e18)
    }
}

func minuteReading(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "—" }
    return String(format:"%02d", Int((seconds / 60).truncatingRemainder(dividingBy:60)))
}

@MainActor final class Recorder: ObservableObject {
    static let shared = Recorder()
    @Published var book = Journal()
    @Published var loading = true
    @Published var failed = false
    @Published var unsaved = false
    @Published var saving = false
    @Published var clockError = false
    @Published private(set) var parking: HandReturn?
    private var anchor: ContinuousClock.Instant?
    private var offset = 0.0
    private var dirty = false
    private var events = Set<AnyCancellable>()
    private let file = "episodes.json"
    init(preview: Bool = false) {
        if preview { loading = false; return }
        DM.tileActions.filter { $0.widget == "episode-clock" }.sink { [weak self] event in
            Task { @MainActor in self?.act(event.action, tile:true) }
        }.store(in:&events)
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).sink { [weak self] _ in
            Task { @MainActor in self?.objectWillChange.send() }
        }.store(in:&events)
        Task { await load() }
    }
    func load() async {
        loading = true
        failed = false
        do {
            if let data = try await DM.dataGet(file) { book = try Journal.read(data) }
            if let start = book.active {
                offset = Date().timeIntervalSince(start)
                if offset >= 0 { anchor = .now }
                else { clockError = true }
            }
        } catch { failed = true }
        loading = false
    }
    var elapsed: Double {
        guard let anchor else { return 0 }
        let parts = anchor.duration(to:.now).components
        return offset + Double(parts.seconds) + Double(parts.attoseconds)/1e18
    }
    func act(_ action:String, tile:Bool = false) {
        guard !loading, !failed else { return }
        if action == "start", book.active == nil {
            parking = nil
            offset = 0
            anchor = .now
            book.begin(Date())
        } else if (action == "stop" || action == "cancel"), book.active != nil, !clockError {
            let glide = HandReturn(elapsed:elapsed)
            if action == "stop" { book.end(Date(),measured:glide.elapsed) }
            else { book.active = nil }
            anchor = nil
            parking = glide
            Task {
                try? await Task.sleep(for:.milliseconds(620))
                if parking?.started == glide.started { parking = nil }
            }
            if tile && action == "stop" { DM.openPopup("episode-clock") }
        } else { return }
        save()
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(file, book.encoded())
                    unsaved = false
                } catch { unsaved = true }
            }
            saving = false
        }
    }
}
