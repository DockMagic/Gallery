import Foundation
import DockMagicKit
import Combine

struct Month: Equatable {
    var year: Int
    var number: Int
    var key: String { String(format: "%04d-%02d", year, number) }
    var title: String {
        ["January","February","March","April","May","June","July","August","September","October","November","December"][number-1] + " " + String(year)
    }
    func offset(_ step: Int) -> Self {
        let n = year * 12 + number - 1 + step
        return Month(year: n/12, number: n%12+1)
    }
}
struct Today {
    let month: Month
    let day: Int
    let daysLeft: Int
    init(_ date: Date, zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        month = Month(year: cal.component(.year, from: date), number: cal.component(.month, from: date))
        day = cal.component(.day, from: date)
        daysLeft = (cal.range(of: .day, in: .month, for: date)?.count ?? day) - day + 1
    }
}

enum UnitOfCash: String, Codable, CaseIterable {
    case USD, EUR, GBP, VND, JPY, INR, CAD, AUD, NZD, SGD, CHF, CNY, KRW, BRL, PHP, THB, MXN, IDR
    var symbol: String {
        switch self {
        case .EUR: return "€"
        case .GBP: return "£"
        case .VND: return "₫"
        case .JPY, .CNY: return "¥"
        case .INR: return "₹"
        case .KRW: return "₩"
        case .CHF: return "Fr"
        case .BRL: return "R$"
        case .PHP: return "₱"
        case .THB: return "฿"
        case .IDR: return "Rp"
        default: return "$"
        }
    }
    var scale: Int { [.VND,.JPY,.KRW].contains(self) ? 1 : 100 }
    static var local: Self { Self(rawValue: Locale.current.currency?.identifier ?? "") ?? .USD }
    static let limit = 999_999_999_999
    func parse(_ string: String, locale: Locale = .current) -> Int? {
        var s = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.count < 32 else { return nil }
        for space in ["\u{202F}", "\u{A0}"] { s = s.replacingOccurrences(of: space, with: " ") }
        let decimal = locale.decimalSeparator ?? "."
        let group = locale.groupingSeparator ?? ","
        let parts = s.components(separatedBy: decimal)
        guard parts.count <= 2 else { return nil }
        var whole = parts[0]
        let fraction = parts.count == 2 ? parts[1] : ""
        func digits(_ t: String) -> Bool { !t.isEmpty && t.allSatisfy { $0.isASCII && $0.isNumber } }
        if parts.count == 2 && (!digits(fraction) || scale == 1 || fraction.count > 2) { return nil }
        if whole.isEmpty { whole = "0" }
        let separator = whole.contains(" ") ? " " : group
        let groups = whole.components(separatedBy: separator)
        guard groups.allSatisfy(digits) else { return nil }
        if groups.count > 1 {
            let indian = locale.region?.identifier == "IN" && groups.count > 2
            guard groups[0].count <= (indian ? 2 : 3), groups.last?.count == 3,
                  groups.dropFirst().dropLast().allSatisfy({ $0.count == (indian ? 2 : 3) }) else { return nil }
        }
        guard let n = Int(groups.joined()), n <= Self.limit / scale else { return nil }
        let result = n * scale + (Int(fraction) ?? 0) * (fraction.count == 1 ? 10 : 1)
        return result <= Self.limit ? result : nil
    }
    func raw(_ value: Int, csv: Bool = false, locale: Locale = .current) -> String {
        let trailing = scale == 1 || (value % scale == 0 && !csv) ? "" :
            (csv ? "." : locale.decimalSeparator ?? ".") + String(format: "%02d", abs(value%scale))
        return String(value / scale) + trailing
    }
    func money(_ value: Int) -> String {
        let n = abs(value)
        let whole = (n/scale).formatted(.number.locale(Locale(identifier:"en_US")))
        return (value < 0 ? "−" : "") + symbol + whole + (n%scale == 0 ? "" : String(format: ".%02d", n%scale))
    }
    func short(_ value: Int, tiny: Bool = false) -> String {
        let n = value / scale
        if n < 1000 {
            if value > 0 && n == 0 && tiny { return "<" + symbol + "1" }
            return tiny ? symbol + String(n) : money(value)
        }
        for (d, suffix) in [(1_000_000_000,"B"), (1_000_000,"M"), (1000,"K")] where n >= d {
            let tenths = n * 10 / d
            return symbol + String(n/d) + (!tiny && n/d < 100 && tenths%10 > 0 ? ".\(tenths%10)" : "") + suffix
        }
        return money(value)
    }
}

struct Pocket: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var allocation: Int
    var spent = 0
    var balance: Int { allocation - spent }
    var fraction: Double { allocation > 0 ? Double(balance) / Double(allocation) : 0 }
}
struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    let day: Int
    let from: UUID
    let to: UUID?
    let amount: Int
}
struct Budget: Codable, Equatable {
    var unit: UnitOfCash
    var income: Int
    var pockets: [Pocket]
    var entries = [Entry]()
    var allocated: Int { pockets.reduce(0) { $0 + $1.allocation } }
    var remaining: Int { pockets.reduce(0) { $0 + $1.balance } }
    var lowest: Pocket? {
        pockets.min { a,b in a.fraction == b.fraction ? a.balance < b.balance : a.fraction < b.fraction }
    }
    func pocket(_ id: UUID?) -> Pocket? { pockets.first { $0.id == id } }
    func daily(_ days: Int) -> Int { remaining / max(1,days) }
    mutating func record(_ e: Entry) -> String? {
        guard let i = pockets.firstIndex(where: {$0.id == e.from}), e.amount > 0, (1...31).contains(e.day) else { return "Choose an envelope and enter a positive amount." }
        guard e.amount <= pockets[i].balance else { return "Only \(unit.money(pockets[i].balance)) left in \(pockets[i].name)." }
        if let to = e.to {
            guard let j = pockets.firstIndex(where: {$0.id == to}), i != j else { return "Pick two different envelopes." }
            pockets[i].allocation -= e.amount
            pockets[j].allocation += e.amount
        } else {
            pockets[i].spent += e.amount
        }
        entries.append(e)
        return nil
    }
    mutating func undo() -> String? {
        guard let e = entries.last, let i = pockets.firstIndex(where: {$0.id == e.from}) else { return "No entry to undo." }
        if let to = e.to {
            guard let j = pockets.firstIndex(where: {$0.id == to}), pockets[j].balance >= e.amount else { return "Restore the destination budget in Plan before undoing this move." }
            pockets[i].allocation += e.amount
            pockets[j].allocation -= e.amount
        } else {
            pockets[i].spent -= e.amount
        }
        entries.removeLast()
        return nil
    }
    func csv(_ month: Month) -> String {
        func quoted(_ name: String) -> String {
            let safe = "=+-@".contains(name.first ?? " ") ? "'" + name : name
            return "\"" + safe.replacingOccurrences(of:"\"", with:"\"\"") + "\""
        }
        func number(_ v: Int) -> String { unit.raw(v, csv:true) }
        let prefix = "," + unit.rawValue + ","
        var lines = ["Date,Currency,Type,Envelope,Destination,Amount,Allocated,Spent,Remaining",
                     month.key + prefix + "Income,,," + number(income) + ",,,",
                     month.key + prefix + "Unassigned,,," + number(income-allocated) + ",,,"]
        for p in pockets {
            lines.append([month.key, unit.rawValue, "Summary", quoted(p.name), "", "", number(p.allocation), number(p.spent), number(p.balance)].joined(separator:","))
        }
        for e in entries {
            let date = month.key + String(format:"-%02d",e.day)
            lines.append([date,unit.rawValue,e.to == nil ? "Spend" : "Move",quoted(pocket(e.from)?.name ?? ""),quoted(pocket(e.to)?.name ?? ""),number(e.amount),"","",""].joined(separator:","))
        }
        return lines.joined(separator:"\r\n") + "\r\n"
    }
}

struct PlanRow: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var amount = ""
}
struct Plan: Codable {
    var unit: UnitOfCash
    var income: String
    var rows: [PlanRow]
    init(_ old: Budget?) {
        let u = old?.unit ?? .local
        unit = u
        income = old.map { u.raw($0.income) } ?? ""
        rows = old?.pockets.map { PlanRow(id:$0.id,name:$0.name,amount:u.raw($0.allocation)) } ?? [PlanRow(),PlanRow(),PlanRow()]
    }
    var free: Int { (unit.parse(income) ?? 0) - rows.reduce(0) { $0 + (unit.parse($1.amount) ?? 0) } }
    func result(_ old: Budget?) throws -> Budget {
        guard let total = unit.parse(income), total > 0 else { throw InputError("Enter a positive monthly income.") }
        var pockets = [Pocket]()
        for row in rows {
            let name = row.name.trimmingCharacters(in:.whitespacesAndNewlines)
            if name.isEmpty && row.amount.isEmpty && old?.pocket(row.id) == nil { continue }
            guard !name.isEmpty, name.count <= 22, !name.contains(where: \.isNewline) else { throw InputError("Use a name from 1 to 22 characters.") }
            guard !pockets.contains(where: { $0.name.lowercased() == name.lowercased() }) else { throw InputError("Each envelope needs a different name.") }
            guard let amount = unit.parse(row.amount) else { throw InputError("Check the amount for \(name).") }
            let spent = old?.pocket(row.id)?.spent ?? 0
            guard amount >= spent else { throw InputError("\(name) has already spent \(unit.money(spent)).") }
            pockets.append(Pocket(id:row.id,name:name,allocation:amount,spent:spent))
        }
        let book = Budget(unit:unit,income:total,pockets:pockets,entries:old?.entries ?? [])
        guard book.allocated > 0 else { throw InputError("Put money in at least one named envelope.") }
        guard book.allocated <= total else { throw InputError("Reduce allocations by \(unit.money(book.allocated-total)).") }
        guard book.entries.allSatisfy({book.pocket($0.from) != nil && ($0.to == nil || book.pocket($0.to) != nil)}) else { throw InputError("Keep envelopes with activity.") }
        return book
    }
}
struct InputError: Error {
    var message: String
    init(_ message:String) { self.message = message }
}

struct Ticket: Codable {
    var source: UUID
    var destination: UUID?
    var amount = ""
}
struct Ledger: Codable {
    var months = [String:Budget]()
    var plans = [String:Plan]()
    var tickets = [String:Ticket]()
    static func decode(_ data: Data?) throws -> Ledger {
        guard let data else { return Ledger() }
        return try JSONDecoder().decode(Ledger.self,from:data)
    }
    static var example: Ledger {
        var budget = Budget(unit:.USD,income:120000,pockets:[
            Pocket(name:"Food",allocation:60000), Pocket(name:"Fun",allocation:24000), Pocket(name:"Transport",allocation:36000)])
        let ids = budget.pockets.map(\.id)
        for (day,i,amount) in [(1,0,12500),(3,2,9500),(6,1,14700),(9,0,7800),(10,1,3500),(11,2,2500),(12,0,3200)] {
            _ = budget.record(Entry(day:day, from:ids[i], to:nil, amount:amount))
        }
        return Ledger(months:["2026-06":budget])
    }
}

@MainActor
final class CashStore: ObservableObject {
    static let shared = CashStore()
    static let file = "cash-envelopes.json"
    @Published var ledger = Ledger() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var today = Today(Date())
    private var loading = false
    private var writing = false
    private var dirty = false
    private var dayChange: AnyCancellable?
    init(example: Bool = false) {
        if example {
            today = Today(ISO8601DateFormatter().date(from:"2026-06-12T12:00:00Z")!, zone:TimeZone(secondsFromGMT:0)!)
            ledger = .example
        } else {
            dayChange = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink { [weak self] _ in self?.today = Today(Date()) }
        }
    }
    func load() async {
        today = Today(Date())
        guard !loading, !ready else { return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            ledger = try Ledger.decode(try await DM.dataGet(Self.file))
            ready = true
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(ledger)
                    try await DM.dataSet(Self.file, data)
                    unsaved = false
                } catch { unsaved = true }
            }
            writing = false
        }
    }
}

