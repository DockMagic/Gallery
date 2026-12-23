import Foundation
import Combine
import DockMagicKit

// Civil days are stored independently of the local UTC offset.
enum Days {
    static var utc: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return cal
    }
    static func number(_ date: Date, in cal: Calendar = Calendar(identifier: .gregorian)) -> Int {
        let parts = cal.dateComponents([.year,.month,.day], from: date)
        let seconds = (utc.date(from: parts) ?? date).timeIntervalSince1970
        return Int(min(1000000,max(-1000000,floor(seconds / 86400))))
    }
    static var today: Int { number(Date()) }
    static let range = -25567...1000000
    static func date(_ n: Int) -> Date {
        let d = Date(timeIntervalSince1970: Double(n)*86400)
        var parts = utc.dateComponents([.year,.month,.day], from: d)
        parts.hour = 12
        return Calendar(identifier: .gregorian).date(from: parts) ?? d
    }
    static func label(_ n: Int, year: Bool = false) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = year ? "MMM d, yyyy" : "MMM d"
        return f.string(from: date(n))
    }
    static func remaining(_ n: Int) -> String {
        n < 0 ? "Due" : n == 0 ? "Today" : n == 1 ? "1 day" : "\(n) days"
    }
}
enum Stage: Int, Codable, CaseIterable {
    case egg = 0, capped = 8, emerged = 16
    var name: String {
        switch self {
        case .egg: return "Egg laid"
        case .capped: return "Cell capped"
        case .emerged: return "Queen emerged"
        }
    }
}
struct Hive: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var stage = Stage.egg
    var day = Days.today
    var notes: String?
    var done: [Int]?
    var start: Int { day - stage.rawValue }
    static let checks = [8,16,21,23,28]
    static func title(_ n: Int) -> String {
        switch n {
        case 8: return "Cell capped"
        case 16: return "Queen emerges"
        case 21: return "Mating window opens"
        case 23: return "Laying window opens"
        default: return "Check for eggs"
        }
    }
    var next: Int? { Self.checks.first { $0 > stage.rawValue && !(done ?? []).contains($0) } }
    var due: Int? { next.map { start + $0 } }
    var clean: String { name.trimmingCharacters(in:.whitespacesAndNewlines) }
    func valid(_ today: Int) -> Bool {
        !clean.isEmpty && name.count <= 24 && name.utf8.count <= 128 && Days.range.contains(day) && day <= today
    }
    mutating func toggle(_ n: Int) {
        guard Self.checks.contains(n), n > stage.rawValue else { return }
        var values = done ?? []
        if values.contains(n) { values.removeAll { $0 == n } } else { values.append(n) }
        done = values
    }
}
struct Book: Codable {
    var version: Int? = 1
    var hives = [Hive]()
    var draft: Hive?
    var upcoming: Hive? { hives.filter { $0.due != nil }.min { ($0.due ?? .max) < ($1.due ?? .max) } }
    func problem(_ h: Hive, today: Int) -> String? {
        if !h.valid(today) { return "Enter a hive name and a date through today." }
        if hives.contains(where: { $0.id != h.id && $0.clean.lowercased() == h.clean.lowercased() }) { return "Choose a different hive name." }
        if hives.count >= 32 && !hives.contains(where: {$0.id == h.id}) { return "The calendar holds 32 hives." }
        return nil
    }
    mutating func commit(today: Int) {
        guard var h = draft, problem(h,today:today) == nil else { return }
        h.name = h.clean
        if let i = hives.firstIndex(where: {$0.id == h.id}) {
            let old = hives[i]
            h.notes = old.notes
            h.done = old.stage == h.stage && old.day == h.day ? old.done : nil
            hives[i] = h
        } else { hives.append(h) }
        draft = nil
    }
    enum Failure: Error { case invalid }
    func encode() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 480000 else { throw Failure.invalid }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ s: String) throws -> Book {
        let data = Data(s.utf8)
        let decoder = JSONDecoder()
        let b: Book
        if let old = try? decoder.decode([Hive].self,from:data) { b = Book(hives:old) }
        else { b = try decoder.decode(Book.self,from:data) }
        guard (b.version ?? 1) == 1, Set(b.hives.map(\.id)).count == b.hives.count,
              b.hives.allSatisfy({ Days.range.contains($0.day) && !$0.clean.isEmpty }),
              Days.range.contains(b.draft?.day ?? 0) else { throw Failure.invalid }
        return b
    }
}
final class Apiary: ObservableObject {
    static let shared = Apiary()
    @Published var book = Book()
    @Published var today = Days.today
    @Published var ready = false
    @Published var error = false
    private var writing = false
    private var dirty = false
    private var events = Set<AnyCancellable>()
    init(preview: PreviewState? = nil, demo: Bool = false, editing: Bool = false) {
        if demo {
            ready = preview != .loading && preview != .failed
            error = preview == .failed
            if ready && preview != .empty {
                if editing { book.draft = Hive(name:"Linden") }
                book.hives = [Hive(name:"Willow",stage:.capped,day:today-5,notes:"One sealed cell on the middle frame."),
                              Hive(name:"Clover",day:today-2)]
            }
            return
        }
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink { [weak self] _ in
                self?.today = Days.today
            }.store(in:&events)
        }
        Task { await load() }
    }
    @MainActor func load() async {
        error = false
        do {
            if let value = try await DM.storageGet("queen-book") { book = try Book.read(value) }
            ready = true
        } catch { self.error = true }
    }
    func change(_ edit: (inout Book)->Void) {
        guard ready else { return }
        edit(&book)
        save()
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while dirty {
                dirty = false
                do { try await DM.storageSet("queen-book",book.encode()); error = false }
                catch { self.error = true; if !dirty { break } }
            }
        }
    }
}
