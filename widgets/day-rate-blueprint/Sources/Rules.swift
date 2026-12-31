import Foundation
import Combine
import DockMagicKit

struct Estimate {
    let take, costs, tax, days, hours, working: Double
    var total: Double { take + costs + tax }
    var day: Double { total / days }
    var hour: Double { day / hours }
    var split: [Double] { [take, tax, costs].map { $0 / total } }
}

func amount(_ n: Double) -> String {
    n.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0)))
}

struct Plans: Codable, Equatable {
    var inputs = [String:String]()
    var second = false
    static let labels = ["Yearly take-home", "Business costs / yr", "Tax + contributions %", "Weeks off", "Sick days", "Hours / day", "Billable share %"]
    static let limits = [0.01...1e15, 0...1e15, 0...99.99, 0...51.99, 0...259.99, 0.01...24, 0.01...100]
    subscript(_ b:Bool,_ i:Int) -> String {
        get { inputs[(b ? "B":"A")+String(i)] ?? "" }
        set { inputs[(b ? "B":"A")+String(i)] = newValue }
    }
    func blank(_ b:Bool) -> Bool { (0..<7).allSatisfy { self[b,$0].isEmpty } }
    static func parse(_ raw:String, decimal:String = Locale.current.decimalSeparator ?? ".") -> Double? {
        var s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        if decimal == "," && (s.contains(",") || s.wholeMatch(of: #/[0-9]{1,3}(\.[0-9]{3})+/#) != nil) {
            s = s.replacingOccurrences(of:".",with:"#").replacingOccurrences(of:",",with:".").replacingOccurrences(of:"#",with:",")
        }
        guard s.wholeMatch(of: #/([0-9]+|[0-9]{1,3}(,[0-9]{3})+)(\.[0-9]{1,2})?/#) != nil else { return nil }
        return Double(s.replacingOccurrences(of:",",with:""))
    }
    func value(_ b:Bool,_ i:Int) -> Double? {
        guard let v = Self.parse(self[b,i]), Self.limits[i].contains(v) else { return nil }
        return v
    }
    func estimate(_ b:Bool) -> Estimate? {
        let x = (0..<7).compactMap { value(b,$0) }
        guard x.count == 7 else { return nil }
        let days = ((5200 - (x[3]*100).rounded())*5 - (x[4]*100).rounded()) * x[6] / 10000
        guard days > 0 else { return nil }
        return Estimate(take:x[0], costs:x[1], tax:x[0]*x[2]/(100-x[2]), days:days, hours:x[5], working:days*100/x[6])
    }
    func issue(_ b:Bool) -> String {
        for i in 0..<7 where !self[b,i].isEmpty && value(b,i) == nil {
            return ["Target > 0, up to 10¹⁵","Costs 0 to 10¹⁵","Tax 0–99.99%","Weeks 0–51.99","Sick days 0–259.99","Hours 0.01–24","Share 0.01–100%"][i]
        }
        return (0..<7).contains { self[b,$0].isEmpty } ? "Fill in all fields" : "Reduce time off"
    }
    static func read(_ raw:String) throws -> Plans {
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        if let old = try? decoder.decode([String:String].self,from:data), old.keys.allSatisfy({ $0.first == "A" || $0.first == "B" }) { return Plans(inputs:old) }
        return try decoder.decode(Plans.self,from:data)
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static var example: Plans {
        var p = Plans()
        for (i,s) in ["72000","12000","25","4","5","8","75"].enumerated() { p[false,i]=s; p[true,i]=s }
        p[true,6]="60"
        return p
    }
}

final class PlanStore: ObservableObject {
    static let shared = PlanStore()
    @Published var plans = Plans()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var writing = false
    private let key = "rate-blueprint"
    init() { load() }
    func load() {
        failed = false
        Task { @MainActor in
            do {
                if let s = try await DM.storageGet(key) { plans = try Plans.read(s) }
                ready = true
            } catch { failed = true }
        }
    }
    func update(_ p: Plans) {
        guard ready else { return }
        plans = p
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while true {
                let snapshot = plans
                do { try await DM.storageSet(key, snapshot.encoded()); unsaved = false }
                catch { unsaved = true }
                if snapshot == plans { break }
            }
        }
    }
}

extension Estimate {
    var year: [Double] { [days, max(0, working-days), max(0,260-working)] }
    func difference(from a:Estimate) -> (day:Double,hour:Double,days:Double) {
        // Match the visible whole-unit rate columns.
        (day.rounded(.toNearestOrEven)-a.day.rounded(.toNearestOrEven),
         hour.rounded(.toNearestOrEven)-a.hour.rounded(.toNearestOrEven), (days-a.days))
    }
}

extension Plans {
    func ceiling(_ b:Bool,_ i:Int) -> Double {
        if i == 1 { return max(1, (value(b,0) ?? 50000).rounded(.up), (value(b,1) ?? 0).rounded(.up)) }
        return i == 2 ? 99 : 100
    }
    func dragged(_ b:Bool,_ i:Int,_ fraction:Double, frozen:Double? = nil) -> String {
        let f = fraction.isFinite ? min(1,max(0,fraction)) : 0
        return String(Int(max(i == 6 ? 1 : 0,(f * (frozen ?? ceiling(b,i))).rounded())))
    }
}
