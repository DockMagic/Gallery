import Foundation

enum Market: String, Codable, CaseIterable {
    case germany = "Germany", austria = "Austria"

    private static let berlin = localCalendar("Europe/Berlin")
    private static let vienna = localCalendar("Europe/Vienna")
    private static func localCalendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }
    var calendar: Calendar { self == .germany ? Self.berlin : Self.vienna }

    func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = calendar.timeZone
        f.dateFormat = pattern
        return f.string(from: date)
    }

    func hour(_ date: Date) -> String {
        let h = calendar.component(.hour, from: date)
        let repeats = [-3600.0,3600.0].contains { calendar.component(.hour, from: date.addingTimeInterval($0)) == h }
        return format(date, repeats ? "HH:mm z" : "HH:mm")
    }

    func days(_ now: Date) -> [[Date]] {
        let start = calendar.startOfDay(for: now)
        return [0,1].map { index in
            let a = calendar.date(byAdding: .day, value: index, to: start)!
            let b = calendar.date(byAdding: .day, value: 1, to: a)!
            return (0..<Int(b.timeIntervalSince(a)/3600)).map { a.addingTimeInterval(Double($0)*3600) }
        }
    }

    func url(_ now: Date) -> String {
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 2, to: start)!
        let host = self == .germany ? "de" : "at"
        return "https://api.awattar.\(host)/v1/marketdata?start=\(Int(start.timeIntervalSince1970)*1000)&end=\(Int(end.timeIntervalSince1970)*1000)"
    }
}

struct Feed: Decodable {
    struct Row: Decodable {
        let start_timestamp, end_timestamp: Int64
        let marketprice: Double
        let unit: String
    }
    let data: [Row]

    static func parse(_ bytes: Data, hours: [Date]) throws -> [Date: Double] {
        let rows = try JSONDecoder().decode(Feed.self, from: bytes).data
        let allowed = Set(hours)
        var values = [Date: Double]()
        for row in rows {
            let date = Date(timeIntervalSince1970: Double(row.start_timestamp)/1000)
            guard allowed.contains(date) else { continue }
            guard row.unit.lowercased() == "eur/mwh",
                  row.end_timestamp == row.start_timestamp + 3600000,
                  abs(row.marketprice) <= 100000 else { throw Failure.invalid }
            let cents = row.marketprice / 10
            if let old = values[date], old != cents { throw Failure.invalid }
            values[date] = cents
        }
        return values
    }
    enum Failure: Error { case invalid }
}

struct Tariff: Codable {
    var extra = "0"
    var tax = "0"
    static func number(_ input: String) -> Double? {
        let string = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard string.allSatisfy({ "0123456789.".contains($0) }), let n = Double(string),
              (0...100).contains(n) else { return nil }
        return n
    }
    var valid: Bool { Self.number(extra) != nil && Self.number(tax) != nil }
    func adjusted(_ cents: Double) -> Double {
        (cents + (Self.number(extra) ?? 0)) * (1 + (Self.number(tax) ?? 0)/100)
    }
}

struct AlertPlan: Codable, Equatable {
    let market: Market
    let start: Date
    let length: Int
}

struct Book: Codable {
    var market = Market.germany
    var length = 3
    var start: Date?
    var reminder: AlertPlan?
    var tariffs = [Market: Tariff]()
    var prices = [Market: [Date: Double]]()
    var fetched = [Market: Date]()
    var tariff: Tariff {
        get { tariffs[market] ?? Tariff() }
        set { tariffs[market] = newValue }
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func restore(_ string: String) -> Book {
        guard var saved = try? JSONDecoder().decode(Book.self, from: Data(string.utf8)) else { return Book() }
        saved.length = min(24, max(1, saved.length))
        return saved
    }
}

struct Schedule {
    let market: Market
    let fetched: Date?
    let days: [[Date]]
    let now: Date
    let length: Int
    let rates: [Date: Double]
    let current: Date
    let averages: [Date: Double]
    let best: Date?
    let selected: Date?
    let low, high: Double

    init(_ book: Book, now: Date) {
        self.now = now
        market = book.market
        fetched = book.fetched[book.market]
        length = book.length
        days = book.market.days(now)
        let hours = days.flatMap { $0 }
        current = hours.last(where: { $0 <= now })!
        let raw = book.prices[book.market] ?? [:]
        let tariff = book.tariff
        let prices = raw.filter { hours.contains($0.key) }.mapValues { tariff.valid ? tariff.adjusted($0) : $0 }
        rates = prices
        low = prices.values.min() ?? 0
        high = prices.values.max() ?? 0
        var means = [Date: Double]()
        var cheapest: Date?
        for i in hours.indices where hours[i] > now && i + book.length <= hours.count {
            let values = hours[i..<(i+book.length)].compactMap { prices[$0] }
            guard values.count == book.length else { continue }
            let mean = values.reduce(0,+) / Double(book.length)
            means[hours[i]] = mean
            if cheapest == nil || mean < means[cheapest!]! - 0.0000001 { cheapest = hours[i] }
        }
        averages = means
        best = cheapest
        selected = book.start.flatMap { means[$0] != nil ? $0 : nil } ?? cheapest
    }

    func level(_ price: Double) -> Double {
        high > low ? max(0,min(1,(price-low)/(high-low))) : 0.5
    }
    func nearest(_ date: Date, on day: [Date]) -> Date? {
        day.filter { averages[$0] != nil }.min { abs($0.timeIntervalSince(date)) < abs($1.timeIntervalSince(date)) }
    }
    func span(_ date: Date) -> String {
        let end = date.addingTimeInterval(Double(length)*3600)
        let label = market.calendar.isDate(date, inSameDayAs: now) ? "Today" : "Tomorrow"
        let next = market.calendar.isDate(date, inSameDayAs: end) ? "" : " +1"
        return "\(label)  \(market.hour(date))–\(market.hour(end))\(next)"
    }
}

func priceText(_ n: Double, digits: Int = 2) -> String {
    let factor = pow(10.0, Double(digits))
    let rounded = (n*factor).rounded()/factor
    return String(format: "%.*f", digits, rounded == 0 ? 0 : rounded).replacingOccurrences(of: "-", with: "−")
}

extension Schedule {
    // Keep the grabbed hour under the pointer, even across midnight or a clock change.
    func snap(day: Int, column: Int, grip: Int) -> Date? {
        let target = days[day][0].addingTimeInterval(Double(column-grip)*3600)
        if day == 1 && grip > column {
            return nearest(target, on: days[0]+days[1])
        }
        return nearest(target, on: days[day])
    }
}

extension Date {
    static var minuteStart: Date {
        Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970/60)*60)
    }
}
