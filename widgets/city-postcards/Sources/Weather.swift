import Foundation
import SwiftUI
import DockMagicKit
import Combine

struct Place: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let country: String?
    let country_code: String?
    let admin1: String?
    let latitude: Double
    let longitude: Double
    let timezone: String
    var zone: TimeZone { TimeZone(identifier: timezone) ?? .gmt }
    var region: String {
        [admin1 == name ? nil : admin1, country ?? country_code].compactMap { $0 }.joined(separator: ", ")
    }
    func shortName(_ limit: Int) -> String {
        if name.count <= limit { return name }
        let parts = name.split(whereSeparator: { $0 == "-" || $0 == " " })
        if parts.count > 1 {
            let initials = parts.dropLast().map { String($0.prefix(1)) + "." }.joined()
            let short = initials + " " + parts.last!
            if short.count <= limit { return short }
        }
        return String(name.prefix(max(1,limit-1))) + "…"
    }
    var valid: Bool {
        !name.isEmpty && (-90...90).contains(latitude) && (-180...180).contains(longitude)
        && TimeZone(identifier: timezone) != nil
    }
    func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = pattern
        return f.string(from: date)
    }
    func day(_ date: Date) -> String { format(date, "yyyy-MM-dd") }
    func clock(_ date: Date) -> String { format(date,"HH:mm") }
    var forecastURL: String {
        let tz = timezone.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "auto"
        return "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&timezone=\(tz)&forecast_days=6"
    }
    static func searchURL(_ name: String) -> String {
        let term = name.trimmingCharacters(in: .whitespacesAndNewlines).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(term)&count=8&language=en&format=json"
    }
    static func parse(_ data: Data) throws -> [Place] {
        struct Entry: Decodable {
            let place: Place?
            init(from decoder: Decoder) throws { place = try? Place(from: decoder) }
        }
        struct Reply: Decodable { let results: [Entry]? }
        var seen = Set<Int>()
        return try (JSONDecoder().decode(Reply.self, from: data).results ?? []).compactMap(\.place)
            .filter { $0.valid && seen.insert($0.id).inserted }
    }
}

enum Sky: String {
    case clear = "Clear", fair = "Mostly clear", partly = "Partly cloudy", cloudy = "Overcast"
    case fog = "Fog", drizzle = "Drizzle", rain = "Rain", snow = "Snow", showers = "Showers"
    case freezing = "Freezing rain", thunder = "Thunderstorms", unknown = "Unavailable"
    init(_ code: Int) {
        switch code {
        case 0: self = .clear
        case 1: self = .fair
        case 2: self = .partly
        case 3: self = .cloudy
        case 45,48: self = .fog
        case 51...55: self = .drizzle
        case 56,57,66,67: self = .freezing
        case 61...65: self = .rain
        case 71...77,85,86: self = .snow
        case 80...82: self = .showers
        case 95,96,99: self = .thunder
        default: self = .unknown
        }
    }
    var wet: Bool { [.drizzle,.freezing,.rain,.showers,.thunder].contains(self) }
    func icon(_ night: Bool = false) -> String {
        switch self {
        case .clear: return night ? "moon.stars.fill" : "sun.max.fill"
        case .fair,.partly: return night ? "cloud.moon.fill" : "cloud.sun.fill"
        case .cloudy: return "cloud.fill"
        case .fog: return "cloud.fog.fill"
        case .drizzle: return "cloud.drizzle.fill"
        case .freezing: return "cloud.sleet.fill"
        case .snow: return "cloud.snow.fill"
        case .thunder: return "cloud.bolt.rain.fill"
        case .unknown: return "questionmark.circle"
        default: return "cloud.rain.fill"
        }
    }
}
struct Outlook: Codable {
    let date: String
    let code: Int?
    let high, low: Int?
    let rise, set: String?
    var weekday: String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = .gmt
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from:date) else { return "—" }
        f.dateFormat = "EEE"
        return f.string(from:d)
    }
}
struct Report: Codable {
    let temp, code: Int
    let daylight: Bool
    let days: [Outlook]
    let fetched: Date
    static func rounded(_ x: Double?) -> Int? {
        guard let x, (-120...80).contains(x) else { return nil }
        return Int(x.rounded())
    }
    static func parse(_ data: Data, at time: Date = Date()) throws -> Report {
        struct Current: Decodable { let temperature_2m: Double?, weather_code, is_day: Int }
        struct Daily: Decodable {
            let time: [String], weather_code: [Int?], temperature_2m_min,temperature_2m_max: [Double?]
            let sunrise, sunset: [String?]
        }
        struct Reply: Decodable { let current: Current, daily: Daily }
        let result = try JSONDecoder().decode(Reply.self, from:data)
        let c = result.current, d = result.daily
        guard let t = rounded(c.temperature_2m), (0...1).contains(c.is_day),
              d.time.count >= 5, [d.weather_code.count,d.temperature_2m_min.count,d.temperature_2m_max.count,d.sunrise.count,d.sunset.count].allSatisfy({ $0 == d.time.count }) else { throw URLError(.cannotParseResponse) }
        let days = d.time.indices.map { i in
            Outlook(date:d.time[i],code:d.weather_code[i],high:rounded(d.temperature_2m_max[i]),
                    low:rounded(d.temperature_2m_min[i]),rise:d.sunrise[i],set:d.sunset[i])
        }
        guard days.allSatisfy({ $0.weekday != "—" }), d.time == Array(Set(d.time)).sorted() else { throw URLError(.badServerResponse) }
        return Report(temp:t,code:c.weather_code,daylight:c.is_day == 1,days:days,fetched:time)
    }
}

struct Card: Codable, Identifiable {
    let place: Place
    var report: Report?
    var id: Int { place.id }
    var sky: Sky { Sky(report?.code ?? -1) }
    var degrees: String { report.map { "\($0.temp)°" } ?? "—" }
    // Combine simultaneous refreshes from multiple tiles, keeping the host schedule.
    func needsFetch(at now: Date) -> Bool {
        guard let report else { return true }
        let age = now.timeIntervalSince(report.fetched)
        return age < 0 || age >= 60
    }
    func minutes(_ now: Date) -> Int { max(0,Int(now.timeIntervalSince(report?.fetched ?? now)/60)) }
    func age(_ now: Date) -> String {
        let n = minutes(now)
        if n == 0 { return "just now" }
        return n < 60 ? "\(n) min ago" : n < 1440 ? "\(n/60) hr ago" : "\(n/1440) d ago"
    }
    func forecast(_ now: Date) -> [Outlook] {
        let today = place.day(now)
        return Array((report?.days ?? []).filter { $0.date >= today }.prefix(5))
    }
    func night(_ now: Date) -> Bool {
        let day = place.day(now), clock = place.clock(now)
        if let d = report?.days.first(where: { $0.date == day }),
           let rise = d.rise, let set = d.set, rise < set, rise.hasPrefix(day), set.hasPrefix(day) {
            let current = day + "T" + clock
            return current < rise || current >= set
        }
        if let report, minutes(now) < 720 { return !report.daylight }
        return clock < "06:00" || clock >= "18:00"
    }
}
struct Deck: Codable {
    var cards: [Card] = []
    var selected: Int?
    var top: Card? { cards.first { $0.id == selected } ?? cards.first }
    var index: Int { cards.firstIndex { $0.id == selected } ?? 0 }
    mutating func step(_ delta: Int) {
        guard !cards.isEmpty else { return }
        selected = cards[(index + delta % cards.count + cards.count) % cards.count].id
    }
    mutating func add(_ place: Place) {
        guard place.valid else { return }
        if !cards.contains(where: { $0.id == place.id }) { cards.append(Card(place:place)) }
        selected = place.id
    }
    mutating func remove(_ id: Int) {
        if top?.id == id { step(1) }
        cards.removeAll { $0.id == id }
        selected = top?.id
    }
    mutating func move(_ id: Int, to index: Int) {
        guard let from = cards.firstIndex(where: { $0.id == id }) else { return }
        let item = cards.remove(at:from)
        cards.insert(item,at:min(max(index,0),cards.count))
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func restore(_ string: String?) throws -> Deck {
        guard let string else { return Deck() }
        var deck = try JSONDecoder().decode(Deck.self,from:Data(string.utf8))
        var ids = Set<Int>()
        deck.cards = deck.cards.filter { $0.place.valid && ids.insert($0.id).inserted }
        deck.selected = deck.top?.id
        return deck
    }
}

@MainActor
final class PostOffice: ObservableObject {
    static let shared = PostOffice()
    @Published var deck = Deck()
    @Published var ready = false
    @Published var storageError = false
    @Published var failed = Set<Int>()
    @Published var loading = Set<Int>()
    @Published var query = ""
    @Published var results: [Place] = []
    @Published var searchStatus = ""
    private var restoring = false
    private var writing = false
    private var dirty = false
    private let key = "postcards.deck.v1"

    @Published var linkFailed = false
    func source() {
        Task {
            do {
                try await DM.openURL("https://open-meteo.com/")
                linkFailed = false
            } catch { linkFailed = true }
        }
    }

    func refresh() async {
        if !ready {
            guard !restoring else { return }
            restoring = true
            defer { restoring = false }
            do {
                deck = try Deck.restore(try await DM.storageGet(key))
                ready = true
                storageError = false
            } catch { storageError = true; return }
        }
        let queue = Array(deck.cards.dropFirst(deck.index)) + Array(deck.cards.prefix(deck.index))
        for queued in queue {
            guard let card = deck.cards.first(where: { $0.id == queued.id }) else { continue }
            if failed.contains(card.id) || card.needsFetch(at:.now) {
                await fetch(card.place)
            }
        }
    }
    func save() {
        guard ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key,try deck.encoded())
                    storageError = false
                } catch { storageError = true }
            }
        }
    }
    func fetch(_ place: Place) async {
        let id = place.id
        guard deck.cards.contains(where: { $0.id == id }), loading.insert(id).inserted else { return }
        defer { loading.remove(id) }
        do {
            let response = try await DM.http(place.forecastURL)
            guard response.status == 200 else { throw URLError(.badServerResponse) }
            let report = try Report.parse(response.body)
            guard let i = deck.cards.firstIndex(where: { $0.id == id }) else { return }
            deck.cards[i].report = report
            failed.remove(id)
            save()
        } catch {
            guard deck.cards.contains(where: { $0.id == id }) else { return }
            failed.insert(id)
            DM.retryRefresh("city-postcards")
        }
    }
    func search(_ text: String) async {
        results = []
        let q = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard q.count >= 2 else { searchStatus = q.isEmpty ? "" : "Enter at least two letters."; return }
        searchStatus = "Searching…"
        do {
            try await Task.sleep(for:.milliseconds(380))
            try Task.checkCancellation()
            let response = try await DM.http(Place.searchURL(q))
            guard response.status == 200 else { throw URLError(.badServerResponse) }
            let matches = try Place.parse(response.body)
            guard !Task.isCancelled, query == text else { return }
            results = matches
            searchStatus = matches.isEmpty ? "No matches. Try another spelling." : ""
        } catch {
            if !Task.isCancelled && query == text { searchStatus = "Search unavailable. Check your connection." }
        }
    }
}
