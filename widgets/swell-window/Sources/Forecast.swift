import Foundation

struct Beach: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let admin1: String?
    let country: String?
    let latitude: Double
    let longitude: Double
    let timezone: String

    var region: String {
        [admin1, country].compactMap { $0 }.filter { $0 != name }.joined(separator: ", ")
    }
    var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: timezone) ?? .gmt
        return cal
    }
    func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = calendar.timeZone
        f.dateFormat = pattern
        return f.string(from: date)
    }
    func url(marine: Bool) -> String {
        let endpoint = marine
            ? "marine-api.open-meteo.com/v1/marine?hourly=wave_height,wave_period,swell_wave_height,swell_wave_period,swell_wave_direction&cell_selection=sea"
            : "api.open-meteo.com/v1/forecast?hourly=wind_speed_10m,wind_direction_10m&wind_speed_unit=kmh"
        return "https://\(endpoint)&latitude=\(latitude)&longitude=\(longitude)&timeformat=unixtime&past_days=1&forecast_days=4"
    }
    static func searchURL(_ text: String) -> String? {
        let term = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term.count >= 2, let name = term.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { return nil }
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(name)&count=8&language=en&format=json"
    }
    static func results(_ data: Data) throws -> [Beach] {
        struct ResultList: Decodable { let results: [Beach]? }
        return try JSONDecoder().decode(ResultList.self, from: data).results?.filter {
            !$0.name.isEmpty && abs($0.latitude) <= 90 && abs($0.longitude) <= 180 && TimeZone(identifier: $0.timezone) != nil
        } ?? []
    }
}

struct Hour: Codable, Identifiable {
    var id: Date { date }
    let date: Date
    var height, period, swell, spacing, bearing, wind, windFrom: Double?
    var usable: Bool { swell != nil && height != nil && wind != nil }
}

enum FetchIssue: Error { case incomplete, unavailable }

struct Forecast: Codable {
    let fetched: Date
    let hours: [Hour]
    var current: Hour? { hours.last { $0.date <= fetched && fetched.timeIntervalSince($0.date) < 3600 } }
    func days(at beach: Beach) -> [[Hour]] {
        let cal = beach.calendar
        let start = cal.startOfDay(for: fetched)
        return (0..<3).map { i in
            guard let day = cal.date(byAdding: .day, value: i, to: start) else { return [] }
            return hours.filter { cal.isDate($0.date, inSameDayAs: day) }
        }
    }
    func age(_ now: Date) -> String {
        let minutes = max(0, Int(now.timeIntervalSince(fetched)/60))
        if minutes == 0 { return "just now" }
        if minutes < 60 { return "\(minutes)m ago" }
        if minutes < 1440 { return "\(minutes/60)h ago" }
        return "\(minutes/1440)d ago"
    }
    static func parse(_ sea: Data, _ air: Data, now: Date) throws -> Forecast {
        struct Payload: Decodable {
            let hourly: [String: [Double?]]
            func field(_ name: String, _ index: Int, max: Double = 500) -> Double? {
                guard let values = hourly[name], values.indices.contains(index), let x = values[index],
                      (0...max).contains(x) else { return nil }
                return x
            }
            var times: [Double?] { hourly["time"] ?? [] }
        }
        let water = try JSONDecoder().decode(Payload.self, from: sea)
        let weather = try JSONDecoder().decode(Payload.self, from: air)
        var indices = [Double:Int]()
        for (i,t) in weather.times.enumerated() { if let t { indices[t] = i } }
        var rows = [Hour]()
        for (i,time) in water.times.enumerated() {
            guard let t = time, t > 0, t < 1e11 else { continue }
            let date = Date(timeIntervalSince1970: t)
            guard rows.last.map({ $0.date < date }) ?? true else { continue }
            let j = indices[t] ?? -1
            rows.append(Hour(date: date, height: water.field("wave_height", i, max: 100),
                             period: water.field("wave_period", i, max: 90),
                             swell: water.field("swell_wave_height", i, max: 100),
                             spacing: water.field("swell_wave_period", i, max: 90),
                             bearing: water.field("swell_wave_direction", i, max: 360),
                             wind: weather.field("wind_speed_10m", j),
                             windFrom: weather.field("wind_direction_10m", j, max: 360)))
        }
        let result = Forecast(fetched: now, hours: rows)
        guard result.current?.usable == true else { throw FetchIssue.incomplete }
        return result
    }
}

enum Length: String, Codable, CaseIterable {
    case metres = "m", feet = "ft"
    var factor: Double { self == .metres ? 1 : 1/0.3048 }
    func value(_ metres: Double?) -> String {
        guard let metres else { return "—" }
        return String(format: "%.1f", metres * factor)
    }
}
func compass(_ degrees: Double?) -> String {
    guard let degrees, (0...360).contains(degrees) else { return "—" }
    return ["N","NNE","NE","ENE","E","ESE","SE","SSE","S","SSW","SW","WSW","W","WNW","NW","NNW"][Int((degrees+11.25)/22.5)%16]
}
func number(_ value: Double?) -> String {
    value.map { String(Int($0.rounded())) } ?? "—"
}

struct Preferences: Codable, Equatable {
    var low = 0.8
    var high = 2.4
    var period = 9.0
    var wind = 20.0
    // Two points for a wave in range, one apiece for period and wind.
    func stars(_ rows: [Hour], morning: Bool, calendar: Calendar) -> Int? {
        let window = morning ? 6..<12 : 12..<18
        let points = rows.compactMap { h -> Int? in
            guard window.contains(calendar.component(.hour, from: h.date)),
                  let height = h.height, let seconds = h.period, let speed = h.wind else { return nil }
            var score = 1
            if height >= low && height <= high { score += 2 }
            if seconds >= period { score += 1 }
            if speed <= wind { score += 1 }
            return score
        }
        guard points.count >= 3 else { return nil }
        return Int((Double(points.reduce(0,+))/Double(points.count)).rounded())
    }
}

struct Logbook: Codable {
    var beaches = [Beach]()
    var selected: Int?
    var unit = Length.metres
    var prefs = Preferences()
    var forecasts = [Int:Forecast]()
    var active: Beach? { beaches.first { $0.id == selected } ?? beaches.first }
    var reading: Forecast? { active.flatMap { forecasts[$0.id] } }

    @discardableResult mutating func choose(_ place: Beach) -> Bool {
        if !beaches.contains(where: { $0.id == place.id }) {
            guard beaches.count < 3 else { return false }
            beaches.append(place)
        }
        selected = place.id
        return true
    }
    mutating func remove(_ id: Int) {
        beaches.removeAll { $0.id == id }
        forecasts[id] = nil
        if selected == id { selected = beaches.first?.id }
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ text: String) throws -> Self { try JSONDecoder().decode(Self.self, from: Data(text.utf8)) }
}
