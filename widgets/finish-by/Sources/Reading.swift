import Foundation
import DockMagicKit
import Combine

enum Day {
    static var calendar: Calendar { Calendar(identifier: .gregorian) }
    static var utc: Calendar {
        var c = calendar
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? c.timeZone
        return c
    }
    static func number(_ date: Date) -> Int {
        let parts = calendar.dateComponents([.year,.month,.day], from: date)
        return Int((utc.date(from: parts) ?? date).timeIntervalSince1970 / 86400)
    }
    static func date(_ day: Int) -> Date {
        let d = Date(timeIntervalSince1970: Double(day)*86400)
        var parts = utc.dateComponents([.year,.month,.day], from: d)
        parts.hour = 12
        return calendar.date(from: parts) ?? d
    }
    static func bounds(_ first:Int,_ last:Int) -> ClosedRange<Date> {
        let lower = calendar.startOfDay(for:date(first))
        let upper = date(max(first,last)).addingTimeInterval(36000)
        return lower...max(lower,upper)
    }
    static var today: Int { number(Date()) }
    static func label(_ day: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from: date(day))
    }
}
func pages(_ n: Int) -> String { "\(n) " + (n == 1 ? "page" : "pages") }
func days(_ n: Int) -> String { "\(n) " + (n == 1 ? "day" : "days") }

struct Draft: Codable {
    var title = ""
    var total = ""
    var page = ""
    var due = Day.today + 14
    var rest = Set<Int>()
    static func parse(_ s: String) -> Int? {
        guard !s.isEmpty, s.utf8.count <= 4, s.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(s)
    }
    func make(_ now: Int) -> Reading? {
        let name = title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty, name.utf8.count <= 180, let t = Self.parse(total), t > 0,
              let p = Self.parse(page), p <= t, (now...now+730).contains(due) else { return nil }
        let b = Reading(title:name,total:t,start:now,due:due,initial:p,log:[:],rest:rest.filter { now...due ~= $0 })
        return b.count(now,due)>0 ? b : nil
    }
}
struct Reading: Codable, Identifiable {
    var id = UUID()
    var title: String
    var total, start, due, initial: Int
    var log: [Int:Int]
    var rest: Set<Int>?
    var last: Int { log.keys.max() ?? start }
    var page: Int { log[last] ?? initial }
    var done: Bool { page == total }
    var duration: Int { last-start+1 }
    var valid: Bool {
        (-100000...500000).contains(start) && (start...start+730).contains(due) &&
        (1...9999).contains(total) && (0...total).contains(initial) &&
        log.allSatisfy { (start...500000).contains($0.key) && (0...total).contains($0.value) } &&
        (rest ?? []).allSatisfy { (start...due).contains($0) } && count(start,due)>0
    }
    func count(_ from:Int,_ to:Int) -> Int {
        let a = max(start,from), b = min(due,to)
        guard a <= b else { return 0 }
        return b-a+1-(rest ?? []).filter { a...b ~= $0 }.count
    }
    func planned(_ d:Int) -> Int {
        let n = max(1,count(start,due))
        return initial + ((total-initial)*count(start,d)+n-1)/n
    }
    // Walk the schedule once, even for two-year plans with hundreds of breaks.
    func planPages() -> [Int] {
        guard valid else { return [] }
        let n = count(start,due)
        var elapsed = 0
        return (start...due).map { day in
            if rest?.contains(day) != true { elapsed += 1 }
            return initial + ((total-initial)*elapsed+n-1)/n
        }
    }
    func morning(_ day:Int) -> Int {
        log.keys.filter { $0 < day }.max().flatMap { log[$0] } ?? initial
    }
    func owed(_ day:Int) -> Int? {
        guard day <= due else { return nil }
        guard count(day,day)>0 else { return 0 }
        let base = morning(day)
        let quota = target(day,from:base) ?? 0
        return max(0,base + quota - page)
    }
    func goal(_ day:Int, expanded:Bool = false) -> String {
        guard let left = owed(day) else { return "Overdue" }
        if count(day,day)==0 { return "Rest day" }
        return left == 0 ? "Done for today" : pages(left) + (expanded ? " today" : "")
    }
    func target(_ d:Int,from baseline:Int? = nil) -> Int? {
        let n = count(d,due)
        guard n>0 else { return nil }
        return count(d,d)==0 ? 0 : (total-(baseline ?? page)+n-1)/n
    }
    func status(_ d:Int) -> String {
        let gap = page-planned(d-1)
        return gap == 0 ? "On pace" : gap>0 ? "Ahead" : "Behind"
    }
    mutating func record(_ value:String,_ day:Int) -> Bool {
        guard let p = Draft.parse(value), p<=total, day>=last, day<=500000 else { return false }
        log[day] = p
        return true
    }
}
enum ReadError: Error { case invalid }
struct Shelf: Codable {
    var books:[Reading] = []
    var draft:Draft?
    var entry:String?
    func encode() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 490000 else { throw ReadError.invalid }
        return String(decoding:data, as:UTF8.self)
    }
    static func decode(_ raw:String?) throws -> Shelf {
        guard let raw else { return Shelf() }
        let data = Data(raw.utf8)
        let shelf: Shelf
        if let old = try? JSONDecoder().decode([Reading].self,from:data) {
            shelf = Shelf(books:old)
        } else { shelf = try JSONDecoder().decode(Shelf.self,from:data) }
        guard shelf.books.allSatisfy({ $0.valid }), Set(shelf.books.map(\.id)).count == shelf.books.count,
              (-100000...500000).contains(shelf.draft?.due ?? 0),
              (shelf.draft?.rest ?? []).allSatisfy({ (-100000...500000).contains($0) }) else { throw ReadError.invalid }
        return shelf
    }
    static func example(_ d:Int) -> Shelf {
        Shelf(books:[
            Reading(title:"The Glass Orchard",total:360,start:d-8,due:d+10,initial:0,log:[d-6:40,d-4:76,d-2:180,d:182],rest:[d+2,d+6]),
            Reading(title:"A Map of Rain",total:240,start:d-5,due:d+15,initial:10,log:[d-2:45]),
            Reading(title:"Winter Letters",total:184,start:d-20,due:d-4,initial:0,log:[d-9:184])])
    }
}
enum ShelfLoad {
    case idle, loading, ready, failed
    mutating func begin(preview:Bool, retry:Bool = false) -> Bool {
        guard !preview, self == .idle || (retry && self == .failed) else { return false }
        self = .loading
        return true
    }
}

@MainActor final class Library: ObservableObject {
    static let shared = Library()
    @Published var shelf = Shelf()
    @Published var state = "Loading"
    @Published var today = Day.today
    private var saving = false
    private let key = "finish-line"
    private var observer: AnyCancellable?
    private var phase = ShelfLoad.idle
    private var pending: String?

    // Only mounted live views may initiate storage access. The tile and popup
    // can appear together and can be recreated while the read is in flight.
    func load(preview: Bool, retry: Bool = false) {
        guard phase.begin(preview:preview,retry:retry) else { return }
        if observer == nil {
            observer = NotificationCenter.default.publisher(for:.NSCalendarDayChanged)
                .receive(on:RunLoop.main).sink { [weak self] _ in self?.today = Day.today }
        }
        if state != "Loading" { state = "Loading" }
        Task {
            DM.log("Finish Line opening local storage")
            do {
                let restored = try Shelf.decode(try await DM.storageGet(key))
                today = Day.today
                shelf = restored
                phase = .ready
                state = ""
                DM.log("Finish Line ready")
            } catch {
                phase = .failed
                state = "Read error"
                DM.log("Finish Line local read failed")
            }
        }
    }
    func set(_ next:Shelf) {
        guard phase == .ready else { return }
        guard let encoded = try? next.encode() else { state = "Shelf full"; return }
        pending = encoded
        shelf = next
        save()
    }
    func save() {
        guard phase == .ready, !saving else { return }
        if state != "" { state = "" }
        guard pending != nil else { return }
        saving = true
        Task {
            defer { saving = false }
            while let value = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, value)
                } catch {
                    if pending == nil { pending = value }
                    state = "Unsaved"
                    DM.log("Finish Line local write failed")
                    return
                }
            }
        }
    }
}
