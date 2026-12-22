import DockMagicKit
import SwiftUI
import Combine

struct JuiceGlass: DockWidget {
    let id = "juice-glass"
    let name = "Juice Glass"
    let symbol = "cup.and.saucer.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 60 }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 360, height: 414)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.loading,.empty,.failed] }
    var previewExamples: [String] { ["Charging", "Low", "Full"] }
    func tile(_ c: TileContext) -> some View { JuiceTile(c:c) }
    func popup(_ c: PopupContext) -> some View { JuicePopup(c:c) }
}

enum Flavour: String, Codable, CaseIterable {
    case mango = "Mango", berry = "Berry", melon = "Melon", grape = "Grape"
    var pair: [Color] {
        switch self {
        case .mango: return [Color(hex:0xffe455),Color(hex:0xff621a)]
        case .berry: return [Color(hex:0xff91ad),Color(hex:0xed164a)]
        case .melon: return [Color(hex:0x79ffe0),Color(hex:0x009b86)]
        case .grape: return [Color(hex:0xe7abff),Color(hex:0x863bee)]
        }
    }
}
extension Color {
    init(hex:Int) { self.init(red:Double(hex>>16)/255,green:Double(hex>>8&255)/255,blue:Double(hex&255)/255) }
}
let ink = Color(hex:0x241932)
let cream = Color(hex:0xfff3dc)
struct PointSample: Codable {
    var date: Date
    var level: Int
}
struct Journal: Codable {
    var points = [PointSample]()
    var flavour = Flavour.mango
    var reminder = 0
    var warned = false
    static func level(_ raw:Double?) -> Int? {
        guard let raw, (0...100).contains(raw) else { return nil }
        return Int(raw.rounded())
    }
    mutating func trim(_ now:Date) {
        let midnight = Calendar.current.startOfDay(for:now)
        points.removeAll { !($0.date >= midnight && $0.date <= now) || !(0...100).contains($0.level) }
    }
    static func restore(_ text:String, at now:Date) -> Journal {
        guard var j = try? JSONDecoder().decode(Journal.self,from:Data(text.utf8)) else { return Journal() }
        j.trim(now)
        j.points.sort { $0.date < $1.date }
        if ![5,10,15,20,25,30].contains(j.reminder) {
            j.reminder = 0
            j.warned = false
        }
        return j
    }
    mutating func record(_ value:Int, at now:Date, plugged:Bool?) -> Bool {
        guard (0...100).contains(value) else { return false }
        trim(now)
        if let last = points.last, Calendar.current.isDate(last.date,equalTo:now,toGranularity:.minute) {
            points.removeLast()
        }
        points.append(PointSample(date:now,level:value))
        if value > reminder || plugged == true || reminder == 0 { warned = false; return false }
        guard plugged == false, !warned else { return false }
        warned = true
        return true
    }
}
struct Reading {
    var journal = Journal()
    var level:Int?
    var plugged:Bool?
    var charging = false
    var message:String? = "Checking battery"
    var alertError = false
    var colours:[Color] { (level ?? 101) <= 20 ? [Color(hex:0xf3ff58),Color(hex:0x93cd00)] : journal.flavour.pair }
    var status:String {
        if let message { return message }
        if charging { return "Plugged in · Charging" }
        guard let plugged else { return "Power source unknown" }
        return plugged ? "Plugged in" : "On battery"
    }
    static func sample(_ state:PreviewState?, _ example:String?) -> Reading {
        if state == .loading { return Reading() }
        if state == .empty { return Reading(message:"No battery detected") }
        if state == .failed { return Reading(message:"Battery unavailable") }
        var r = Reading(level:68,plugged:false,message:nil)
        if example == "Charging" { r.charging = true; r.plugged = true }
        if example == "Low" { r.level = 8 }
        if example == "Full" { r.level = 100; r.plugged = true }
        let end = Calendar.current.startOfDay(for:Date()).addingTimeInterval(16*3600)
        for i in 0...60 {
            let v = i < 34 ? 93-i : (i < 48 ? 59+(i-34)*2 : 87-(i-48)*2)
            let n = Double(i)/60
            let blend = pow(n,5)
            let y = Double(v)*(1-blend)+Double(r.level ?? 68)*blend
            r.journal.points.append(PointSample(date:end.addingTimeInterval(Double(i-60)*480),level:Int(y.rounded())))
        }
        return r
    }
}
@MainActor final class Meter: ObservableObject {
    static let shared = Meter()
    @Published var reading = Reading()
    @Published var ready = false
    private var busy = false
    private var saves: Task<Void,Never>?
    private var ticks: AnyCancellable?
    private init() {
        ticks = DM.refreshes
            .receive(on:RunLoop.main)
            .filter { $0 == "juice-glass" }
            .sink { [weak self] _ in
                Task { @MainActor in await self?.refresh() }
            }
    }
    func loadIfNeeded() async {
        if !ready { await refresh() }
    }
    func save() {
        guard ready, let bytes = try? JSONEncoder().encode(reading.journal) else { return }
        let prior = saves
        saves = Task {
            await prior?.value
            try? await DM.storageSet("juice",String(decoding:bytes,as:UTF8.self))
        }
    }
    func refresh() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if !ready {
            if let text = try? await DM.storageGet("juice") {
                reading.journal = Journal.restore(text,at:Date())
            }
            ready = true
        }
        do {
            let m = try await DM.systemMetrics()
            // Publish one coherent snapshot, even if the popup changed during the await.
            var next = reading
            next.level = Journal.level(m.batteryPercent)
            next.charging = m.isCharging == true
            next.plugged = next.charging ? true : m.isPluggedIn
            next.message = next.level == nil ? "No battery detected" : nil
            let now = Date()
            var notify = false
            if let level = next.level {
                notify = next.journal.record(level,at:now,plugged:next.plugged)
            } else {
                next.journal.trim(now)
            }
            reading = next
            save()
            if let level = next.level {
                if notify {
                    do { try await DM.notify(title:"Juice Glass",body:"Battery at \(level)%. Time to plug in.",sound:false) }
                    catch {
                        reading.alertError = true
                        reading.journal.reminder = 0
                        reading.journal.warned = false
                        save()
                    }
                }
            }
        } catch {
            var next = Reading(journal:reading.journal,message:"Battery unavailable")
            next.journal.trim(Date())
            reading = next
        }
    }
}
