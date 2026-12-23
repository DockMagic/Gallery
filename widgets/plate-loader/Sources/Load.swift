import Foundation
import Combine
import DockMagicKit

// All masses in hundredths. One matched pair adds a multiple of 250.
func mass(_ x:Int) -> String {
    let r = x % 100
    return String(x/100) + (r == 0 ? "" : r % 10 == 0 ? ".\(r/10)" : String(format:".%02d",r))
}

struct Plan: Equatable {
    let total:Int
    let plates:[Int]
    let lower:Bool
    var summary:String {
        var counts = [Int:Int]()
        for p in plates { counts[p,default:0] += 1 }
        return plates.isEmpty ? "Bar only" : counts.keys.sorted(by: >).map { p in
            let count = counts[p,default:0]
            return count == 1 ? mass(p) : "\(count)×\(mass(p))"
        }.joined(separator:" + ")
    }
}

struct Rack: Codable, Equatable {
    static let metric = [2500,2000,1500,1000,500,250,125]
    static let imperial = [4500,3500,2500,1000,500,250]
    static let bars = [20,15,10,45]
    var bar = 20
    var target = ""
    var kg = Set(metric)
    var lb = Set(imperial)
    var sound = true
    var unit:String { bar == 45 ? "lb" : "kg" }
    var choices:[Int] { bar == 45 ? Self.imperial : Self.metric }
    var selected:Set<Int> {
        get { bar == 45 ? lb : kg }
        set { if bar == 45 { lb = newValue } else { kg = newValue } }
    }
    var value:Int? {
        guard target.utf8.count <= 32 else { return nil }
        let s = target.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        let parts = s.components(separatedBy:".")
        guard parts.count <= 2, parts.allSatisfy({$0.allSatisfy({$0.isASCII && $0.isNumber})}),
              let whole = Int(parts[0]), whole < 1000 else { return nil }
        let fraction = parts.count == 2 ? parts[1] : ""
        guard fraction.count <= 2 else { return nil }
        let n = whole*100 + (Int((fraction+"00").prefix(2)) ?? 0)
        return n > 0 ? n : nil
    }
    mutating func nudge(_ up:Bool) {
        let base = bar*100
        let step = bar == 45 ? 500 : 250
        let start = value ?? (base-step)
        target = mass(max(base,min(99999,start + (up ? step : -step))))
    }
    func plan(_ percent:Int = 100) -> Plan? {
        guard let value, (1...100).contains(percent), Self.bars.contains(bar) else { return nil }
        let goal = value*percent
        let base = bar*100
        guard goal >= base*100 else { return nil }
        let limit = (goal/100-base)/250
        let coins = choices.filter(selected.contains).map{$0/125}
        var possible = Array(repeating:false,count:limit+1)
        possible[0] = true
        for i in 0...limit {
            possible[i] = i == 0 || coins.contains { $0 <= i && possible[i-$0] }
        }
        let best = possible.lastIndex(of:true) ?? 0
        var rest = best, list = [Int]()
        while rest > 0, let next = coins.first(where:{$0 <= rest && possible[rest-$0]}) {
            list.append(next*125)
            rest -= next
        }
        let total = base + best*250
        return Plan(total:total,plates:list,lower:total*100 < goal)
    }
    enum Issue:Error { case unknown }
    func save() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String?) throws -> Rack {
        guard let raw else { return Rack() }
        let data = Data(raw.utf8)
        guard var fields = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              fields["target"] != nil else { throw Issue.unknown }
        if let n = fields["target"] as? NSNumber { fields["target"] = n.stringValue }
        let defaults = try JSONSerialization.jsonObject(with:JSONEncoder().encode(Rack())) as? [String:Any] ?? [:]
        fields.merge(defaults) { old,_ in old }
        let r = try JSONDecoder().decode(Rack.self,from:JSONSerialization.data(withJSONObject:fields))
        guard bars.contains(r.bar), r.target.utf8.count <= 64 else { throw Issue.unknown }
        return r
    }
}

final class RackStore: ObservableObject {
    static let shared = RackStore()
    @Published var rack = Rack()
    @Published var phase = "Loading"
    private var writing = false
    private let key = "plate-loader.settings"
    init() { Task { await load() } }
    @MainActor func load() async {
        phase = "Loading"
        do {
            rack = try Rack.read(try await DM.storageGet(key))
            phase = ""
        } catch { phase = "Retry" }
    }
    @MainActor func update(_ next:Rack) {
        guard phase.isEmpty || phase == "Unsaved" else { return }
        rack = next
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            repeat {
                let snapshot = rack
                do {
                    try await DM.storageSet(key,try snapshot.save())
                    phase = ""
                } catch { phase = "Unsaved"; break }
                if rack == snapshot { break }
            } while true
        }
    }
    func display(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> (Rack,String) {
        guard preview else { return (rack,phase) }
        if state == .loading { return (Rack(),"Loading") }
        if state == .failed { return (Rack(),"Retry") }
        if state == .empty { return (Rack(),"") }
        return (example == "Pounds" ? Rack(bar:45,target:"228") : Rack(target:"105"),"")
    }
}
