import DockMagicKit
import SwiftUI
import Combine

@MainActor
final class SwellStore: ObservableObject {
    static let shared = SwellStore()
    @Published private(set) var book = Logbook()
    @Published var loading = Set<Int>()
    @Published var issues = [Int:String]()
    @Published var restored = false
    @Published var storageProblem = false
    @Published var query = ""
    @Published var matches = [Beach]()
    @Published var searchMessage = ""
    @Published var searching = false
    private var restoring = false
    private var writing = false
    private var dirty = false
    private let key = "swell-window.v1"
    private var subscription: AnyCancellable?

    init() {
        subscription = DM.refreshes.filter { $0 == "swell-window" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.refresh() } }
    }
    func refresh() async {
        if !restored {
            guard !restoring else { return }
            restoring = true
            defer { restoring = false }
            do {
                if let raw = try await DM.storageGet(key), !raw.isEmpty { book = try Logbook.read(raw) }
                restored = true
                storageProblem = false
            } catch {
                storageProblem = true
                return
            }
        }
        for place in book.beaches { await load(place) }
    }
    func change(_ edit: (inout Logbook) -> Void) {
        guard restored else { return }
        edit(&book)
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, book.encoded())
                    storageProblem = false
                } catch { storageProblem = true }
            }
        }
    }
    func select(_ beach: Beach) {
        change { _ = $0.choose(beach) }
        guard beach.id == book.selected else { return }
        clearSearch()
        if Date().timeIntervalSince(book.reading?.fetched ?? .distantPast) > 3600 || issues[beach.id] != nil {
            Task { await load(beach) }
        }
    }
    func remove(_ beach: Beach) {
        issues[beach.id] = nil
        change { $0.remove(beach.id) }
    }
    private func get(_ url: String) async throws -> Data {
        let response = try await DM.http(url)
        guard response.status == 200, !response.truncated else { throw FetchIssue.unavailable }
        return Data(response.text.utf8)
    }
    func load(_ place: Beach) async {
        let id = place.id
        guard book.beaches.contains(place), loading.insert(id).inserted else { return }
        defer { loading.remove(id) }
        do {
            let water = try await get(place.url(marine: true))
            let air = try await get(place.url(marine: false))
            let forecast = try Forecast.parse(water, air, now: .now)
            guard book.beaches.contains(place) else { return }
            issues[id] = nil
            change { $0.forecasts[id] = forecast }
        } catch {
            guard book.beaches.contains(place) else { return }
            issues[id] = Self.message(error)
            DM.retryRefresh("swell-window")
        }
    }
    static func message(_ error: Error) -> String {
        switch error {
        case DMError.offline: return "Offline"
        case DMError.permissionDenied: return "Network access denied"
        case FetchIssue.incomplete: return "Missing coastal data"
        default: return "Update failed"
        }
    }
    func clearSearch() {
        query = ""
        matches = []
        searchMessage = ""
    }
    func search() async {
        guard !searching else { return }
        matches = []
        guard let url = Beach.searchURL(query) else {
            searchMessage = "Enter at least two letters."
            return
        }
        searching = true
        searchMessage = ""
        defer { searching = false }
        do {
            let data = try await get(url)
            guard url == Beach.searchURL(query) else { return }
            matches = try Beach.results(data)
            if matches.isEmpty { searchMessage = "No towns found. Try another spelling." }
        } catch { searchMessage = Self.message(error) + ". Try again." }
    }
}

// Fixed dates and readings are used only by the gallery and layout renderer.
enum PrintSample {
    static let coast = Beach(id: 1, name: "Kamakura", admin1: "Kanagawa", country: "Japan", latitude: 35.31, longitude: 139.54, timezone: "Asia/Tokyo")
    static let now = Date(timeIntervalSince1970: 1781222400 + 780)
    static func book(_ state: PreviewState?, _ example: String?) -> Logbook {
        var log = Logbook()
        guard state != .empty else { return log }
        log.choose(coast)
        guard state != .failed && state != .loading else { return log }
        if example == "Offshore · feet" { log.unit = .feet }
        let start = coast.calendar.startOfDay(for: now)
        let hours = (0..<72).map { i -> Hour in
            let x = Double(i)
            let h = 1.6 + 0.74 * sin(x/6 - 0.9) + 0.32 * cos(x/2.35)
            let p = 9.5 + 2.9 * cos(x/5 - 0.6) + sin(x/2)
            let s = example == "Offshore · feet" ? 3.8 : example == "Short period" ? 0.4 : 1.35 + 0.42 * sin(x/8)
            return Hour(date: start.addingTimeInterval(x*3600), height: example == "Offshore · feet" ? h + 2.4 : h, period: p,
                        swell: s, spacing: example == "Short period" ? 4.5 : 11.2, bearing: 206, wind: 16 + 9*sin(x/4-2), windFrom: 42)
        }
        log.forecasts[coast.id] = Forecast(fetched: now, hours: hours)
        return log
    }
}
