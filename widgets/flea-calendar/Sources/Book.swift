import Foundation
import Combine
import DockMagicKit

enum Span: String, Codable, CaseIterable {
    case days, weeks, months, years
    var component: Calendar.Component {
        switch self {
        case .days: return .day
        case .weeks: return .weekOfYear
        case .months: return .month
        case .years: return .year
        }
    }
}
enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year,.month,.day], from: date)
        return String(format:"%04d-%02d-%02d", c.year ?? 0,c.month ?? 0,c.day ?? 0)
    }
    static func date(_ s: String) -> Date? {
        let p = s.components(separatedBy:"-").compactMap(Int.init)
        guard s.count == 10, p.count == 3, (1...9999).contains(p[0]), (1...12).contains(p[1]), (1...31).contains(p[2]),
              let d = calendar.date(from: DateComponents(year:p[0],month:p[1],day:p[2],hour:12)), key(d) == s else { return nil }
        return d
    }
    static func next(_ s:String, _ input:String, _ unit:Span) -> String? {
        let raw = input.trimmingCharacters(in:.whitespacesAndNewlines)
        guard raw.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(raw), n > 0,
              n <= 3660000 / ([Span.days:1,.weeks:7,.months:28,.years:365][unit] ?? 1),
              let start = date(s), let end = calendar.date(byAdding:unit.component,value:n,to:start),
              key(end).count == 10, key(end) > s else { return nil }
        return key(end)
    }
    static func distance(_ from:String,_ to:String) -> Int {
        guard let a = date(from), let b = date(to) else { return 0 }
        return calendar.dateComponents([.day],from:a,to:b).day ?? 0
    }
    static func label(_ n:Int) -> String {
        if n == 0 { return "Today" }
        let value = n.magnitude
        return "\(value) day" + (value == 1 ? "" : "s") + (n < 0 ? " late" : "")
    }
}
extension String {
    var cleaned:String { trimmingCharacters(in:.whitespacesAndNewlines) }
}
struct Record: Codable, Identifiable {
    var id = UUID()
    var pet:String
    var kind:String
    var product:String
    var interval:String
    var unit:Span
    var dates:[String]
    var stopped:Bool?
    var reminder:Bool?
    var due:String? { Day.next(dates.last ?? "",interval,unit) }
    var period:String { interval.cleaned + " " + (Int(interval.cleaned) == 1 ? String(unit.rawValue.dropLast()) : unit.rawValue) }
    mutating func finish(_ today:String) -> Bool {
        guard stopped != true, let last = dates.last, today > last, Day.next(today,interval,unit) != nil else { return false }
        dates.append(today)
        return true
    }
}
struct Draft:Codable {
    var name = ""
    var pet = ""
    var kind = "Flea drops"
    var product = ""
    var interval = ""
    var unit = Span.days
    var given:String?
    var page = "Due"
    func record(today:String) -> Record? {
        let day = given ?? today
        guard !pet.cleaned.isEmpty, !product.cleaned.isEmpty, day <= today,
              Day.next(day,interval,unit) != nil else { return nil }
        return Record(pet:pet,kind:kind,product:product,interval:interval.cleaned,unit:unit,dates:[day])
    }
}
struct HistoryRow:Identifiable {
    let record:Record
    let index:Int
    let day:String
    var id:String { record.id.uuidString + "-" + String(index) }
    var line:String { "\(day)   \(record.pet) · \(record.kind) · \(record.product)" }
}
struct Book:Codable {
    var version:Int? = 1
    var pets:[String] = []
    var records:[Record] = []
    var draft:Draft?
    var form:Draft {
        get { draft ?? Draft() }
        set { draft = newValue }
    }
    mutating func addPet(_ name:String) -> Bool {
        let clean = name.cleaned
        guard !clean.isEmpty, !pets.contains(where:{$0.caseInsensitiveCompare(clean) == .orderedSame}) else { return false }
        pets.append(clean)
        form.pet = clean
        form.name = ""
        return true
    }
    var pending:[Record] {
        records.filter{$0.stopped != true}.sorted{($0.due ?? "") < ($1.due ?? "")}
    }
    var rows:[HistoryRow] {
        var result:[HistoryRow] = []
        for record in records {
            for (index,day) in record.dates.enumerated() {
                result.append(HistoryRow(record:record,index:index,day:day))
            }
        }
        return result.sorted { a,b in
            if a.day == b.day { return a.line > b.line }
            return a.day > b.day
        }
    }
    var history:[String] { rows.map(\.line) }
    enum Invalid:Error { case book }
    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count < 5_000_000 else { throw Invalid.book }
        return data
    }
    static func read(_ data:Data) throws -> Book {
        let b = try JSONDecoder().decode(Book.self,from:data)
        guard (0...1).contains(b.version ?? 0), Set(b.pets).count == b.pets.count,
              Set(b.records.map(\.id)).count == b.records.count,
              b.records.allSatisfy({r in b.pets.contains(r.pet) && r.due != nil && r.dates.allSatisfy{Day.date($0) != nil}}) else {throw Invalid.book}
        return b
    }
}

final class Ledger:ObservableObject {
    static let shared = Ledger()
    @Published var book = Book() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var notice = ""
    @Published var today = Day.key(Date())
    private var loading = false
    private var saving = false
    private var dirty = false
    private var known:[UUID:String] = [:]
    private var bag = Set<AnyCancellable>()
    private let file = "flea-calendar.json"
    init(sample:String? = nil) {
        if let sample {
            failed = sample == "failed"
            ready = !failed && sample != "loading"
            if sample == "normal" || sample == "History" || sample == "Add" {
                var b = Book()
                b.pets = ["Milo","Fern","Pip"]
                b.form.pet = "Milo"
                b.form.page = sample == "normal" ? "Due" : sample
                for (i,k) in ["Flea drops","Worming","Vaccine"].enumerated() {
                    let date = Day.calendar.date(byAdding:.day,value:3+i*5-30,to:Date()) ?? Date()
                    b.records.append(Record(pet:b.pets[i],kind:k,product:["Spot-on","Oral tablet","Booster"][i],interval:"30",unit:.days,dates:[Day.key(date)]))
                }
                ready = false
                book = b
                ready = true
            }
            return
        }
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink { [weak self] _ in
                self?.refresh()
            }.store(in:&bag)
        }
    }
    func refresh() {
        let now = Day.key(Date())
        if today != now { today = now }
        if ready { sync() }
    }
    @MainActor func load() async {
        guard !loading else {return}
        if ready { refresh(); return }
        loading = true
        failed = false
        defer {loading = false}
        do {
            if let data = try await DM.dataGet(file) { book = try Book.read(data) }
            ready = true
            refresh()
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !saving else {return}
        saving = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(file,book.encoded())
                    unsaved = false
                } catch { unsaved = true }
            }
            saving = false
            if !unsaved { sync() }
        }
    }
    private var syncing = false
    private var again = false
    func sync() {
        guard !saving, !unsaved else {return}
        if syncing { again = true; return }
        syncing = true
        Task { @MainActor in
            repeat {
                again = false
                var issue = ""
                for r in book.records {
                    let id = r.id.uuidString
                    guard let due = r.due, let day = Day.date(due),
                          let at = Day.calendar.date(bySettingHour:9,minute:0,second:0,of:day) else {continue}
                    let wants = r.reminder == true && r.stopped != true
                    let target = wants && at > Date() && at.timeIntervalSinceNow < 30*86400 ? due + TimeZone.current.identifier : ""
                    if known[r.id] == target || (known[r.id] == nil && r.reminder == nil) { continue }
                    do {
                        if target.isEmpty {
                            try await DM.cancelNotification(id:id)
                        } else {
                            try await DM.scheduleNotification(id:id,title:"Flea Calendar",body:"\(r.pet) · \(r.kind) due today — \(r.product)",at:at)
                        }
                        known[r.id] = target
                    } catch {
                        issue = "Reminder update failed. Check notification access and retry."
                    }
                }
                notice = issue
            } while again
            syncing = false
        }
    }
}
