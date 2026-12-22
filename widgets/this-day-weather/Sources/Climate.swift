import Foundation

struct City: Codable, Equatable, Identifiable {
    let id: Int
    let name: String
    let admin1, country: String?
    let latitude, longitude: Double
    let timezone: String
    var label: String { [name, country].compactMap { $0 }.joined(separator: ", ") }
    var valid: Bool {
        !name.isEmpty && (-90...90).contains(latitude) && (-180...180).contains(longitude)
            && TimeZone(identifier: timezone) != nil
    }

    static func matches(_ data: Data) throws -> [City] {
        struct Results: Decodable {
            struct Entry: Decodable {
                let city: City?
                init(from decoder: Decoder) throws { city = try? City(from: decoder) }
            }
            let results: [Entry]?
            let error: Bool?
        }
        let response = try JSONDecoder().decode(Results.self, from: data)
        guard response.error != true else { throw ClimateError.invalid }
        var seen = Set<Int>()
        return (response.results ?? []).compactMap(\.city).filter { $0.valid && seen.insert($0.id).inserted }
    }

    func day(at date: Date) -> Day {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: timezone) ?? .gmt
        let parts = cal.dateComponents([.year, .month, .day], from: date)
        return Day(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    static func searchURL(_ query: String) -> String {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(encoded)&count=5&language=en&format=json"
    }

    private var parameters: String {
        let zone = timezone.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return "latitude=\(latitude)&longitude=\(longitude)&daily=temperature_2m_max&timezone=\(zone)"
    }
    var forecastURL: String { "https://api.open-meteo.com/v1/forecast?\(parameters)&forecast_days=1" }
    func archiveURL(_ year: Int) -> String {
        "https://archive-api.open-meteo.com/v1/archive?\(parameters)&start_date=\(year-40)-01-01&end_date=\(year-1)-12-31&models=era5"
    }
}

enum ClimateError: Error { case invalid, unavailable }

struct Day: Codable, Equatable {
    let year, month, day: Int
    var label: String {
        let months = ["January","February","March","April","May","June","July","August","September","October","November","December"]
        return "\(day) \(months[month-1])"
    }
    func exists(in y: Int) -> Bool {
        let leap = y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)
        return (1...12).contains(month) && (1...[31,leap ? 29 : 28,31,30,31,30,31,31,30,31,30,31][month-1]).contains(day)
    }
    func key(_ y: Int) -> String { String(format: "%04d-%02d-%02d", y, month, day) }
    var years: Range<Int> { (year-40)..<year }
}

struct DailyWeather: Decodable {
    struct Units: Decodable { let temperature_2m_max: String }
    struct Values: Decodable { let time: [String]; let temperature_2m_max: [Double?] }
    let daily_units: Units
    let daily: Values

    static func parse(_ data: Data) throws -> [String:Double] {
        let r = try JSONDecoder().decode(Self.self, from: data)
        guard r.daily_units.temperature_2m_max == "°C",
              r.daily.time.count == r.daily.temperature_2m_max.count else { throw ClimateError.invalid }
        var highs = [String:Double]()
        for (date, value) in zip(r.daily.time, r.daily.temperature_2m_max) {
            guard let v = value, (-100...70).contains(v) else { continue }
            guard highs.updateValue(v, forKey: date) == nil else { throw ClimateError.invalid }
        }
        return highs
    }
}

struct Archive: Codable {
    let city: City
    let year: Int
    let highs: [String:Double]
    func series(_ date: Day) -> [Double?] {
        date.years.map { date.exists(in: $0) ? highs[date.key($0)] : nil }
    }
}

struct Comparison: Codable, Equatable {
    let date: Day
    let forecast: Double
    let highs: [Double?]
    var present: [Double] { highs.compactMap { $0 } }
    var valid: Bool {
        date.exists(in: date.year) && highs.count == 40 && !present.isEmpty &&
        (present + [forecast]).allSatisfy { (-100...70).contains($0) }
    }
    var average: Double { present.reduce(0,+) / Double(present.count) }
    var delta: Double { forecast - average }
    var first: Int { date.year - 40 }
    var warmest: Int { highs.firstIndex(of: present.max())! }
    var coolest: Int { highs.firstIndex(of: present.min())! }
    var span: Double { max(1, present.map { abs($0-average) }.max() ?? 0) }
    func birthIndex(_ input: String) -> Int? {
        guard input.count == 4, let y = Int(input), date.years.contains(y) else { return nil }
        return y - first
    }
    static func stripe(at x: CGFloat, width: CGFloat) -> Int? {
        guard width > 0, x >= 0, x <= width else { return nil }
        return min(39, Int(40*x/width))
    }
}

enum Degrees {
    static func text(_ value: Double, signed: Bool = false, whole: Bool = false) -> String {
        let factor = whole ? 1.0 : 10.0
        let n = (abs(value)*factor + 1e-9).rounded() / factor
        let sign = n == 0 ? "" : value < 0 ? "−" : signed ? "+" : ""
        return sign + String(format: whole ? "%.0f°" : "%.1f°", n)
    }
}

struct SavedCity: Codable {
    let city: City
    var chart: Comparison?
    private var birthYear: String?
    var birth: String {
        get { birthYear ?? "" }
        set {
            let digits = newValue.filter { $0.isASCII && $0.isNumber }.prefix(4)
            birthYear = digits.isEmpty ? nil : String(digits)
        }
    }
    init(city: City, chart: Comparison? = nil) {
        self.city = city
        self.chart = chart
    }
    func selecting(_ city: City) -> Self {
        var next = SavedCity(city: city)
        next.birth = birth
        return next
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
    static func restore(_ text: String) -> Self? {
        guard var state = try? JSONDecoder().decode(Self.self, from: Data(text.utf8)), state.city.valid else { return nil }
        state.birth = state.birthYear ?? ""
        if state.chart?.valid != true { state.chart = nil }
        return state
    }
    func needsUpdate(_ now: Date) -> Bool { chart?.date != city.day(at: now) }
}
