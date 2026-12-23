import Foundation
import Combine
import DockMagicKit

struct Days {
    var cal = Calendar(identifier: .gregorian)
    func shift(_ date: Date, _ n: Int) -> Date {
        guard (-100000...100000).contains(n) else { return date }
        return cal.date(byAdding: .day, value: n, to: date) ?? date
    }
    func key(_ d: Date) -> Int {
        cal.component(.year, from:d)*10000 + cal.component(.month, from:d)*100 + cal.component(.day, from:d)
    }
    func valid(_ k: Int) -> Bool {
        guard (10000101...99991231).contains(k),
              let d = cal.date(from:DateComponents(year:k/10000, month:k/100%100, day:k%100)) else { return false }
        return key(d) == k
    }
    func first(_ d: Date) -> Date { shift(d, 1-cal.component(.day, from:d)) }
    func month(_ d: Date, _ delta: Int) -> Date {
        cal.date(byAdding:.month,value:delta,to:first(d)) ?? d
    }
    func grid(_ d: Date) -> [Date?] {
        let start = first(d)
        let skip = cal.component(.weekday, from:start)-1
        return (0..<42).map { i in
            let day = shift(start,i-skip)
            return key(day)/100 == key(start)/100 ? day : nil
        }
    }
    func label(_ d: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.dateFormat = format
        return f.string(from:d)
    }
}

// Low two bits are strength, then painkiller and four independent cause flags.
struct Journal: Equatable {
    static let causes = ["Poor sleep","Skipped meals","Stress","Weather"]
    private(set) var entries: [String:Int] = [:]
    subscript(_ date: Date) -> Int { entries[String(Days().key(date))] ?? 0 }
    mutating func set(_ value: Int, on date: Date, today: Date) {
        let days = Days(), k = days.key(date)
        guard days.valid(k), k <= days.key(today) else { return }
        if value == 0 { entries.removeValue(forKey:String(k)) }
        else if Self.valid(value) { entries[String(k)] = value }
    }
    static func valid(_ v: Int) -> Bool { (1...127).contains(v) && v & 3 != 0 }
    func totals(ending end: Date) -> (days:Int, pills:Int) {
        var count = 0, pills = 0
        let calendar = Days()
        for i in 0..<30 {
            let v = self[calendar.shift(end,-i)]
            if v != 0 { count += 1 }
            if v & 4 != 0 { pills += 1 }
        }
        return (count,pills)
    }
    func encode() -> String? {
        guard let data = try? JSONEncoder().encode(entries), data.count < 500000 else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw: String?) -> Journal? {
        guard let raw else { return Journal() }
        guard let map = try? JSONDecoder().decode([String:Int].self,from:Data(raw.utf8)) else { return nil }
        var result = Journal()
        for (date,v) in map {
            let compact = date.replacingOccurrences(of:"-",with:"")
            guard let k = Int(compact), Days().valid(k), valid(v),
                  date == String(k) || date == String(format:"%04d-%02d-%02d",k/10000,k/100%100,k%100),
                  result.entries[String(k)] == nil else { return nil }
            result.entries[String(k)] = v
        }
        return result
    }
}

final class LogBook: ObservableObject {
    static let shared = LogBook()
    private let key = "headache-days.history"
    @Published var journal = Journal()
    @Published var error: String?
    @Published var today = Calendar.current.startOfDay(for:Date())
    private var subscriptions = Set<AnyCancellable>()
    private var saved: String?
    private let preview: Bool
    init(preview: Bool = false, state: PreviewState? = nil) {
        self.preview = preview
        if preview {
            today = Days().cal.date(from:DateComponents(year:2026,month:9,day:26)) ?? today
            if state == .loading { loading = true; return }
            if state == .failed { error = "Can’t read your journal. Your saved marks are untouched." }
            else if state != .empty {
                for (i,v) in [(0,127),(1,2),(15,1),(26,2),(28,3),(3,1),(6,6),(7,3),(12,2),(17,5),(21,1),(23,3),(31,7),(41,2),(50,1),(52,5)] {
                    journal.set(v,on:Days().shift(today,-i),today:today)
                }
            }
        } else {
            reload()
            for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
                NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main).sink { [weak self] _ in
                    self?.today = Calendar.current.startOfDay(for:Date())
                }.store(in:&subscriptions)
            }
        }
    }
    @Published var loading = false
    private var writing = false
    private var loaded = false
    func reload() {
        guard !preview, !loading else { return }
        error = nil
        if loaded { persist(); return }
        loading = true
        Task { @MainActor in
            defer { loading = false }
            do {
                saved = try await DM.storageGet(key)
                guard let data = Journal.read(saved) else {
                    error = "Can’t read your journal. Your saved marks are untouched."
                    return
                }
                journal = data
                loaded = true
            } catch { self.error = "Couldn’t open your journal." }
        }
    }
    func update(_ date: Date, _ value: Int) {
        guard error == nil, !loading else { return }
        var next = journal
        next.set(value,on:date,today:today)
        guard next != journal else { return }
        journal = next
        if !preview { persist() }
    }
    private func persist() {
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            do {
                while true {
                    let snapshot = journal
                    guard let raw = snapshot.encode() else {
                        error = "Journal full. Change not saved."
                        return
                    }
                    try await DM.storageSet(key,raw)
                    if journal == snapshot { break }
                }
            } catch { self.error = "Changes aren’t saved yet. Retry before closing the app." }
        }
    }
}
