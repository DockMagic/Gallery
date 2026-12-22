import DockMagicKit
import SwiftUI
import Combine

@MainActor final class WeatherStore: ObservableObject {
    static let shared = WeatherStore()
    @Published private(set) var saved: SavedCity?
    @Published private(set) var busy = false
    @Published private(set) var issue: String?
    @Published var editing = false
    @Published var query = "" {
        didSet {
            if oldValue != query {
                searchID = UUID()
                searching = false
                cities = []
                searchIssue = nil
            }
        }
    }
    var birth: String { saved?.birth ?? "" }
    func setBirth(_ input: String) {
        guard var current = saved else { return }
        current.birth = input
        if current.birth != birth { save(current) }
    }
    @Published private(set) var cities = [City]()
    @Published private(set) var searching = false
    @Published private(set) var searchIssue: String?
    private var searchID = UUID()
    private var initialized = false
    private var requestID = UUID()
    private var subscriptions = Set<AnyCancellable>()
    private let key = "then-now-city-v1"
    private let cache = "then-now-archive.json"
    private var write: Task<Void, Never>?

    private init() {
        DM.refreshes.filter { $0 == "then-and-now" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.load() } }.store(in: &subscriptions)
    }

    func load() async {
        if !initialized {
            initialized = true
            let id = requestID
            if let text = try? await DM.storageGet(key), requestID == id {
                saved = SavedCity.restore(text)
            }
        }
        guard let current = saved, !busy, current.needsUpdate(.now) else { return }
        await update(current.city)
    }

    private func save(_ state: SavedCity) {
        saved = state
        let previous = write
        write = Task { [key] in
            await previous?.value
            if let text = state.encoded { try? await DM.storageSet(key, text) }
        }
    }

    func choose(_ city: City) {
        editing = false
        query = ""
        if saved?.city == city, saved?.chart != nil, issue == nil {
            Task { await load() }
            return
        }
        requestID = UUID()
        if saved?.city != city { save(saved?.selecting(city) ?? SavedCity(city: city)) }
        issue = nil
        busy = true
        Task { await update(city) }
    }

    func search() {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term.count >= 2 else { searchIssue = "Enter at least two characters."; return }
        guard !searching else { return }
        let id = UUID()
        searchID = id
        searching = true
        searchIssue = nil
        cities = []
        Task {
            defer { if id == searchID { searching = false } }
            do {
                let data = try await fetch(City.searchURL(term))
                guard id == searchID else { return }
                cities = try City.matches(data)
                if cities.isEmpty { searchIssue = "No cities found. Try another spelling." }
            } catch {
                if id == searchID { searchIssue = message(error, "City search failed. Please try again.") }
            }
        }
    }

    private func message(_ error: Error, _ fallback: String) -> String {
        if case DMError.offline = error { return "You’re offline. Check your connection." }
        if case DMError.permissionDenied = error { return "Allow network access to load weather." }
        if case DMError.tooMany = error { return "Request limit reached. Try again later." }
        return fallback
    }

    private func fetch(_ url: String) async throws -> Data {
        let result = try await DM.http(url)
        guard result.status == 200, !result.truncated else { throw ClimateError.unavailable }
        return result.body
    }

    private func history(_ city: City, _ day: Day) async throws -> [Double?] {
        // The same 40 calendar years serve every date until New Year.
        if let data = try? await DM.dataGet(cache),
           let a = try? JSONDecoder().decode(Archive.self, from: data),
           a.city == city, a.year == day.year {
            let series = a.series(day)
            if series.compactMap({ $0 }).count == day.years.filter({ day.exists(in: $0) }).count { return series }
        }
        let data = try await fetch(city.archiveURL(day.year))
        let archive = Archive(city: city, year: day.year, highs: try DailyWeather.parse(data))
        let series = archive.series(day)
        guard series.contains(where: { $0 != nil }) else { throw ClimateError.unavailable }
        if saved?.city == city, let encoded = try? JSONEncoder().encode(archive) {
            try? await DM.dataSet(cache, encoded)
        }
        return series
    }

    private func update(_ city: City) async {
        guard saved?.city == city else { return }
        let id = UUID()
        requestID = id
        busy = true
        issue = nil
        defer { if id == requestID { busy = false } }
        do {
            let date = city.day(at: .now)
            let data = try await fetch(city.forecastURL)
            guard requestID == id else { return }
            guard let high = try DailyWeather.parse(data)[date.key(date.year)] else { throw ClimateError.unavailable }
            let series = try await history(city, date)
            guard requestID == id else { return }
            let comparison = Comparison(date: date, forecast: high, highs: series)
            guard comparison.valid, city.day(at: .now) == date else { throw ClimateError.invalid }
            // Read the latest selection in case the year changed during the request.
            guard var current = saved, current.city == city else { return }
            current.chart = comparison
            save(current)
        } catch {
            guard requestID == id else { return }
            issue = message(error, "Weather unavailable. Try again later.")
            DM.retryRefresh("then-and-now")
        }
    }
}
