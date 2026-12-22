import Foundation
import SwiftUI
import DockMagicKit

struct City: Codable, Identifiable {
    let id: Int
    let name: String
    let latitude, longitude: Double
    let admin1, country: String?
    var region: String { [admin1,country].compactMap{$0}.joined(separator:", ") }
    static func search(_ input: String) -> String {
        let q = input.trimmingCharacters(in:.whitespacesAndNewlines)
        return "https://geocoding-api.open-meteo.com/v1/search?name=" + (q.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "") + "&count=6&language=en"
    }
    var url: String {
        "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,apparent_temperature,wind_speed_10m&hourly=temperature_2m,apparent_temperature,wind_speed_10m,precipitation_probability&timeformat=unixtime&forecast_hours=26&timezone=auto"
    }
}
struct Matches: Decodable { let results: [City]? }
struct Reading: Codable {
    let time, temp: Double
    let feels, wind: Double?
    let rain: Int?
    func label(_ zone: TimeZone, format: String = "EEE d MMM  ·  HH:mm z") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = format
        return f.string(from:Date(timeIntervalSince1970:time))
    }
}
func degrees(_ t: Double, _ fahrenheit: Bool) -> String {
    "\(Int((fahrenheit ? t * 1.8 + 32 : t).rounded()))°"
}
func hourPosition(_ x: Double, width: Double) -> Double { min(24,max(0,(x-10)*24/max(1,width-20))) }

enum Problem: Error { case incomplete }
struct Forecast: Codable {
    var timezone: String
    var hours: [Reading]
    var saved: Date
    var zone: TimeZone { TimeZone(identifier:timezone) ?? .gmt }
    struct Response: Decodable {
        struct Current: Decodable {
            let time, temperature_2m: Double
            let apparent_temperature, wind_speed_10m: Double?
        }
        struct Hourly: Decodable {
            let time: [Double]
            let temperature_2m, apparent_temperature, wind_speed_10m: [Double?]
            let precipitation_probability: [Int?]
        }
        let timezone: String
        let current: Current
        let hourly: Hourly
    }
    static func parse(_ data: Data) throws -> Self {
        let r = try JSONDecoder().decode(Response.self,from:data)
        let c = r.current, h = r.hourly
        guard let start = h.time.firstIndex(where:{$0 > c.time}),
              h.time[start]-c.time <= 3600, abs(c.temperature_2m)<150,
              [h.time.count,h.temperature_2m.count,h.wind_speed_10m.count,h.apparent_temperature.count,h.precipitation_probability.count].min()! >= start+24 else { throw Problem.incomplete }
        var rows = [Reading(time:c.time,temp:c.temperature_2m,feels:c.apparent_temperature,wind:c.wind_speed_10m,rain:h.precipitation_probability[start])]
        for i in start..<start+24 {
            guard let t = h.temperature_2m[i], abs(t)<150, h.time[i]==h.time[start]+Double(i-start)*3600 else { throw Problem.incomplete }
            rows.append(Reading(time:h.time[i],temp:t,feels:h.apparent_temperature[i],wind:h.wind_speed_10m[i],rain:h.precipitation_probability[i]))
        }
        return Forecast(timezone:r.timezone,hours:rows,saved:.now)
    }
    static let example: Forecast = {
        let temps: [Double] = [19,21,23,25,26,27,27,26,24,22,20,18,17,16,15,15,14,13,12,12,13,14,16,18,20]
        let rows = temps.enumerated().map { i,t in
            Reading(time:1750492800+Double(i)*3600,temp:t,feels:t+1,wind:12,rain:15)
        }
        return Forecast(timezone:"Europe/Paris",hours:rows,saved:.now)
    }()
}
struct Preferences: Codable {
    var city: City?
    var fahrenheit = false
    var query = ""
    var forecast: Forecast?
    static func restore(_ text: String) -> Self {
        guard let p = try? JSONDecoder().decode(Self.self,from:Data(text.utf8)), p.forecast == nil || (p.city != nil && p.forecast?.hours.count == 25) else { return Self() }
        return p
    }
    var json: String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
}
@MainActor final class Weather: ObservableObject {
    static let shared = Weather()
    @Published var prefs = Preferences() { didSet { persist() } }
    @Published var results = [City]()
    @Published var message = ""
    @Published var failure = ""
    @Published var busy = false
    @Published var searching = false
    private var ready = false
    private var writing = false
    private var revision = 0
    private func persist() {
        guard ready, !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let value = prefs.json
                do { try await DM.storageSet("ribbon",value) }
                catch { message = "Could not save changes."; break }
                if value == prefs.json { break }
            }
        }
    }
    private func data(_ url:String) async throws -> Data {
        let r = try await DM.http(url)
        guard r.status == 200, !r.truncated else { throw Problem.incomplete }
        return Data(r.text.utf8)
    }
    func search() async {
        let q = prefs.query
        guard q.trimmingCharacters(in:.whitespacesAndNewlines).count >= 2 else { message = "Enter at least two letters."; return }
        searching = true
        defer { searching = false }
        do {
            let d = try await data(City.search(q))
            guard q == prefs.query else { return }
            results = try JSONDecoder().decode(Matches.self,from:d).results ?? []
            message = results.isEmpty ? "No cities found. Try a different spelling." : ""
        } catch { message = "Search failed. Check your connection and access." }
    }
    func choose(_ city:City) {
        revision += 1
        prefs = Preferences(city:city,fahrenheit:prefs.fahrenheit)
        failure = ""
        results = []
        busy = false
        Task { await load() }
    }
    func load() async {
        guard !busy else { return }
        busy = true
        let token = revision
        defer { if token == revision { busy = false } }
        if !ready {
            prefs = Preferences.restore((try? await DM.storageGet("ribbon")) ?? "")
            ready = true
        }
        guard let city = prefs.city else { return }
        do {
            let fresh = try Forecast.parse(await data(city.url))
            guard token == revision else { return }
            prefs.forecast = fresh
            failure = ""
        } catch {
            guard token == revision else { return }
            failure = "Forecast unavailable"
            if case DMError.permissionDenied = error { failure = "Network access needed" }
            if case DMError.offline = error { failure = "Offline" }
            DM.retryRefresh("hourly-ribbon")
        }
    }
}
