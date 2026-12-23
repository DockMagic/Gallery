import Foundation
import DockMagicKit
import Combine

let samples = [1:"Paper",2:"Cotton",3:"Leather",5:"Wood",10:"Tin",15:"Crystal",20:"China",25:"Silver",30:"Pearl",40:"Ruby",50:"Gold",60:"Diamond"]
var greg: Calendar { Calendar(identifier: .gregorian) }
struct Couple: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var date = ""
    var gift: String? = nil
    static func dateString(_ value: Date) -> String {
        let parts = greg.dateComponents([.year,.month,.day],from:value)
        return String(format:"%04d-%02d-%02d",parts.year ?? 0,parts.month ?? 0,parts.day ?? 0)
    }
    func wedding(_ now: Date) -> Date? {
        guard date.utf8.count == 10, date.utf8.allSatisfy({$0 == 45 || (48...57).contains($0)}) else { return nil }
        let p = date.split(separator:"-", omittingEmptySubsequences:false)
        guard date.utf8.count == 10, p.map({$0.count}) == [4,2,2],
              let y = Int(p[0]), (1583...9999).contains(y), let m = Int(p[1]), (1...12).contains(m),
              let d = Int(p[2]), (1...31).contains(d),
              let value = greg.date(from: DateComponents(year:y,month:m,day:d)),
              greg.component(.day,from:value) == d, value <= now else { return nil }
        return value
    }
    func next(_ now: Date) -> Event? {
        guard let w = wedding(now) else { return nil }
        let today = greg.startOfDay(for:now)
        var n = max(1,greg.component(.year,from:today)-greg.component(.year,from:w))
        if let candidate = greg.date(byAdding:.year,value:n,to:w), candidate < today { n += 1 }
        guard let a = greg.date(byAdding:.year,value:n,to:w),
              let days = greg.dateComponents([.day],from:today,to:a).day else { return nil }
        return Event(pair:self, date:a, years:n, days:days)
    }
}
struct Event: Identifiable {
    var pair: Couple
    var id: UUID { pair.id }
    var date: Date
    var years, days: Int
    var material: String? { samples[years] }
    var spoken: String { "\(pair.name), anniversary, \(countdown), year \(years)" + (material.map { ", " + $0 } ?? "") }
    var countdown: String { days == 0 ? "Today" : "\(days) " + (days == 1 ? "day" : "days") }
    var stamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:date)
    }
}
enum Problem: Error { case invalid, full }
struct Book: Codable, Equatable {
    var pairs = [Couple]()
    var draft: Couple?
    var alerts: Bool?
    var queued: [String:Date]?
    func sorted(_ now: Date) -> [Event] {
        pairs.compactMap{$0.next(now)}.sorted{$0.days < $1.days}
    }
    func targets(_ now: Date) -> [String:Date] {
        var list = [String:Date]()
        guard alerts != false else { return list }
        for event in sorted(now) {
            guard let day = greg.date(byAdding:.day,value:-14,to:event.date),
                  let time = greg.date(bySettingHour:9,minute:0,second:0,of:day),
                  time > now, time.timeIntervalSince(now) < 30*86400 else { continue }
            list["anniversary-theme-" + String(Int(time.timeIntervalSince1970))] = time
        }
        return list
    }
    mutating func commit(_ now: Date) throws {
        guard var d = draft, d.wedding(now) != nil else { throw Problem.invalid }
        d.name = d.name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !d.name.isEmpty else { throw Problem.invalid }
        if let i = pairs.firstIndex(where:{$0.id == d.id}) { pairs[i] = d }
        else { pairs.append(d) }
        draft = nil
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 460000 else { throw Problem.full }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ string: String) throws -> Book {
        let data = Data(string.utf8)
        let decoder = JSONDecoder()
        let b: Book
        if let old = try? decoder.decode([Couple].self,from:data) { b = Book(pairs:old) }
        else { b = try decoder.decode(Book.self,from:data) }
        guard Set(b.pairs.map(\.id)).count == b.pairs.count,
              b.pairs.allSatisfy({$0.wedding(.distantFuture) != nil}) else { throw Problem.invalid }
        return b
    }
}
@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var book = Book()
    @Published var ready = false
    @Published var failure = ""
    @Published var reminderIssue = ""
    @Published var now = Date()
    private let key = "anniversary.book"
    private var observers = Set<AnyCancellable>()
    private var busy = false
    private var dirty = false
    private var reconcile = false
    static let preview = Ledger(preview:true)
    init(preview:Bool = false) {
        if preview { return }
        for note in [Notification.Name.NSCalendarDayChanged,.NSSystemTimeZoneDidChange,.NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:note).receive(on:DispatchQueue.main).sink { [weak self] _ in
                self?.refresh()
            }.store(in:&observers)
        }
        retry()
    }
    func refresh() {
        now = Date()
        if ready { save(true) }
    }
    func retry() {
        if ready { save(true); return }
        guard !busy else { return }
        busy = true
        failure = ""
        Task {
            do {
                if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
                ready = true
                busy = false
                refresh()
            } catch { busy = false; failure = "Couldn’t read saved couples. Data left intact." }
        }
    }
    func change(_ edit: (inout Book) -> Void) {
        var copy = book
        edit(&copy)
        guard (try? copy.encoded()) != nil else { failure = "Storage full. Shorten an entry."; return }
        let update = book.pairs != copy.pairs || book.alerts != copy.alerts
        book = copy
        save(update)
    }
    private func save(_ check: Bool) {
        dirty = true
        reconcile = reconcile || check
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while dirty {
                dirty = false
                do { try await DM.storageSet(key,book.encoded()); failure = "" }
                catch { failure = "Changes unsaved. Retry before quitting."; return }
                if reconcile {
                    reconcile = false
                    await syncAlerts()
                }
            }
        }
    }
    private func syncAlerts() async {
        let target = book.targets(now)
        var pending = (book.queued ?? [:]).filter{$0.value > now}
        defer {
            if pending != book.queued { book.queued = pending; dirty = true }
        }
        do {
            if book.alerts != false && target.isEmpty && pending.isEmpty {
                try await DM.cancelNotification(id:"anniversary-check")
            }
            for id in pending.keys.sorted() where target[id] == nil {
                try await DM.cancelNotification(id:id)
                pending[id] = nil
            }
            for (id,t) in target.sorted(by:{$0.value < $1.value}) where pending[id] == nil {
                try await DM.scheduleNotification(id:id,title:anniversaryTitle,body:"An anniversary is two weeks away. Check your gift ideas.",at:t)
                pending[id] = t
            }
            reminderIssue = ""
        } catch DMError.permissionDenied { reminderIssue = "Reminders off. Allow notifications." }
        catch { reminderIssue = "Reminders may be out of date." }
    }
}
