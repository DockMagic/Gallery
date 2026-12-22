import Foundation
import Combine
import DockMagicKit

struct Ledger: Codable, Equatable {
    var pay = ""
    var monthly = false
    var start = 540
    var end = 1020
    var days = [true,true,true,true,true,false,false]
    var item = ""
    var price = ""
    var currency = ["USD","EUR","GBP","VND","JPY","CAD","AUD","INR"].contains(Locale.current.currency?.identifier ?? "") ? Locale.current.currency!.identifier : "USD"

    static func number(_ input: String) -> Double? {
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.last?.isNumber == true else { return nil }
        let parts = s.components(separatedBy: CharacterSet(charactersIn: ",."))
        guard parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy({ "0123456789".contains($0) }) }) else { return nil }
        let decimal = parts.count > 1 && parts.last!.count <= 2
        let groups = parts.dropLast(decimal ? 1 : 0)
        if groups.count > 1 {
            let sep = s.filter { $0 == "," || $0 == "." }
            guard groups.first!.count <= 3, groups.dropFirst().allSatisfy({$0.count == 3}),
                  Set(sep.prefix(groups.count-1)).count == 1,
                  !decimal || sep.first != sep.last else { return nil }
        }
        guard let n = Double(groups.joined() + (decimal ? "." + parts.last! : "")), n > 0, n < 1e12 else { return nil }
        return n
    }

    func money(_ n: Double, compact: Bool = false) -> String {
        var value = n
        var suffix = ""
        if compact {
            for unit in ["K","M","B","T"] where value >= 999.995 {
                value /= 1000
                suffix = unit
            }
        }
        let symbol = ["USD":"$","EUR":"€","GBP":"£","JPY":"¥","VND":"₫","CAD":"$","AUD":"$","INR":"₹"][currency] ?? "$"
        let whole = compact && value >= 100 || (suffix.isEmpty && ["JPY","VND"].contains(currency))
        return symbol + value.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(whole ? 0 : 2))) + suffix
    }

    func short(_ n:Double) -> String {
        var value = n
        var suffix = ""
        for unit in ["K","M","B","T"] where value >= 999.5 {
            value /= 1000
            suffix = unit
        }
        return String(money(0).prefix(1)) + String(Int(value.rounded())) + suffix
    }

    func minutes(_ weekday: Int, until t: Double) -> Double {
        let a = Double(start), b = Double(end)
        if a <= b { return days[weekday] ? max(0,min(t,b)-a) : 0 }
        return (days[weekday] ? max(0,t-a) : 0) + (days[(weekday+6)%7] ? min(t,b) : 0)
    }

    func tally(_ date: Date, zone: TimeZone = .current) -> Tally? {
        guard let amount = Self.number(pay), days.count == 7, days.contains(true), start != end else { return nil }
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let dc = cal.dateComponents([.day,.weekday,.hour,.minute,.second], from:date)
        let wd = (dc.weekday!+5)%7
        let t = Double(dc.hour!*60 + dc.minute!) + Double(dc.second!)/60
        let first = 1-dc.day!
        func shift(_ offset:Int) -> Double { minutes((wd+offset+70)%7, until:1440) }
        func rate(_ offset:Int, _ length:Int) -> Double {
            if !monthly { return amount }
            return amount * 60 / (offset..<(offset+length)).map(shift).reduce(0,+)
        }
        let hourly = rate(first,cal.range(of:.day,in:.month,for:date)!.count)
        var previous = hourly
        if monthly && -wd < first {
            let last = cal.date(byAdding:.day,value:first-1,to:date)!
            let length = cal.range(of:.day,in:.month,for:last)!.count
            previous = rate(first-length,length)
        }
        let elapsed = minutes(wd,until:t)
        let today = elapsed * hourly / 60
        var week = today
        for i in (-wd)..<0 { week += shift(i) * (i < first ? previous : hourly)/60 }
        let month = today + (first..<0).map(shift).reduce(0,+)*hourly/60
        let chunk = max(["JPY","VND"].contains(currency) ? 1.0 : 0.01, pow(10.0,ceil(log10(hourly/240))))
        return Tally(today:today,week:week,month:month,hourly:hourly,chunk:chunk,
                     active:minutes(wd,until:t+1)>elapsed)
    }
    func duration(_ hourly: Double) -> String {
        guard let cost = Self.number(price) else { return price.isEmpty ? "Enter a price to see the work time." : "Enter a positive price." }
        let minutes = max(1,ceil(cost * 60 / hourly - 1e-9))
        if minutes > 600000 { return "Over 10,000 work hours" }
        let h = Int(minutes)/60, m = Int(minutes)%60
        return [h>0 ? "\(h) hr" : "",m>0 ? "\(m) min" : ""].filter{!$0.isEmpty}.joined(separator:" ") + " of work"
    }
}
struct Tally {
    let today,week,month,hourly,chunk:Double
    let active:Bool
    var nuggets:Int { Int(floor(today/chunk + 1e-9)) }
}

final class Book: ObservableObject {
    static let shared = Book()
    @Published var ledger = Ledger() {
        didSet {
            guard ready, ledger != oldValue else { return }
            save()
        }
    }
    @Published var ready = false
    @Published var failed = false
    private var pending: Task<Void,Never>?
    private let key = "earnings-ledger-v1"
    init() { Task { await load() } }
    @MainActor func load() async {
        failed = false
        do {
            if let value = try await DM.storageGet(key) {
                let data = try JSONDecoder().decode(Ledger.self,from:Data(value.utf8))
                guard data.days.count == 7 else { failed = true; return }
                ledger = data
            }
            ready = true
        } catch { failed = true }
    }
    func save() {
        let prior = pending, snapshot = ledger
        pending = Task { @MainActor in
            await prior?.value
            do {
                let data = try JSONEncoder().encode(snapshot)
                try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                failed = false
            } catch { failed = true }
        }
    }
}
