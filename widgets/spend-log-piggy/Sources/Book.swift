import Foundation
import DockMagicKit
import SwiftUI

func day(_ date: Date, zone: TimeZone = .current) -> Int {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = zone
    let parts = cal.dateComponents([.year,.month,.day],from:date)
    cal.timeZone = TimeZone(secondsFromGMT:0)!
    return cal.ordinality(of: .day, in: .era, for: cal.date(from:parts)!)!
}

func cents(_ input: String, locale: Locale = .current) -> Int? {
    let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
    let comma = locale.decimalSeparator == ","
    let group = locale.groupingSeparator ?? ","
    let decimal = comma ? "," : "."
    var parts = s.components(separatedBy: decimal)
    if parts.count == 1 && group != decimal && s.components(separatedBy: group).count == 2 &&
        (group == "," || group == ".") && (s.components(separatedBy: group).last?.count ?? 0) <= 2 {
        parts = s.components(separatedBy: group)
    }
    guard parts.count <= 2 else { return nil }
    let groups = parts[0].components(separatedBy: group)
    if groups.count > 1 && (!(1...3).contains(groups[0].count) || groups.dropFirst().contains(where: {$0.count != 3})) { return nil }
    let whole = groups.joined()
    let fraction = parts.count == 2 ? parts[1] : ""
    guard whole.count <= 9, fraction.count <= 2, (whole + fraction).allSatisfy({ "0123456789".contains($0) }),
          let n = Int(whole + fraction + String(repeating:"0", count:2-fraction.count)), n > 0 else { return nil }
    return n
}
func money(_ n: Int) -> String {
    let tail = abs(n)%100
    return (n < 0 ? "−" : "") + String(abs(n)/100) + (tail == 0 ? "" : (Locale.current.decimalSeparator ?? ".") + String(format:"%02d",tail))
}
func short(_ n: Int, limit: Int = 5) -> String {
    if money(n).count <= limit { return money(n) }
    let sign = n < 0 ? "−" : ""
    for (unit,mark) in [(100000000000000,"T"),(100000000000,"B"),(100000000,"M"),(100000,"K")] where abs(n) >= unit {
        return sign + String(abs(n)/unit) + mark
    }
    if abs(n) < 100 { return sign + "<1" }
    return sign + String(abs(n)/100)
}
let icons = ["cup.and.saucer.fill","fork.knife","cart.fill","bus.fill","bag.fill","ticket.fill","heart.fill","ellipsis.circle.fill"]
let names = ["Coffee","Food","Groceries","Transit","Shopping","Fun","Health","Other"]
struct Purchase: Codable, Equatable {
    var sum: Int
    var icon: Int
}
struct Book: Codable, Equatable {
    var date = 0, allowance = 0, extra = 0
    var roll = false
    var purchases = [Purchase]()
    var past = [Int:Int]()
    var draft = "", setting = ""
    var selected = 0
    var spent: Int { purchases.reduce(0){$0+$1.sum} }
    var left: Int { allowance + extra - spent }
    var pigWidth: CGFloat {
        let budget = allowance + extra
        guard budget > 0 else { return 1 }
        return max(0.58, min(1, 0.68 + 0.32 * CGFloat(left) / CGFloat(budget)))
    }
    var word: String { allowance == 0 ? "Set" : left < 0 ? "Thin" : "Plump" }
    mutating func advance(_ today: Int) {
        guard date < today else { return }
        if date > 0 {
            past[date] = spent
            extra = roll ? max(0,left) + allowance*(today-date-1) : 0
        }
        past = past.filter{$0.key > today-7}
        purchases = []
        date = today
    }
    mutating func log() {
        guard allowance > 0, let n = cents(draft), purchases.count < 5000 else { return }
        purchases.append(Purchase(sum:n,icon:selected))
        draft = ""
    }
    func encoded(using encoder: JSONEncoder = JSONEncoder()) throws -> String {
        String(decoding: try encoder.encode(self), as: UTF8.self)
    }
    static func decode(_ s: String) -> Book {
        (try? JSONDecoder().decode(Book.self,from:Data(s.utf8))) ?? Book()
    }
    static func example(_ today:Int,_ thin:Bool) -> Book {
        var b = Book(date:today,allowance:thin ? 3000 : 6000,roll:true)
        b.purchases = [.init(sum:475,icon:0),.init(sum:1800,icon:1),.init(sum:900,icon:3)]
        for (i,n) in [2400,4500,1600,0,5400,3800].enumerated() { b.past[today-6+i] = n }
        return b
    }
}
@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var ready = false
    @Published var failed = false
    var saving:Task<Void,Never>?
    init() {
        Task {
            do {
                if let raw = try await DM.storageGet("daily"), !raw.isEmpty { book = try JSONDecoder().decode(Book.self,from:Data(raw.utf8)) }
                ready = true
                sync()
            } catch { failed = true }
        }
    }
    @Published var book = Book() {
        didSet {
            guard ready else { return }
            let snapshot = book, previous = saving
            saving = Task {
                await previous?.value
                do {
                    let data = try snapshot.encoded()
                    try await DM.storageSet("daily", data)
                    failed = false
                }
                catch { failed = true }
            }
        }
    }
    @Published var pulse = 0
    func sync() {
        let now = day(Date())
        if ready && book.date < now { book.advance(now) }
    }
    func face(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Book {
        if state == .empty || state == .loading { return Book() }
        if preview { return .example(day(Date()),example == "Over") }
        return book
    }
}
