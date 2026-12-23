import Foundation

struct Town: Codable, Equatable {
    let name: String
    let latitude, longitude: Double
    var admin1: String?
    var country: String?
    var label: String {
        [name, admin1 == name ? nil : admin1, country].compactMap { $0 }.joined(separator: ", ")
    }
    var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && label.utf8.count <= 1500 &&
        (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }
    var url: String {
        "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&hourly=temperature_2m,shortwave_radiation,is_day&forecast_days=3&past_days=1&timezone=auto&timeformat=unixtime"
    }
    static func search(_ query: String) -> String? {
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2, name.utf8.count <= 400,
              let term = name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { return nil }
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(term)&count=10&language=en&format=json"
    }
    static func matches(_ raw: String) throws -> [Town] {
        struct Search: Decodable { let results: [Town]? }
        let found = try JSONDecoder().decode(Search.self, from: Data(raw.utf8))
        return (found.results ?? []).filter(\.valid)
    }
}

struct Limits: Codable, Equatable {
    var air = 25
    var sun = 500
    static let degrees = 0...50
    static let watts = 25...1200
    func careful(_ hour: Hour) -> Bool {
        hour.air >= Double(air) && hour.sun >= Double(sun)
    }
    func cooler(than now: Hour, in hours: [Hour]) -> Hour? {
        hours.first { $0.date > now.date && $0.air < now.air && !careful($0) }
    }
}

struct Preferences: Codable {
    var town: Town?
    var limits = Limits()
    var draft = ""
    var report: String?
    var updated: Date?
    init() {}
    enum CodingKeys: String, CodingKey { case town, limits, draft, report, updated }
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        if let place = try? box.decode(Town.self, forKey: .town), place.valid { town = place }
        if let stored = try? box.decode(Limits.self, forKey: .limits) {
            if Limits.degrees.contains(stored.air) { limits.air = stored.air }
            if Limits.watts.contains(stored.sun) { limits.sun = stored.sun }
        }
        if let input = try? box.decode(String.self, forKey: .draft), input.utf8.count <= 2000 { draft = input }
        if town != nil, let data = try? box.decode(String.self, forKey: .report), data.utf8.count <= 32000,
           let date = try? box.decode(Date.self, forKey: .updated), abs(date.timeIntervalSince1970) < 1e10 {
            report = data
            updated = date
        }
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ text: String) throws -> Preferences {
        try JSONDecoder().decode(Self.self, from: Data(text.utf8))
    }
    mutating func replace(_ place: Town?) {
        town = place
        report = nil
        updated = nil
        draft = ""
    }
}

struct Hour: Equatable, Identifiable {
    let date: Date
    let air, sun: Double
    let daylight: Bool
    var id: Date { date }
    var temperature: String {
        let value = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), air)
        return (value.hasSuffix(".0") ? String(value.dropLast(2)) : value) + "°C"
    }
    var light: String { "\(Int(sun.rounded())) W/m²" }
    func contains(_ instant: Date) -> Bool {
        (0..<3600).contains(instant.timeIntervalSince(date))
    }
}

struct Forecast {
    let zone: TimeZone
    var hours: [Hour]
    var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal
    }
    func day(_ now: Date, offset: Int = 0) -> [Hour] {
        let cal = calendar
        guard let start = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)),
              let end = cal.date(byAdding: .day, value: 1, to: start) else { return [] }
        return hours.filter { $0.date >= start && $0.date < end }
    }
    func clock(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour,.minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "MMM d"
        return f.string(from: date)
    }
    func phase(_ hour: Hour, on day: [Hour]) -> Double {
        let lit = day.filter(\.daylight)
        if hour.daylight, let a = lit.first, let b = lit.last, a != b {
            return min(1, max(-1, 2 * hour.date.timeIntervalSince(a.date) / b.date.timeIntervalSince(a.date) - 1))
        }
        return max(-1, min(1, Double(calendar.component(.hour, from: hour.date) - 12) / 6))
    }
    enum Problem: Error { case invalid }
    static func parse(_ raw: String) throws -> Forecast {
        struct Reply: Decodable {
            struct Values: Decodable {
                let time: [Double]
                let temperature_2m, shortwave_radiation: [Double?]
                let is_day: [Int?]
            }
            let timezone: String
            let hourly: Values
        }
        guard raw.utf8.count <= 32000 else { throw Problem.invalid }
        let data = try JSONDecoder().decode(Reply.self, from: Data(raw.utf8))
        let h = data.hourly
        let n = h.time.count
        guard let zone = TimeZone(identifier: data.timezone), (2...150).contains(n),
              h.temperature_2m.count == n, h.shortwave_radiation.count == n, h.is_day.count == n
        else { throw Problem.invalid }
        // Radiation at t + 1h describes the interval starting at t.
        var hours: [Hour] = []
        for i in 0..<(n-1) {
            guard (0...1e10).contains(h.time[i]), h.time[i+1] - h.time[i] == 3600 else { throw Problem.invalid }
            guard let air = h.temperature_2m[i], (-100...80).contains(air),
                  let sun = h.shortwave_radiation[i+1], (0...2000).contains(sun),
                  let day = h.is_day[i], (0...1).contains(day) else { continue }
            hours.append(Hour(date: Date(timeIntervalSince1970: h.time[i]), air: air, sun: sun, daylight: day == 1))
        }
        guard !hours.isEmpty else { throw Problem.invalid }
        return Forecast(zone: zone, hours: hours)
    }
}
