import Foundation
import Combine
import DockMagicKit

struct Report: Identifiable {
    let id:String
    let date:Date
    let energy, speed, altitude, lat, lon:Double?
    static let missing = "not reported"
    static func formatter(_ format:String, local:Bool = false)->DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = local ? .current : TimeZone(secondsFromGMT:0)
        f.dateFormat = format
        return f
    }
    static func parse(_ raw:String)throws -> [Report] {
        struct Feed:Decodable { let fields:[String]?, data:[[String?]]?, count:String? }
        let feed = try JSONDecoder().decode(Feed.self,from:Data(raw.utf8))
        if feed.count == "0", feed.data?.isEmpty != false {return []}
        guard let fields = feed.fields, fields.contains("date"), let rows = feed.data else {throw URLError(.badServerResponse)}
        let f = formatter("yyyy-MM-dd HH:mm:ss")
        var seen = Set<String>()
        var result = [Report]()
        for row in rows {
            func value(_ key:String)->String? {
                guard let i = fields.firstIndex(of:key),i < row.count else{return nil}
                return row[i]
            }
            func number(_ key:String, _ max:Double = 1e15)->Double? {
                guard let s = value(key), let n = Double(s), n.isFinite,n >= 0,n <= max else{return nil}
                return n
            }
            func coord(_ key:String,_ limit:Double,_ pos:String,_ neg:String)->Double? {
                guard let x = number(key,limit),let d = value(key+"-dir") else{return nil}
                return d == pos ? x : d == neg ? -x : nil
            }
            guard let stamp = value("date"),stamp.count == 19,let date = f.date(from:stamp),
                  f.string(from:date) == stamp, seen.insert(stamp).inserted else{continue}
            result.append(Report(id:stamp,date:date,energy:number("impact-e"),speed:number("vel"),altitude:number("alt"),lat:coord("lat",90,"N","S"),lon:coord("lon",180,"E","W")))
        }
        if result.isEmpty && !rows.isEmpty {throw URLError(.cannotParseResponse)}
        return Array(result.sorted{$0.date > $1.date}.prefix(20))
    }
    static func show(_ n:Double?,_ unit:String)->String {
        guard let n,n.isFinite,n >= 0 else{return missing}
        if n >= 100000 {return String(format:"%.2g",n)+" "+unit}
        if n > 0 && n < 0.001 {return "<0.001 "+unit}
        return n.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...(n < 0.1 ? 3 : 2))))+" "+unit
    }
    var stoneSeed:Int { Int(date.timeIntervalSince1970.truncatingRemainder(dividingBy:10007)) }
    var impact:String {Self.show(energy,"kt")}
    func days(_ now:Date, calendar:Calendar = Calendar(identifier:.gregorian))->Int {
        max(0,calendar.dateComponents([.day],from:calendar.startOfDay(for:date),to:calendar.startOfDay(for:now)).day ?? 0)
    }
    func ratio(_ peak:Double)->Double {
        peak > 0 ? min(1,(energy ?? 0)/peak) : 0
    }
}
struct Archive:Codable {
    let raw:String
    let saved:Date?
    var reports:[Report] { (try? Report.parse(raw)) ?? [] }
    func encode()->String? {
        guard let data = try? JSONEncoder().encode(self) else{return nil}
        return String(data:data,encoding:.utf8)
    }
    static func read(_ text:String)->Archive? {
        let item = (try? JSONDecoder().decode(Self.self,from:Data(text.utf8))) ?? Archive(raw:text,saved:nil)
        return item.reports.isEmpty ? nil : item
    }
}
struct Cabinet {
    var list:[Report] = []
    var status = "Loading"
    var saved:Date?
    var peak:Double {list.compactMap(\.energy).max() ?? 0}
    func sorted(_ energy:Bool)->[Report] {
        energy ? list.sorted{($0.energy ?? -1) > ($1.energy ?? -1)} : list
    }
    func arrival(_ next:[Report])->Bool {
        guard let last = list.last else{return false}
        return next.contains{item in item.date > last.date && !list.contains{$0.id == item.id}}
    }
    static func preview(_ state:PreviewState?)->Self {
        switch state {
        case .empty:return Self(status:"No reports")
        case .failed:return Self(status:"Offline")
        case .loading:return Self()
        default:break
        }
        let raw = #"{"fields":["date","impact-e","vel","alt","lat","lat-dir","lon","lon-dir"],"data":[["2026-10-04 03:14:45","0.18","13.8","26.9","41.8","S","173.1","W"],["2026-09-15 11:26:13","0.079",null,"37","37.6","S","161.6","W"],["2026-09-11 10:18:03","0.2",null,"70","0.2","S","129.6","W"],["2026-09-11 01:12:11","0.67","20.7","38","54.4","N","100.1","W"],["2026-09-10 05:22:22","0.33","19.3","11","19","S","28","E"]]}"#
        return Self(list:(try? Report.parse(raw)) ?? [],status:"")
    }
}
@MainActor final class Ledger:ObservableObject {
    static let shared = Ledger()
    @Published var cabinet = Cabinet()
    @Published var flash = UUID()
    @Published var busy = false
    @Published var now = Date()
    private var started = false
    private var bag = Set<AnyCancellable>()
    init(){
        for name in [Notification.Name.NSCalendarDayChanged,Notification.Name.NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main).sink{[weak self] _ in self?.now = Date()}.store(in:&bag)
        }
    }
    func load() async {
        guard !busy else{return}
        busy = true
        defer {busy = false}
        if !started {
            started = true
            if let s = try? await DM.storageGet("reports"),let archive = Archive.read(s){
                cabinet = Cabinet(list:archive.reports,status:"Saved",saved:archive.saved)
            }
        }
        do {
            let r = try await DM.http("https://ssd-api.jpl.nasa.gov/fireball.api?limit=20")
            guard r.status == 200,!r.truncated else{throw URLError(.badServerResponse)}
            let events = try Report.parse(r.text)
            guard !events.isEmpty else{cabinet.status = "No reports";return}
            let fresh = cabinet.arrival(events)
            now = Date()
            cabinet = Cabinet(list:events,status:"",saved:now)
            if fresh {flash = UUID()}
            if let s = Archive(raw:r.text,saved:now).encode(){
                do {try await DM.storageSet("reports",s)} catch {cabinet.status = "Unsaved"}
            }
        } catch {
            switch error {
            case DMError.offline:cabinet.status = "Offline"
            case DMError.permissionDenied:cabinet.status = "Access denied"
            default:cabinet.status = "Unavailable"
            }
            DM.retryRefresh("fireball-log")
        }
    }
}
