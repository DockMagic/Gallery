import Foundation
import SwiftUI
import DockMagicKit

struct Manifest: Codable {
    static let units = ["MB","GB","TB","MiB","GiB","TiB"]
    var size = "", speed = "", efficiency = "80", unit = "GB", rate = "Mbps"
    var deadline: Date?
    var start: Date?
    var alert: Bool?
    var localeID: String? = Locale.current.identifier

    static func read(_ raw:String, _ locale:Locale = .current) -> Double? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        let sep = locale.decimalSeparator ?? "."
        let group = locale.groupingSeparator ?? ","
        let parts = s.components(separatedBy:sep)
        guard parts.count <= 2, let whole = parts.first else {return nil}
        let chunks = whole.components(separatedBy:group)
        if chunks.count > 1 {
            guard (1...3).contains(chunks.first?.count ?? 0), chunks.dropFirst().allSatisfy({$0.count == 3}) else {return nil}
        }
        let digits = chunks.joined()
        let fraction = parts.count == 2 ? parts[1] : ""
        guard (digits+fraction).allSatisfy({"0123456789".contains($0)}),
              let n = Double(digits+"."+fraction), n.isFinite, n > 0 else {return nil}
        return n
    }
    func number(_ s:String)->Double? {Self.read(s, Locale(identifier:localeID ?? Locale.current.identifier))}
    func seconds(_ mbps:Double? = nil)->Double? {
        guard let i = Self.units.firstIndex(of:unit), let amount = number(size),
              let e = number(efficiency), e <= 100 else {return nil}
        let link: Double
        if let mbps {link = mbps}
        else {
            guard let r = number(speed), ["Mbps","Gbps"].contains(rate) else {return nil}
            link = r * (rate == "Gbps" ? 1000 : 1)
        }
        let bits = amount * pow(i >= 3 ? 1024.0 : 1000.0, Double(2+i%3)) * 8
        let t = bits / (link * 1e6 * (e/100))
        guard link.isFinite, t.isFinite, t > 0, t <= 3153600000 else {return nil}
        return t
    }
    var issue:String? {
        if size.isEmpty {return "Enter a backup size"}
        if number(size) == nil {return "Use a positive size"}
        if !(number(efficiency).map{$0 <= 100} ?? false) {return "Efficiency must be over 0 and up to 100%"}
        if speed.isEmpty {return "Enter your link speed"}
        if number(speed) == nil {return "Use a positive speed"}
        return seconds() == nil ? "Outside range · maximum 100 years" : nil
    }
    var duration:Double {ceil(seconds() ?? 0)}
    var end:Date? {start?.addingTimeInterval(duration)}
    func latest(_ link:Double? = nil)->Date? {
        guard let t = seconds(link) else {return nil}
        return deadline?.addingTimeInterval(-ceil(t))
    }
    func progress(_ now:Date)->Double {
        guard let start, duration > 0 else {return 0}
        return min(1,max(0,now.timeIntervalSince(start)/duration))
    }
    static func label(_ t:Double, short:Bool = false)->String {
        guard t.isFinite, t > 0, t <= 3153600000 else {return "—"}
        let n = Int(ceil(t))
        if short && n >= 3600 && n < 6000 && n % 3600 != 0 {return String((n+30)/60)+"m"}
        for (base,s,lower,u) in [(31536000,"y",86400,"d"),(86400,"d",3600,"h"),(3600,"h",60,"m"),(60,"m",1,"s"),(1,"s",1,"")] {
            if n < base {continue}
            if short {return "\(Int((Double(n)/Double(base)).rounded()))\(s)"}
            let rounded = (n+lower/2)/lower*lower
            let extra = rounded%base/lower
            return "\(rounded/base)\(s)" + (extra > 0 ? " \(extra)\(u)" : "")
        }
        return "—"
    }
    static func restore(_ raw:String)throws -> Self {
        let data = Data(raw.utf8)
        guard var dict = try JSONSerialization.jsonObject(with:data) as? [String:Any] else {throw CocoaError(.coderReadCorrupt)}
        for (key,value) in ["size":"","speed":"","efficiency":"80","unit":"GB","rate":"Mbps"] {
            if let num = dict[key] as? NSNumber {dict[key] = num.stringValue}
            if dict[key] == nil {dict[key] = value}
        }
        var result = try JSONDecoder().decode(Self.self,from:JSONSerialization.data(withJSONObject:dict))
        guard units.contains(result.unit), ["Mbps","Gbps"].contains(result.rate),
              [result.start,result.deadline].compactMap({$0}).allSatisfy({abs($0.timeIntervalSince1970)<1e11}) else {throw CocoaError(.coderReadCorrupt)}
        if result.duration == 0 {result.start = nil}
        return result
    }
    static func example(_ state:PreviewState?, running:Bool,finished:Bool = false)->Self {
        if state == .empty || state == .loading || state == .failed {return Self()}
        return Self(size:"240",speed:"500",deadline:Date().addingTimeInterval(10800),start:finished ? Date().addingTimeInterval(-4800) : running ? Date().addingTimeInterval(-1980) : nil,alert:running)
    }
}

@MainActor final class Depot:ObservableObject {
    static let shared = Depot()
    @Published var plan = Manifest()
    @Published var loading = true; @Published var failed = false; @Published var unsaved = false; @Published var busy = false
    @Published var warning = ""
    private var saving = false
    private var revision = 0
    init(){Task {await load()}}
    func load() async {
        loading = true
        do {
            if let raw = try await DM.storageGet("manifest") {plan = try Manifest.restore(raw)}
            failed = false
        } catch {failed = true}
        loading = false
    }
    func save(){
        revision += 1
        guard !saving else {return}
        saving = true
        Task {
            repeat {
                let current = revision
                do {
                    let data = try JSONEncoder().encode(plan)
                    guard data.count < 490000 else {throw CocoaError(.fileWriteOutOfSpace)}
                    try await DM.storageSet("manifest",String(decoding:data,as:UTF8.self))
                    unsaved = false
                } catch {unsaved = true}
                if revision == current {break}
            } while true
            saving = false
        }
    }
    func toggle(){
        guard !busy else {return}
        busy = true
        warning = ""
        let stop = plan.start != nil
        plan.start = stop ? nil : Date()
        let cancel = plan.alert == true
        plan.alert = !stop && plan.duration <= 2592000
        save()
        Task {
            defer {busy = false}
            do {
                if stop {
                    if cancel {try await DM.cancelNotification(id:"haul")}
                } else if plan.alert == true, let end = plan.end {
                    try await DM.scheduleNotification(id:"haul",title:"Transfer Haul",body:"Estimated transfer time is up. Check your backup.",at:end)
                }
            } catch {
                warning = stop ? "Couldn’t cancel the previous alert" : "Alerts off · check notification permissions"
                plan.alert = false
                save()
            }
        }
    }
}
