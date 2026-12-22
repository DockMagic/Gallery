import DockMagicKit
import SwiftUI
import Combine

struct Place: Codable, Identifiable {
    let id: Int
    let name: String
    var admin1: String?
    var country: String?
    let latitude, longitude: Double
    var title: String { [name, admin1 == name ? nil : admin1, country].compactMap{$0}.joined(separator:", ") }
}
struct Places: Decodable { let results: [Place]? }
struct Forecast: Decodable {
    struct Daily: Decodable {
        let time: [String]
        let river_discharge: [Double?]
    }
    let daily: Daily
    let daily_units: [String:String]
    func values() throws -> [String:Double] {
        guard daily_units["river_discharge"] == "m³/s", daily.time.count == daily.river_discharge.count else { throw Bad.data }
        var result = [String:Double]()
        for (key,value) in zip(daily.time,daily.river_discharge) {
            if let value, value >= 0, value.isFinite { result[key] = value }
        }
        guard !result.isEmpty else { throw Bad.data }
        return result
    }
}
enum Bad: Error { case data }
func dayKey(_ date:Date) -> String {
    String(date.ISO8601Format().prefix(10))
}
func stamp(_ key:String) -> String {
    let m = Int(key.dropFirst(5).prefix(2)) ?? 0
    guard (1...12).contains(m) else { return "—" }
    return "\(key.suffix(2)) " + ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][m-1]
}
func number(_ n:Double?) -> String {
    guard let n else {return "—"}
    return n > 0 && n < 0.01 ? "<0.01" : String(format:"%.2f",n).replacingOccurrences(of:"\\.?0+$",with:"",options:.regularExpression)
}
struct Record: Codable {
    var query = ""
    var site: Place?
    var line = ""
    var readings = [String:Double]()
    var fetched: Date?
    var threshold: Double? {
        guard line.range(of:"^[0-9]{1,8}([.][0-9]{1,2})?$",options:.regularExpression) != nil,
              let d = Double(line), d > 0 else {return nil}
        return d
    }
    mutating func select(_ place:Place) {
        if site?.id != place.id {self = Record(site:place)}
        query = ""
    }
    var encoded:String { (try? String(decoding:JSONEncoder().encode(self),as:UTF8.self)) ?? "" }
    static func restore(_ s:String) -> Self { (try? JSONDecoder().decode(Self.self,from:Data(s.utf8))) ?? Self() }
}
struct Window {
    let keys:[String], points:[Double?], limit:Double?
    init(_ record:Record,_ now:Date) {
        let dates = (-14...14).map { dayKey(now.addingTimeInterval(Double($0)*86400)) }
        keys = dates
        points = dates.map {record.readings[$0]}
        limit = record.threshold
    }
    var today:Double? {points[14]}
    var peak:Int? { (15...28).filter{points[$0] != nil}.max{(points[$0] ?? 0) < (points[$1] ?? 0)} }
    var warning:Bool {if let today, let limit {return today >= limit}; return false}
    var arrow:String {
        guard let today, let previous = points[13] else {return "questionmark"}
        return today == previous ? "arrow.right" : today > previous ? "arrow.up" : "arrow.down"
    }
    var top:Double { max(0.01,points.compactMap{$0}.max() ?? 0,limit ?? 0) }
}
@MainActor final class Station: ObservableObject {
    static let shared = Station()
    @Published var record = Record() {didSet {if ready {save()} }}
    @Published var ready = false
    @Published var busy = false
    @Published var failed = false
    @Published var saveFailed = false
    @Published var matches = [Place]()
    @Published var message = ""
    private var saving = false
    func save() {
        guard !saving else {return}
        saving = true
        Task {
            while true {
                let s = record.encoded
                do {try await DM.storageSet("river.v1",s); saveFailed = false}
                catch {saveFailed = true}
                if s == record.encoded {break}
            }
            saving = false
        }
    }
    func start() async {
        guard !ready else {return}
        do {
            let saved = try await DM.storageGet("river.v1")
            guard !ready else {return}
            record = Record.restore(saved ?? "")
            ready = true
        } catch {message = "Could not read settings. Reopen to retry."}
    }
    func search() async {
        let q = record.query.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !busy, q.count >= 2, let term = q.addingPercentEncoding(withAllowedCharacters:.alphanumerics) else {return}
        busy = true; matches = []; message = ""
        defer {busy = false}
        do {
            let r = try await DM.http("https://geocoding-api.open-meteo.com/v1/search?name=\(term)&count=4&language=en")
            guard r.status == 200 else {throw Bad.data}
            matches = try JSONDecoder().decode(Places.self,from:r.body).results ?? []
            if matches.isEmpty {message = "No matches. Try a nearby town."}
        } catch {message = "Search failed. Check network access and retry."}
    }
    func refresh() async {
        await start()
        guard !busy, let site = record.site else {return}
        busy = true
        defer {busy = false}
        do {
            let r = try await DM.http("https://flood-api.open-meteo.com/v1/flood?latitude=\(site.latitude)&longitude=\(site.longitude)&daily=river_discharge&past_days=14&forecast_days=15")
            guard r.status == 200 else {throw Bad.data}
            let values = try JSONDecoder().decode(Forecast.self,from:r.body).values()
            guard values[dayKey(.now)] != nil else {throw Bad.data}
            record.readings = values; record.fetched = .now; failed = false
        } catch {failed = true; DM.retryRefresh("river-gauge")}
    }
    func snapshot(_ preview:Bool,_ state:PreviewState?,_ example:String?,_ now:Date) -> Record {
        guard preview else {return record}
        if state == .empty {return Record()}
        var sample = Record(site:Place(id:1,name:"Basel",country:"Switzerland",latitude:47.56,longitude:7.59),line:example == "Warning" ? "700":"950")
        if state == .loading {return sample}
        let series:[Double] = [500,480,456,726,987,1039,974,905,788,744,705,666,672,777,804.38,689,657,634,691,817,850,915.22,844,804,808,804,793,784,876]
        sample.readings = Dictionary(uniqueKeysWithValues:zip(Window(sample,now).keys,series))
        sample.fetched = now.addingTimeInterval(state == .failed ? -30000 : -900)
        return sample
    }
}
