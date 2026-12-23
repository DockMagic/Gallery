import Foundation
import DockMagicKit
import SwiftUI

enum Rules {
    static var cal: Calendar { Calendar(identifier: .gregorian) }
    static func format(_ date: Date, _ pattern: String = "yyyy-MM-dd") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = cal
        f.dateFormat = pattern
        return f.string(from:date)
    }
    static func parse(_ s:String) -> Date? {
        let a = s.split(separator:"-",omittingEmptySubsequences:false)
        guard a.count == 3, let y = Int(a[0]), (1900...9999).contains(y),
              let m = Int(a[1]), (1...12).contains(m), let d = Int(a[2]), (1...31).contains(d),
              let date = cal.date(from:DateComponents(year:y,month:m,day:d)), format(date) == s else { return nil }
        return date
    }
    static func add(_ days:Int,to date:Date) -> Date {
        cal.date(byAdding:.day,value:days,to:date) ?? date
    }
    static func distance(_ today:Date,_ date:Date) -> Int {
        cal.dateComponents([.day],from:cal.startOfDay(for:today),to:cal.startOfDay(for:date)).day ?? 0
    }
    static func cents(_ raw:String, locale:Locale = .current) -> Int? {
        if raw.isEmpty { return 0 }
        let sep = locale.decimalSeparator ?? "."
        let group = locale.groupingSeparator ?? ","
        let parts = raw.components(separatedBy:sep)
        guard parts.count <= 2 else { return nil }
        let whole = parts[0].components(separatedBy:group)
        if whole.count > 1 && (!(1...3).contains(whole[0].count) || whole.dropFirst().contains(where:{$0.count != 3})) { return nil }
        let digits = whole.joined()
        let fraction = parts.count == 2 ? parts[1] : ""
        guard !digits.isEmpty || !fraction.isEmpty, fraction.count <= 2,
              (digits+fraction).allSatisfy({"0123456789".contains($0)}),
              let n = Int(digits+fraction+String(repeating:"0",count:2-fraction.count)), n <= 99999999 else { return nil }
        return n
    }
    static func money(_ cents:Decimal) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from:NSDecimalNumber(decimal:cents/100)) ?? "\(cents/100)"
    }
}

struct Loan: Codable, Identifiable {
    var id = UUID()
    var title, borrower, library, due:String
    var length, limit, fine:Int
    var used = 0
    var date:Date { Rules.parse(due) ?? Date.distantPast }
    var valid:Bool {
        Rules.parse(due) != nil && (1...36500).contains(length) && (0...99999).contains(limit)
        && (0...limit).contains(used) && (0...99999999).contains(fine)
        && ![title,borrower,library].contains(where:{$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty})
    }
    func renewed() -> Loan? {
        guard valid, used < limit else { return nil }
        var next = self
        next.used += 1
        next.due = Rules.format(Rules.add(length,to:date))
        return next.valid ? next : nil
    }
    func charge(_ now:Date) -> Decimal { Decimal(max(0, -Rules.distance(now,date))) * Decimal(fine) }
}
struct Draft:Codable {
    var title="", borrower="", library="", due="", length="21", limit="0", fine=""
    static func fresh(_ today:Date) -> Draft {
        var d = Draft()
        d.due = Rules.format(Rules.add(Int(d.length) ?? 21,to:today))
        return d
    }
    func loan() throws -> Loan {
        func clean(_ s:String)->String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
        guard ![title,borrower,library].map(clean).contains("") else { throw Issue("Enter a title, borrower and library.") }
        guard Rules.parse(clean(due)) != nil else { throw Issue("Use a real date from 1900–9999 in YYYY-MM-DD format.") }
        guard let days = Int(clean(length)), (1...36500).contains(days),
              let count = Int(clean(limit)), (0...99999).contains(count) else { throw Issue("Use 1–36500 days and 0–99999 renewals.") }
        guard let amount = Rules.cents(clean(fine)) else { throw Issue("Enter a daily fine from 0 to \(Rules.money(99999999)), or leave blank.") }
        return Loan(title:clean(title),borrower:clean(borrower),library:clean(library),due:clean(due),length:days,limit:count,fine:amount)
    }
}
struct Issue:Error { let message:String; init(_ s:String){message=s} }
struct Ledger:Codable {
    var books:[Loan] = []
    var draft:Draft?
    var alerts:Bool? = true
    var queued:[String]?
    var enabled:Bool { alerts ?? true }
    func encode() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 490000 else { throw Issue("Storage full. Shorten the draft or return books.") }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String) throws -> Ledger {
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        let state:Ledger
        if raw.trimmingCharacters(in:.whitespacesAndNewlines).first == "[" {
            state = Ledger(books:try decoder.decode([Loan].self,from:data))
        } else { state = try decoder.decode(Ledger.self,from:data) }
        guard state.books.allSatisfy({$0.valid}), Set(state.books.map(\.id)).count == state.books.count else { throw Issue("Unreadable loans") }
        return state
    }
    var earliest:Date? { books.map(\.due).min().flatMap(Rules.parse) }
    mutating func returnBooks(_ ids:Set<UUID>) { books.removeAll{ids.contains($0.id)} }
    func soon(_ now:Date)->Int { let end = Rules.format(Rules.add(3,to:now)); return books.filter{$0.due <= end}.count }
    func reminders(_ now:Date) -> [String:Date] {
        var result:[String:Date] = [:]
        guard enabled else { return result }
        for b in books {
            for offset in [-2,0] {
                let day = Rules.add(offset,to:b.date)
                guard Rules.distance(now,day) >= 0, let morning = Rules.cal.date(bySettingHour:9,minute:0,second:0,of:day) else {continue}
                let time = max(morning,now.addingTimeInterval(10))
                if Rules.cal.isDate(time,inSameDayAs:day), time.timeIntervalSince(now) < 30*86400 {
                    result[Rules.format(day)] = time
                }
            }
        }
        return result
    }
    static func sample(_ now:Date)->Ledger {
        Ledger(books:[("The Secret Garden","Child","Central Library",-3),("The Wind in the Willows","Parent","Central Library",2),("Treasure Island","Child","Hilltop Library",8)].map{
            Loan(title:$0.0,borrower:$0.1,library:$0.2,due:Rules.format(Rules.add($0.3,to:now)),length:21,limit:2,fine:25)
        })
    }
}

@MainActor final class Desk:ObservableObject {
    static let shared = Desk()
    @Published var state = Ledger()
    @Published var phase = "Loading"
    @Published var warning = ""
    @Published var notice = ""
    @Published var now = Date()

    private var writing = false, syncing = false, pending = false
    private var revision = 0
    private let key = "due-slips"
    func load() async {
        guard !phase.isEmpty, phase != "Reading" else {return}
        phase = "Reading"
        do {
            if let raw = try await DM.storageGet(key) { state = try Ledger.read(raw) }
            phase = ""
            refresh()
        } catch { phase = "Retry" }
    }
    func refresh(){
        now = Date()
        if phase.isEmpty { sync() }
    }
    func save(_ next:Ledger,update:Bool = true) {
        state = next
        revision += 1
        if update { pending = true }
        guard !writing else {return}
        writing = true
        Task {
            while true {
                let version = revision
                do {
                    try await DM.storageSet(key,try state.encode())
                    warning = ""
                } catch { warning = (error as? Issue)?.message ?? "Changes unsaved. Retry saving." }
                if version == revision {break}
            }
            writing = false
            if pending && warning.isEmpty {sync()}
        }
    }
    func sync(){
        pending = true
        guard !syncing else {return}
        syncing = true
        Task {
            while pending {
                pending = false
                let today = Date()
                let plan = state.reminders(today)
                var ids = Set(state.queued ?? [])
                ids = ids.filter{$0 >= Rules.format(today)}
                notice = ""
                do {
                    for day in ids.subtracting(plan.keys) {
                        try await DM.cancelNotification(id:"slip-"+day)
                        ids.remove(day)
                    }
                    for day in plan.keys.sorted() where !ids.contains(day) {
                        if let time = plan[day] {
                            try await DM.scheduleNotification(id:"slip-"+day,title:"Due Slips",body:"Library books are due today or in two days. Check your slips.",at:time)
                            ids.insert(day)
                        }
                    }
                } catch { notice = "Reminders may be off. Check permissions or retry." }
                if ids != Set(state.queued ?? []) {
                    var copy = state
                    copy.queued = ids.sorted()
                    save(copy,update:false)
                }
            }
            syncing = false
        }
    }
}
