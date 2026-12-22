import Foundation
import Combine
import DockMagicKit

enum Reason: String, CaseIterable {
    case phone = "Phone", chat = "Chat", snack = "Snack", mind = "Wandering mind"
    var icon: String {
        switch self {
        case .phone: return "iphone"
        case .chat: return "bubble.left.fill"
        case .snack: return "carrot.fill"
        case .mind: return "cloud.fill"
        }
    }
    var code: Character { rawValue.first! }
}

struct Ledger {
    var days: [String] = []
    var records: [String:String] = [:]
    var today: String { days.last! }
    var entries: String { records[today] ?? "" }
    var counts: [Int] { days.map { records[$0]?.count ?? 0 } }
    var latest: Reason? { Reason.allCases.first { $0.code == entries.last } }
    var leaders: [Reason] {
        let totals = records.values.joined().reduce(into: [Character:Int]()) { $0[$1, default: 0] += 1 }
        let best = Reason.allCases.map { totals[$0.code] ?? 0 }.max() ?? 0
        return Reason.allCases.filter { best > 0 && totals[$0.code] == best }
    }
    mutating func roll(_ now: Date, zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let noon = cal.date(bySettingHour: 12, minute: 0, second: 0, of: now) ?? now
        days = (-6...0).map {
            let date = cal.date(byAdding: .day, value: $0, to: noon)!
            let d = cal.dateComponents([.year,.month,.day], from: date)
            return String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!)
        }
        records = records.filter { days.contains($0.key) }
    }
    enum Edit { case add, undo, tag(Reason) }
    mutating func edit(_ action: Edit) {
        var line = entries
        switch action {
        case .add: line.append("-")
        case .undo: _ = line.popLast()
        case .tag(let reason):
            guard let last = line.popLast() else { return }
            line.append(last == reason.code ? "-" : reason.code)
        }
        records[today] = line.isEmpty ? nil : line
    }
    func save() throws -> String { String(decoding: try JSONEncoder().encode(records), as: UTF8.self) }
    static func read(_ value: String, now: Date, zone: TimeZone = .current) throws -> Ledger {
        var book = Ledger(records: try JSONDecoder().decode([String:String].self, from: Data(value.utf8)))
        let allowed = Set(Reason.allCases.map(\.code) + ["-"])
        let parser = DateFormatter()
        parser.locale = Locale(identifier:"en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        for (key,line) in book.records {
            guard let date = parser.date(from:key), parser.string(from:date) == key,
                  line.allSatisfy(allowed.contains) else { throw CocoaError(.fileReadCorruptFile) }
        }
        book.roll(now, zone:zone)
        return book
    }
    static func sample(empty: Bool) -> Ledger {
        var book = Ledger()
        book.roll(Date(timeIntervalSince1970: 1735732800), zone:TimeZone(secondsFromGMT:0)!)
        if !empty {
            book.records = Dictionary(uniqueKeysWithValues: zip(book.days, ["PCP","PPPWWCP","P","SSCPW","PC","PPPCWSPP","PCPW"]))
        }
        return book
    }
}

final class Meter: ObservableObject {
    static let shared = Meter()
    @Published var book: Ledger?
    @Published var error: String?
    private var bag = Set<AnyCancellable>()
    private var writing = false
    private var pending: Ledger?
    private let key = "urge-counter-v1"
    private init() {
        DM.tileActions.filter { $0.widget == "urge-counter" && $0.action == "add" }
            .receive(on:RunLoop.main).sink { [weak self] _ in self?.change(.add) }.store(in:&bag)
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.change(nil) }.store(in:&bag)
        }
        retry()
    }
    func retry() {
        error = nil
        if book != nil { change(nil); return }
        Task { @MainActor in
            do { book = try Ledger.read(try await DM.storageGet(key) ?? "{}", now:Date()) }
            catch { self.error = "Couldn’t load tallies" }
        }
    }
    func change(_ action: Ledger.Edit?) {
        guard var next = book else { return }
        next.roll(Date())
        if let action { next.edit(action) }
        book = next
        pending = next
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while let value = pending {
                pending = nil
                do { try await DM.storageSet(key, value.save()); self.error = nil }
                catch { self.error = "Changes unsaved" }
            }
        }
    }
}
