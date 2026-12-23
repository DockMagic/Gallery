import Foundation
import DockMagicKit
import SwiftUI

// Money is stored in cents and rates in hundredths of a percent.
func cents(_ input: String, locale: Locale = .current) -> Int? {
    var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
    let comma = locale.decimalSeparator == ","
    let group: Character = comma ? "." : ","
    if locale.groupingSeparator?.trimmingCharacters(in: .whitespaces).isEmpty == true {
        for ch in [" ", "\u{202f}", "\u{a0}"] { s = s.replacingOccurrences(of: ch, with: String(group)) }
    }
    let parts = s.split(separator: comma ? "," : ".", omittingEmptySubsequences: false)
    guard !s.isEmpty, parts.count <= 2 else { return nil }
    let fraction = parts.count == 2 ? String(parts[1]) : ""
    let groups = parts[0].split(separator: group, omittingEmptySubsequences: false)
    let whole = groups.joined()
    guard !whole.isEmpty || !fraction.isEmpty, whole.count <= 9, fraction.count <= 2,
          groups.count <= 1 || ((1...3).contains(groups[0].count) && groups.dropFirst().allSatisfy({ $0.count == 3 })),
          (whole + fraction).allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
    return Int(whole + (fraction + "00").prefix(2))
}
func dollars(_ value: Int) -> String {
    let tail = value % 100
    return "$" + (value / 100).formatted(.number.locale(Locale(identifier:"en_US"))) + (tail == 0 ? "" : String(format:".%02d",tail))
}
func shortMoney(_ n: Int) -> String {
    if n == 0 { return "$0" }
    if n < 100 { return "<$1" }
    if n < 99950 { return "$\((n+50)/100)" }
    for (unit,suffix) in [(100000,"K"),(100000000,"M"),(100000000000,"B")] {
        let v = Double(n)/Double(unit)
        if v < 999.5 {
            return "$" + String(format: v < 9.95 && (v*10).rounded().truncatingRemainder(dividingBy:10) != 0 ? "%.1f" : "%.0f",v) + suffix
        }
    }
    return "$1T+"
}
struct Debt: Codable, Identifiable {
    var id = UUID()
    var name: String
    var original: Int
    var left: Int
    var rate: Int
    var minimum: Int
    var lastPrincipal: Int?
    var fraction: Double { Double(left)/Double(original) }
    var interest: Int { (left * rate + 60000)/120000 }
}
struct Plan: Equatable {
    var months = 0
    var cost = 0
    func date(_ start: Date, zone: TimeZone = .current) -> String {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let end = cal.date(byAdding:.month,value:months,to:start) ?? start
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "MMM yyyy"
        return f.string(from:end)
    }
}
struct Ledger: Codable {
    var debts: [Debt] = []
    var name = "", balance = "", rate = "", minimum = "", extra = ""
    var selected: UUID?
    var amount = "", interest = ""
    var total: Int { debts.reduce(0){$0+$1.left} }
    var fraction: Double {
        let base = debts.reduce(0){$0+$1.original}
        return base == 0 ? 1 : Double(total)/Double(base)
    }
    var melted: Int {
        let base = debts.reduce(0){$0+$1.original}
        return base == 0 ? 0 : (base-total)*100/base
    }
    var active: [Debt] { debts.filter{$0.left > 0} }
    var budget: Int? {
        guard let more = extra.isEmpty ? 0 : cents(extra) else { return nil }
        return debts.reduce(more){$0+$1.minimum}
    }
    mutating func add() -> Bool {
        let label = name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !label.isEmpty, label.count <= 28, debts.count < 100,
              let b = cents(balance), b > 0, let r = cents(rate), r <= 10000,
              let m = cents(minimum), m > 0 else { return false }
        debts.append(Debt(name:label,original:b,left:b,rate:r,minimum:m))
        name = ""; balance = ""; rate = ""; minimum = ""
        return true
    }
    mutating func closePayment() { selected = nil; amount = ""; interest = "" }
    mutating func pay() -> Bool {
        guard let i = debts.firstIndex(where:{$0.id == selected}),
              let paid = cents(amount), let fees = interest.isEmpty ? 0 : cents(interest),
              fees < paid, paid-fees <= debts[i].left else { return false }
        debts[i].lastPrincipal = paid-fees
        debts[i].left -= paid-fees
        closePayment()
        return true
    }
    mutating func undo(_ id: UUID) {
        guard let i = debts.firstIndex(where:{$0.id == id}), let n = debts[i].lastPrincipal else { return }
        debts[i].left += n
        debts[i].lastPrincipal = nil
    }
    func estimate(high: Bool) -> Plan? {
        guard let budget else { return nil }
        var list = active
        var plan = Plan()
        while !list.isEmpty {
            guard plan.months < 1200 else { return nil }
            plan.months += 1
            list.sort {
                if high && $0.rate != $1.rate { return $0.rate > $1.rate }
                if $0.left != $1.left { return $0.left < $1.left }
                return $0.rate > $1.rate
            }
            var cash = budget
            for i in list.indices {
                let charge = list[i].interest
                plan.cost += charge
                // Stop projections that would grow beyond the arithmetic range.
                if list[i].left > 100_000_000_000_000 { return nil }
                list[i].left += charge
                let due = min(list[i].left,list[i].minimum)
                list[i].left -= due
                cash -= due
            }
            for i in list.indices where cash > 0 {
                let p = min(cash,list[i].left)
                list[i].left -= p
                cash -= p
            }
            list.removeAll{$0.left == 0}
        }
        return plan
    }
    static let sample = Ledger(debts:[
        Debt(name:"Car loan",original:850000,left:574000,rate:625,minimum:21500),
        Debt(name:"Credit card",original:420000,left:231000,rate:1990,minimum:8500),
        Debt(name:"Furniture",original:220000,left:37000,rate:350,minimum:5500)
    ],extra:"150")
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func decode(_ s:String) throws -> Ledger { try JSONDecoder().decode(Self.self,from:Data(s.utf8)) }
}
struct Melt {
    let id: UUID
    let rowStart: Double
    let tileStart: Double
    let start = Date()
    func progress(at date: Date) -> Double {
        min(1,max(0,date.timeIntervalSince(start)/1.1))
    }
}

@MainActor final class Store: ObservableObject {
    @Published var melt: Melt?
    func recordPayment() -> Bool {
        guard let debt = book.debts.first(where:{$0.id == book.selected}) else { return false }
        let event = Melt(id:debt.id,rowStart:debt.fraction,tileStart:book.fraction)
        guard book.pay() else { return false }
        melt = event
        Task {
            try? await Task.sleep(for:.milliseconds(1200))
            if melt?.start == event.start { melt = nil }
        }
        return true
    }
    static let shared = Store()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var book = Ledger() { didSet { if ready { save() } } }
    private let key = "debtMelter.v1"
    private var loading = false
    private var saving = false
    private var dirty = false
    func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let s = try await DM.storageGet(key) { book = try Ledger.decode(s) }
            ready = true; failed = false
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do { try await DM.storageSet(key,book.encoded()); unsaved = false }
                catch { unsaved = true }
            }
            saving = false
        }
    }
}
