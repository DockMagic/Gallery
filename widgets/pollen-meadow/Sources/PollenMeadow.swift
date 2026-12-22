import SwiftUI
import DockMagicKit
import Combine

struct PollenMeadow: DockWidget {
    let id = "pollen-meadow"
    let name = "Pollen Meadow"
    let symbol = "camera.macro"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 10800 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["No coverage","Grass only"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 378,height: 538)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { MeadowTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Journal(c:c) }
}

let plants = ["Grass","Birch","Weeds"]
let words = ["None","Low","Medium","High"]
typealias Peaks = [Double?]
let missing: Peaks = [nil,nil,nil]
func rank(_ v: Double) -> Int { v >= 50 ? 3 : v >= 10 ? 2 : v > 0 ? 1 : 0 }

struct City: Codable, Equatable {
    let name, country_code, timezone: String?
    let latitude, longitude: Double
    var title: String { [name,country_code].compactMap{$0}.joined(separator:", ") }
}
struct Search: Decodable {
    var results: [City]?
    var best: City? {
        results?.first { $0.timezone?.hasPrefix("Europe/") == true } ?? results?.first
    }
    static func url(_ name:String) -> String {
        var u = URLComponents(string:"https://geocoding-api.open-meteo.com/v1/search")!
        u.queryItems = [URLQueryItem(name:"name",value:name),URLQueryItem(name:"count",value:"10"),URLQueryItem(name:"language",value:"en")]
        return u.string!.replacingOccurrences(of:"+",with:"%2B")
    }
}
struct Air: Decodable {
    let timezone: String
    let hourly: Hours
    struct Hours: Decodable {
        var time: [String]
        var grass_pollen,birch_pollen,mugwort_pollen,ragweed_pollen: Peaks?
    }
    func daily() -> [String:Peaks] {
        var result = [String:Peaks]()
        for (i,time) in hourly.time.enumerated() {
            guard time.count == 16, time.dropFirst(10).first == "T" else { continue }
            let key = String(time.prefix(10))
            func read(_ a: Peaks?) -> Double? {
                guard let a, i < a.count, let x = a[i], x.isFinite, x >= 0 else { return nil }
                return x
            }
            let weed = read(hourly.mugwort_pollen).flatMap { m in read(hourly.ragweed_pollen).map { m+$0 } }
            let row = [read(hourly.grass_pollen),read(hourly.birch_pollen),weed]
            var peak = result[key] ?? missing
            for j in row.indices {
                if let x = row[j], x > (peak[j] ?? -1) { peak[j] = x }
            }
            result[key] = peak
        }
        return result
    }
}
struct MeadowState: Codable {
    var query = ""
    var picked = Set(0...2)
    var city: City?
    var days = [String:Peaks]()
    var updated: Date?
    var stale = false
    func dates(_ now:Date) -> [(String,String)] {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = TimeZone(identifier:city?.timezone ?? "UTC") ?? .gmt
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return (0..<5).map { offset in
            let d = cal.date(byAdding:.day,value:offset,to:now)!
            let weekday = f.shortWeekdaySymbols[cal.component(.weekday,from:d)-1]
            return (f.string(from:d),offset == 0 ? "Today" : "\(weekday) \(cal.component(.day,from:d))")
        }
    }
    func worst(_ row:Peaks) -> Int? {
        row.indices.filter { picked.contains($0) && row[$0] != nil }.max { (row[$0] ?? 0) < (row[$1] ?? 0) }
    }
    static func example(_ state:PreviewState?,_ example:String?) -> Self {
        var m = Self()
        if state == .empty { return m }
        m.query = "Vienna"
        if state == .loading || state == .failed { return m }
        m.city = City(name:"Vienna",country_code:"AT",timezone:"Europe/Vienna",latitude:48,longitude:16)
        m.updated = .now
        if example == "Grass only" { m.picked = [0] }
        if example != "No coverage" {
            let rows:[Peaks] = [[24,67,4],[55,36,0],[68,8,6],[19,0,15],[nil,nil,nil]]
            for (i,d) in m.dates(.now).enumerated() { m.days[d.0] = rows[i] }
        }
        return m
    }
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func restore(_ raw:String) -> Self {
        guard let m = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
              m.days.values.allSatisfy({$0.count == 3}), m.picked.isSubset(of:Set(0...2)) else { return Self() }
        return m
    }
}

@MainActor final class MeadowModel: ObservableObject {
    static let shared = MeadowModel()
    @Published var value = MeadowState() {
        didSet {
            let raw = value.encoded, previous = saving
            saving = Task {
                await previous?.value
                try? await DM.storageSet("meadow",raw)
            }
        }
    }
    private var saving: Task<Void,Never>?
    @Published var busy = false
    @Published var message = ""
    @Published var ready = false
    private var restoring = false
    func refresh(search:Bool = false) async {
        guard !busy, !restoring else { return }
        if !ready {
            restoring = true
            if let raw = try? await DM.storageGet("meadow") { value = .restore(raw) }
            ready = true
            restoring = false
        }
        let q = value.query.trimmingCharacters(in:.whitespacesAndNewlines)
        if search && q.count < 2 { message = "Please enter at least two letters."; return }
        guard search || value.city != nil else { return }
        busy = true
        defer { busy = false }
        func fetch<T:Decodable>(_ url:String) async throws -> T {
            let r = try await DM.http(url)
            guard r.status == 200, !r.truncated else { throw URLError(.badServerResponse) }
            return try JSONDecoder().decode(T.self,from:r.body)
        }
        var target = value.city
        do {
            if search {
                let found: Search = try await fetch(Search.url(q))
                guard let city = found.best else { message = "We couldn’t find that city. Try another spelling."; return }
                target = city
            }
            guard let city = target else { return }
            let air:Air = try await fetch("https://air-quality-api.open-meteo.com/v1/air-quality?latitude=\(city.latitude)&longitude=\(city.longitude)&hourly=grass_pollen,birch_pollen,mugwort_pollen,ragweed_pollen&timezone=auto&forecast_days=5")
            var next = value
            next.city = City(name:city.name,country_code:city.country_code,timezone:city.timezone ?? air.timezone,latitude:city.latitude,longitude:city.longitude)
            next.days = air.daily()
            next.updated = .now
            next.stale = false
            value = next
            message = ""
        } catch {
            message = "Couldn’t load pollen. Check access and try again."
            if !search || target == value.city {
                value.stale = true
                if value.city != nil { DM.retryRefresh("pollen-meadow") }
            }
        }
    }
}
