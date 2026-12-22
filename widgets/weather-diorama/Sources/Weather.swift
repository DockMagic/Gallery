import Foundation
import Combine
import DockMagicKit

struct Town: Identifiable, Codable, Equatable {
    let id: Int
    let name: String
    let latitude, longitude: Double
    let admin1, country: String?
    var region: String { [admin1,country].compactMap{$0}.filter{$0 != name}.joined(separator: ", ") }
    var valid: Bool { !name.isEmpty && abs(latitude) <= 90 && abs(longitude) <= 180 }
    static func searchURL(_ query: String) -> String? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2, let escaped = q.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { return nil }
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(escaped)&count=6&language=en"
    }
    var url: String {
        let fields = "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,precipitation,snowfall,is_day"
        return "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&timezone=auto&timeformat=unixtime&forecast_days=9&past_days=1&current=\(fields)&hourly=\(fields),precipitation_probability,snow_depth"
    }
    static func parse(_ data: Data) throws -> [Town] {
        struct Response: Decodable { let results: [Town]? }
        return try JSONDecoder().decode(Response.self,from: data).results?.filter(\.valid) ?? []
    }
}

struct Weather: Codable {
    var time: Double
    var temperature_2m: Double
    var apparent_temperature: Double?
    var relative_humidity_2m: Double?
    var weather_code: Int
    var wind_speed_10m: Double?
    var precipitation: Double?
    var snowfall: Double?
    var is_day: Int
    var chance: Double?
    var cover: Double?
    var temp: String { "\(Int(temperature_2m.rounded()))°" }
    var night: Bool { is_day == 0 }
    var snowy: Bool { (71...77).contains(weather_code) || [85,86].contains(weather_code) || (snowfall ?? 0) > 0 }
    var rainy: Bool { !snowy && (weather_code >= 51 || (precipitation ?? 0) > 0) }
    var label: String {
        if weather_code >= 95 { return "Thunderstorms" }
        if snowy { return "Snow" }
        switch weather_code {
        case 51...55: return "Drizzle"
        case 56,57,66,67: return "Freezing rain"
        case 80...82: return "Showers"
        case 65: return "Heavy rain"
        default: break
        }
        if rainy { return "Rain" }
        switch weather_code {
        case 0: return night ? "Clear sky" : "Sunny"
        case 1: return "Mostly clear"
        case 2: return "Partly cloudy"
        case 3: return "Overcast"
        case 45,48: return "Fog"
        default: return "Cloudy"
        }
    }
    var icon: String {
        if snowy { return "snowflake" }
        if weather_code >= 95 { return "cloud.bolt.rain.fill" }
        if rainy { return "cloud.rain.fill" }
        if weather_code >= 45 { return "cloud.fog.fill" }
        if weather_code == 3 { return "cloud.fill" }
        if weather_code == 2 { return night ? "cloud.moon.fill" : "cloud.sun.fill" }
        return night ? "moon.stars.fill" : "sun.max.fill"
    }
    var valid: Bool {
        abs(temperature_2m) < 100 && (0...1e11).contains(time) && (0...1).contains(is_day)
            && (0...99).contains(weather_code) && abs(apparent_temperature ?? 0) < 200
            && (0...100).contains(relative_humidity_2m ?? 0) && (0...1000).contains(wind_speed_10m ?? 0)
            && (0...100).contains(chance ?? 0) && (0...1).contains(cover ?? 0)
    }
}

struct Outlook: Codable {
    let timezone: String
    var current: Weather
    var hours: [Weather]
    var zone: TimeZone { TimeZone(identifier: timezone) ?? .gmt }
    func stamp(_ t: Double, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = pattern
        return f.string(from: Date(timeIntervalSince1970:t))
    }
    func nearest(_ t: Double) -> Weather? {
        hours.min { abs($0.time-t) < abs($1.time-t) }
    }
    // Keep the first stop at the observation, then snap to local whole hours.
    func stops() -> [Weather] {
        [current] + hours.filter { $0.time > current.time && $0.time <= current.time + 168*3600 }
    }
    // Find the same local hour on each date even across 23- and 25-hour days.
    func daySlots(_ list:[Weather]) -> [Int] {
        guard let first = list.first else { return [] }
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = zone
        let date = Date(timeIntervalSince1970:first.time)
        return (0..<7).map { offset in
            let target = calendar.date(byAdding:.day,value:offset,to:date) ?? date
            let hour = calendar.dateInterval(of:.hour,for:target)?.start ?? target
            return list.firstIndex { $0.time >= hour.timeIntervalSince1970 } ?? list.count-1
        }
    }
    static func parse(_ data: Data) throws -> Outlook {
        struct Response: Decodable {
            var timezone: String
            var current: Weather
            var hourly: [String:[Double?]]
        }
        let r = try JSONDecoder().decode(Response.self,from:data)
        guard r.current.valid, TimeZone(identifier:r.timezone) != nil else { throw URLError(.cannotParseResponse) }
        var list = [Weather]()
        var accumulation = 0.0
        for i in (r.hourly["time"] ?? []).indices {
            func get(_ k:String) -> Double? {
                guard let a = r.hourly[k], a.indices.contains(i) else { return nil }
                return a[i]
            }
            guard let t = get("time"), let temp = get("temperature_2m"), let code = get("weather_code"),
                  let day = get("is_day"), (0...99).contains(code), day == 0 || day == 1,
                  t > (list.last?.time ?? 0) else { continue }
            let fall = max(0,get("snowfall") ?? 0)
            accumulation = max(0,accumulation - max(0,temp)*0.16) + fall
            let depth = max(accumulation, (get("snow_depth") ?? 0)*100)
            let w = Weather(time:t, temperature_2m:temp, apparent_temperature:get("apparent_temperature"),
                            relative_humidity_2m:get("relative_humidity_2m"), weather_code:Int(code),
                            wind_speed_10m:get("wind_speed_10m"), precipitation:get("precipitation"),
                            snowfall:fall, is_day:Int(day), chance:get("precipitation_probability"), cover:min(1,depth/5))
            if w.valid { list.append(w) }
        }
        var sky = Outlook(timezone:r.timezone,current:r.current,hours:list)
        guard let match = sky.nearest(r.current.time), abs(match.time-r.current.time) <= 3600,
              sky.stops().count == 169 else { throw URLError(.cannotParseResponse) }
        sky.current.chance = match.chance
        sky.current.cover = max(match.cover ?? 0,min(1,(r.current.snowfall ?? 0)/5))
        return sky
    }
}

struct SavedForecast: Codable {
    var town: Town?
    var forecast: Outlook?
    var angle = 0
    var json: String? { (try? JSONEncoder().encode(self)).flatMap { String(data:$0,encoding:.utf8) } }
    static func restore(_ string: String) -> Self {
        guard var value = try? JSONDecoder().decode(Self.self,from:Data(string.utf8)), value.town?.valid != false else { return Self() }
        value.angle = value.angle % 4
        if value.town == nil || value.forecast?.current.valid != true || value.forecast?.stops().count != 169 || value.forecast?.hours.allSatisfy(\.valid) != true {
            value.forecast = nil
        }
        return value
    }
    func age(_ now: Double) -> Int { max(0,Int((now - (forecast?.current.time ?? now))/60)) }
    func ageText(_ now: Double) -> String {
        let m = age(now)
        if m == 0 { return "Just updated" }
        if m < 60 { return "\(m) min ago" }
        if m < 1440 { return "\(m/60) hr ago" }
        if m < 2880 { return "1 day ago" }
        return "\(m/1440) days ago"
    }
}

@MainActor final class IslandModel: ObservableObject {
    static let shared = IslandModel()
    @Published var saved = SavedForecast()
    @Published var busy = true
    @Published var failure: String?
    @Published var query = ""
    @Published var results = [Town]()
    @Published var notice = ""
    @Published var searching = false
    private var started = false
    private var generation = 0
    private var searchID = 0
    private var subscription: AnyCancellable?
    private var writer: Task<Void,Never>?
    private static let key = "island.forecast.v1"
    init() {
        subscription = DM.refreshes.filter{$0 == "island-forecast"}.receive(on:RunLoop.main).sink { [weak self] _ in
            Task { await self?.refresh() }
        }
    }
    func start() async {
        guard !started else { return }
        started = true
        if let value = try? await DM.storageGet(Self.key) { saved = .restore(value) }
        busy = false
        if saved.forecast == nil || saved.age(Date().timeIntervalSince1970) >= 30 { await refresh() }
    }
    func save() {
        guard let value = saved.json else { return }
        let prior = writer
        writer = Task {
            await prior?.value
            try? await DM.storageSet(Self.key,value)
        }
    }
    func spin(_ by:Int) { saved.angle += by; save() }
    func choose(_ town:Town) {
        searchID += 1
        query = ""; results = []; notice = ""; searching = false
        generation += 1
        busy = false; failure = nil
        if town != saved.town { saved.town = town; saved.forecast = nil; save() }
        Task { await refresh() }
    }
    static func fetch(_ url:String) async throws -> Data {
        let r = try await DM.http(url)
        guard r.status == 200, !r.truncated else { throw URLError(.badServerResponse) }
        return Data(r.text.utf8)
    }
    func refresh() async {
        guard !busy, let town = saved.town else { return }
        let ticket = generation
        busy = true
        do {
            let sky = try await Outlook.parse(Self.fetch(town.url))
            guard ticket == generation else { return }
            saved.forecast = sky; failure = nil; save()
        } catch {
            guard ticket == generation else { return }
            failure = Self.message(error)
            DM.retryRefresh("island-forecast")
        }
        busy = false
    }
    static func message(_ error:Error) -> String {
        switch error {
        case DMError.offline: return "You’re offline"
        case DMError.permissionDenied: return "Network access is off"
        default: return "Couldn’t get an update"
        }
    }
    func search() async {
        searchID += 1
        let ticket = searchID
        results = []; searching = false
        guard let url = Town.searchURL(query) else { notice = "Enter at least two letters."; return }
        searching = true; notice = "Finding towns…"
        do {
            let found = try await Town.parse(Self.fetch(url))
            guard ticket == searchID else { return }
            results = found
            notice = found.isEmpty ? "No matches. Try a nearby town." : ""
        } catch {
            guard ticket == searchID else { return }
            notice = Self.message(error)
        }
        searching = false
    }
}
