import SwiftUI
import DockMagicKit

struct City: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let latitude, longitude: Double
    let timezone, admin1, country_code: String?
    var label: String { [name, admin1 == name ? nil : admin1, country_code].compactMap{$0}.joined(separator:", ") }
    var url: String {
        "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=wind_speed_10m,wind_direction_10m,wind_gusts_10m&hourly=wind_speed_10m&forecast_hours=14&timeformat=unixtime&wind_speed_unit=kmh"
    }
    static func search(_ term:String) -> String {
        let escaped = term.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? ""
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(escaped)&count=5&language=en"
    }
    func clock(_ seconds:Double) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = TimeZone(identifier:timezone ?? "") ?? TimeZone(secondsFromGMT:0)
        f.dateFormat = "HH:mm"
        return f.string(from:Date(timeIntervalSince1970:seconds))
    }
}
struct Cities: Decodable { let results:[City]? }
enum UnitSpeed:String, Codable, CaseIterable {
    case km = "km/h", mi = "mph", kt = "knots"
    var factor:Double { switch self { case .km: 1; case .mi: 1.609344; case .kt: 1.852 } }
    func number(_ speed:Double) -> String { String(Int((speed/factor).rounded())) }
    func precise(_ speed:Double) -> String { String(format:"%.1f",speed/factor) }
}
struct Report: Codable {
    struct Now: Codable {
        let time, wind_speed_10m, wind_direction_10m, wind_gusts_10m: Double
        var speed:Double { wind_speed_10m }
        var gust:Double { wind_gusts_10m }
        var to:Double { (wind_direction_10m + 180).truncatingRemainder(dividingBy:360) }
        var from:String { ["N","NE","E","SE","S","SW","W","NW"][Int((wind_direction_10m/45).rounded()) % 8] }
        func verdict(_ limit:Double) -> String {
            if max(speed,gust) > limit { return "Too windy" }
            return max(speed,gust) < 6 ? "Calm" : "Breezy"
        }
    }
    struct Hours: Codable { let time:[Double]; let wind_speed_10m:[Double?] }
    let current:Now
    let hourly:Hours
    var next:[(Double,Double?)] {
        Array(zip(hourly.time,hourly.wind_speed_10m).filter{$0.0 > current.time}.prefix(12))
    }
    var valid:Bool {
        let n = current
        return (0...360).contains(n.wind_direction_10m) && (0...1000).contains(n.speed)
            && (0...1000).contains(n.gust) && hourly.time.count == hourly.wind_speed_10m.count
            && next.count == 12 && next[0].0 <= n.time+3600
            && zip(next,next.dropFirst()).allSatisfy{$1.0-$0.0 == 3600}
            && next.allSatisfy{($0.1 ?? 0) >= 0 && ($0.1 ?? 0) <= 1000}
    }
}
struct Settings: Codable {
    var city:City?
    var report:Report?
    var unit = UnitSpeed.km
    var limit = 25.0
    var query = ""
    mutating func step(_ direction:Double) {
        limit = min(300,max(unit.factor,((limit/unit.factor).rounded()+direction)*unit.factor))
    }
    static func restore(_ s:String) -> Self {
        guard var v = try? JSONDecoder().decode(Self.self,from:Data(s.utf8)), v.limit > 0, v.limit <= 300 else { return Self() }
        if v.city == nil || v.report?.valid != true { v.report = nil }
        return v
    }
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func demo(_ kind:String?) -> Self {
        let calm = kind == "Calm"
        let t = 1797953400.0
        let now = Report.Now(time:t,wind_speed_10m:calm ? 2 : 18,wind_direction_10m:calm ? 90 : 245,wind_gusts_10m:calm ? 4 : 29)
        let hours = Report.Hours(time:(1...12).map{t-1800+Double($0)*3600},wind_speed_10m:[17,19,22,26,28,24,20,16,13,10,9,11])
        return Settings(city:City(id:1,name:"Boston",latitude:42.36,longitude:-71.06,timezone:"America/New_York",admin1:"Massachusetts",country_code:"US"),report:Report(current:now,hourly:hours),limit:calm ? 25 : 32)
    }
}

@MainActor final class Station:ObservableObject {
    static let shared = Station()
    @Published var settings = Settings() { didSet { save() } }
    @Published var searching = false
    @Published var matches:[City] = []
    @Published var message = ""
    @Published var failed = false
    @Published var busy = false
    @Published var ready = false
    private var starting = false
    private var writer:Task<Void,Never>?
    private var token = UUID()
    private var searchID = UUID()
    private let key = "wind-sock.v1"
    func save() {
        guard ready else { return }
        let previous = writer, value = settings.encoded
        writer = Task {
            await previous?.value
            try? await DM.storageSet(key,value)
        }
    }
    func refresh() async {
        if !ready {
            guard !starting else { return }
            starting = true
            settings = Settings.restore((try? await DM.storageGet(key)) ?? "")
            searching = settings.city == nil || !settings.query.isEmpty
            ready = true
        }
        guard let city = settings.city, !busy else { return }
        busy = true
        let id = token
        defer { if id == token { busy = false } }
        do {
            let response = try await DM.http(city.url)
            guard response.status == 200 else { throw URLError(.badServerResponse) }
            let report = try JSONDecoder().decode(Report.self,from:Data(response.text.utf8))
            guard report.valid else { throw URLError(.cannotParseResponse) }
            guard id == token else { return }
            settings.report = report
            failed = false
        } catch {
            guard id == token else { return }
            failed = true
            DM.retryRefresh("wind-sock")
        }
    }
    func edit(_ term:String) {
        searchID = UUID()
        matches = []
        message = ""
        settings.query = term
    }
    func find() async {
        let term = settings.query.trimmingCharacters(in:.whitespacesAndNewlines)
        guard term.count >= 2 else { message = "Enter at least two letters."; return }
        edit(settings.query)
        let id = searchID
        message = "Searching…"
        do {
            let r = try await DM.http(City.search(term))
            guard r.status == 200 else { throw URLError(.badServerResponse) }
            let items = try JSONDecoder().decode(Cities.self,from:Data(r.text.utf8))
            guard id == searchID else { return }
            matches = items.results ?? []
            message = matches.isEmpty ? "No matches. Try a nearby city." : ""
        } catch {
            if id == searchID { message = "Search unavailable. Check network access and retry." }
        }
    }
    func choose(_ city:City) async {
        token = UUID()
        busy = false
        failed = false
        if settings.city != city { settings.report = nil }
        settings.city = city
        edit("")
        searching = false
        await refresh()
    }
}
