import DockMagicKit
import SwiftUI

struct City: Codable, Identifiable {
    let id: Int
    let name: String
    let latitude, longitude: Double
    let timezone: String?
    let admin1, country: String?
    var title: String { [name, admin1 == name ? nil : admin1, country].compactMap{$0}.joined(separator: ", ") }
    var zone: TimeZone { timezone.flatMap(TimeZone.init(identifier:)) ?? .gmt }
    func time(_ date: Date, format: String = "HH:mm") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = format
        return f.string(from:date)
    }
    static func query(_ input: String) -> String {
        let term = input.trimmingCharacters(in:.whitespacesAndNewlines)
        return "https://geocoding-api.open-meteo.com/v1/search?name=" + (term.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "") + "&count=10&language=en"
    }
    struct Matches: Decodable { let results: [City]? }
    static func parse(_ data: Data) throws -> [City] {
        try (JSONDecoder().decode(Matches.self,from:data).results ?? []).filter {
            $0.timezone.flatMap(TimeZone.init(identifier:)) != nil && abs($0.latitude) <= 90 && abs($0.longitude) <= 180
        }
    }
}
struct Forecast: Codable {
    let start: Date
    let values: [Int]
    let fetched: Date
    static let threshold = 40
    var onset: Int? { values.firstIndex { $0 >= Self.threshold } }
    func hour(_ i: Int) -> Date { start.addingTimeInterval(Double(i)*3600) }
    struct Response: Decodable {
        struct Hours: Decodable { let time: [Double]; let precipitation_probability: [Int?] }
        let hourly: Hours
    }
    static func parse(_ data: Data, now: Date) throws -> Self {
        let h = try JSONDecoder().decode(Response.self,from:data).hourly
        let t = now.timeIntervalSince1970
        // The service timestamps each interval at its end.
        guard h.time.count == h.precipitation_probability.count,
              let i = h.time.firstIndex(where:{$0 > t}), h.time[i] <= t+3600,
              h.time.count >= i+12 else { throw URLError(.cannotParseResponse) }
        let values = h.precipitation_probability[i..<i+12].compactMap{$0}
        guard values.count == 12, values.allSatisfy({(0...100).contains($0)}),
              (0..<12).allSatisfy({h.time[i+$0] == h.time[i]+Double($0)*3600})
        else { throw URLError(.cannotParseResponse) }
        return Forecast(start:Date(timeIntervalSince1970:h.time[i]-3600),values:values,fetched:now)
    }
}
struct Saved: Codable {
    var city: City?
    var forecast: Forecast?
    var draft = ""
    var encoded: String? { (try? JSONEncoder().encode(self)).map{String(decoding:$0,as:UTF8.self)} }
    static func read(_ string: String?) -> Self {
        guard let string, var s = try? JSONDecoder().decode(Self.self,from:Data(string.utf8)) else { return Saved() }
        if let f = s.forecast, s.city == nil || f.values.count != 12 || !f.values.allSatisfy({(0...100).contains($0)}) { s.forecast = nil }
        return s
    }
}
@MainActor final class Rain: ObservableObject {
    static let shared = Rain()
    @Published var saved = Saved()
    @Published var loading = false
    @Published var failed = false
    @Published var searching = false
    @Published var matches = [City]()
    @Published var message = ""
    @Published var editing = false
    @Published var ready = false
    private var restoring = false
    private var writing = false
    private var dirty = false
    @Published var saveError = false
    func persist() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    if let value = saved.encoded { try await DM.storageSet("umbrella1",value); saveError = false }
                } catch { saveError = true }
            }
            writing = false
        }
    }
    func refreshIfNeeded() async {
        if !ready { await refresh() }
    }
    func restore() async {
        guard !ready, !restoring else { return }
        restoring = true
        saved = Saved.read(try? await DM.storageGet("umbrella1"))
        ready = true
        restoring = false
    }
    func search() {
        let term = saved.draft
        guard !searching else { return }
        guard term.trimmingCharacters(in:.whitespacesAndNewlines).count >= 2 else { message = "Enter at least two letters."; return }
        searching = true
        matches = []
        message = ""
        Task {
            defer { searching = false }
            do {
                let r = try await DM.http(City.query(term))
                guard term == saved.draft else { return }
                guard r.status == 200 else { throw URLError(.badServerResponse) }
                matches = try City.parse(r.body)
                if matches.isEmpty { message = "No match. Try a nearby city or another spelling." }
            } catch { message = "City search unavailable. Check network access and retry." }
        }
    }
    func select(_ city: City) {
        saved = Saved(city:city)
        matches = []
        editing = false
        failed = false
        persist()
        Task { await refresh() }
    }
    func refresh() async {
        await restore()
        guard let city = saved.city, !loading else { return }
        loading = true
        defer {
            loading = false
            if city.id != saved.city?.id { Task { await refresh() } }
        }
        do {
            let url = "https://api.open-meteo.com/v1/forecast?latitude=\(city.latitude)&longitude=\(city.longitude)&hourly=precipitation_probability&forecast_hours=16&timeformat=unixtime"
            let r = try await DM.http(url)
            guard city.id == saved.city?.id else { return }
            guard r.status == 200 else { throw URLError(.badServerResponse) }
            saved.forecast = try Forecast.parse(r.body,now:.now)
            failed = false
            persist()
        } catch {
            guard city.id == saved.city?.id else { return }
            failed = true
            DM.retryRefresh("umbrella-verdict")
        }
    }
}
