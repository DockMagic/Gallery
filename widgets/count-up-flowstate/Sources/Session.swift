import Foundation
import Combine
import DockMagicKit

struct Entry: Codable {
    var end: Date
    var seconds: Double
    var label: String
}

struct Ledger: Codable {
    var label = ""
    var entries: [Entry] = []
    var progress: Double?
    var credit: Double = 0
    var rest: Date?

    static func parse(_ string: String) throws -> Self {
        let value = try JSONDecoder().decode(Self.self, from: Data(string.utf8))
        guard (value.progress ?? 0) >= 0, value.credit >= 0,
              value.entries.allSatisfy({ $0.seconds > 0 }) else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }
    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    func today(_ now: Date, calendar: Calendar = .current) -> [Entry] {
        entries.filter { calendar.isDate($0.end, inSameDayAs: now) }
    }
    mutating func finish(_ seconds: Double, at now: Date) {
        guard progress != nil, seconds > 0 else { return }
        entries = today(now)
        entries.append(Entry(end: now, seconds: seconds, label: label.trimmingCharacters(in: .whitespacesAndNewlines)))
        credit = seconds / 5
        progress = nil
        rest = nil
    }
    func resting(_ now: Date) -> Bool {
        guard let rest else { return false }
        return now.timeIntervalSince(rest) < credit
    }
    static func sample(_ example: String?, at now: Date) -> Self {
        var s = Ledger(label: "Sketching")
        for duration in [1200.0, 2540, 865, 1860] {
            s.progress = 0
            s.finish(duration, at: now)
        }
        if example == "Break" { s.rest = now.addingTimeInterval(-87) }
        else if example != "Saved" { s.credit = 0; s.progress = 1364 }
        return s
    }
}

func clockText(_ seconds: Double) -> String {
    let n = Int(min(1e12, max(0, seconds)))
    return n >= 3600 ? String(format: "%d:%02d:%02d", n/3600, n/60%60, n%60)
                     : String(format: "%02d:%02d", n/60, n%60)
}
func lap(_ seconds: Double) -> Double {
    let remainder = seconds.truncatingRemainder(dividingBy: 1800)
    return seconds > 0 && remainder == 0 ? 1 : remainder / 1800
}

@MainActor final class FlowModel: ObservableObject {
    static let shared = FlowModel()
    @Published var book = Ledger()
    @Published var ready = false
    @Published var error = false
    @Published var anchor: SuspendingClock.Instant?
    private var writing: Task<Void, Never>?
    private let key = "flow-counter-v1"
    init() { load() }
    func load() {
        error = false
        Task {
            do {
                if let stored = try await DM.storageGet(key) { book = try Ledger.parse(stored) }
                ready = true
            } catch { self.error = true }
        }
    }
    func save() {
        guard ready else { return }
        let copy = book
        writing = Task { [previous = writing] in
            await previous?.value
            do {
                try await DM.storageSet(key, copy.encode())
                error = false
            } catch { self.error = true }
        }
    }
    func elapsed() -> Double {
        let base = book.progress ?? 0
        guard let anchor else { return base }
        let parts = anchor.duration(to: .now).components
        return base + Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
    func checkpoint() {
        guard anchor != nil, elapsed() - (book.progress ?? 0) >= 15 else { return }
        book.progress = elapsed()
        anchor = .now
        save()
    }
    func toggle() {
        guard ready else { return }
        if anchor != nil {
            book.finish(elapsed(), at: Date())
            anchor = nil
        } else {
            book.rest = nil
            book.credit = 0
            book.progress = book.progress ?? 0
            anchor = .now
        }
        save()
    }
    func takeBreak() {
        guard ready, book.credit > 0, book.progress == nil else { return }
        if book.rest == nil { book.rest = Date() }
        else { book.rest = nil; book.credit = 0 }
        save()
    }
}
