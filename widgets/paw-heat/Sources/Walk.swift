import DockMagicKit
import SwiftUI
import Combine

@MainActor
final class Walk: ObservableObject {
    static let shared = Walk()
    @Published var prefs = Preferences()
    @Published var forecast: Forecast?
    @Published var now = Date()
    @Published var selection: Date?
    @Published var loading = false
    @Published var issue: String?
    @Published var searching = false
    @Published var matches: [Town] = []
    @Published var searchNote: String?
    @Published var storageIssue = false
    @Published var ready = false
    private var started = false
    private var saving = false
    private var dirty = false
    private var request = UUID()
    private var lookup = UUID()
    private let key = "paw-heat.settings"
    private var bag = Set<AnyCancellable>()
    private var demo = false
    var today: [Hour] { forecast?.day(now) ?? [] }
    var tomorrow: [Hour] { forecast?.day(now, offset: 1) ?? [] }
    var current: Hour? { today.first { $0.contains(now) } }
    var boundary: Date? {
        if let current { return current.date.addingTimeInterval(3600) }
        return forecast?.hours.first { $0.date > now }?.date
    }
    var chosen: Hour? {
        if let selection, let hit = (today + tomorrow).first(where: { $0.date == selection }) { return hit }
        return current
    }
    var next: Hour? {
        guard let current else { return nil }
        return prefs.limits.cooler(than: current, in: today + tomorrow)
    }
    var old: Bool {
        guard let t = prefs.updated else { return false }
        return issue != nil || now.timeIntervalSince(t) >= 7200 || t > now.addingTimeInterval(300)
    }
    var status: String? {
        if !ready { return "Loading" }
        if prefs.town == nil { return "Set town" }
        if current == nil { return loading ? "Loading" : (issue == "Offline" ? "Offline" : "Retry") }
        if old { return "Old data" }
        return nil
    }
    init() {
        DM.refreshes.filter { $0 == "paw-heat" }.receive(on: RunLoop.main).sink { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }.store(in: &bag)
    }
    static func preview(_ state: PreviewState?, _ example: String?) -> Walk {
        let m = Walk()
        m.demo = true
        m.ready = true
        if state == .empty { return m }
        m.prefs.town = Town(name: "Madrid", latitude: 40.4, longitude: -3.7, country: "Spain")
        if state == .loading { m.loading = true; return m }
        if state == .failed { m.issue = "Offline"; return m }
        let start = Date(timeIntervalSince1970: 1751320800)
        m.now = start.addingTimeInterval(example == "Evening" ? 19 * 3600 : 14 * 3600)
        if example == "Night" { m.now = start.addingTimeInterval(23 * 3600) }
        if example == "Saved forecast" { m.issue = "Offline" }
        if example == "Edit town" { m.matches = [Town(name:"Oslo",latitude:59.9,longitude:10.7,country:"Norway")]; m.prefs.draft = "Oslo" }
        m.prefs.updated = m.now.addingTimeInterval(m.issue == nil ? 0 : -10800)
        var list = [Hour]()
        for i in 0..<48 {
            let h = Double(i % 24)
            let heat = 24 + 7 * cos((h - 15) * .pi / 12) - Double(i / 24)
            let sun = max(0, 840 * cos((h - 13.5) * .pi / 14))
            list.append(Hour(date: start.addingTimeInterval(Double(i * 3600)), air: (10 * heat).rounded()/10, sun: sun.rounded(), daylight: (7...20).contains(h)))
        }
        m.forecast = Forecast(zone: TimeZone(identifier: "Europe/Madrid") ?? .gmt, hours: list)
        return m
    }
    func clockChanged() {
        guard !demo else { return }
        now = Date()
        if selection != nil && chosen?.date != selection { selection = nil }
    }
    func load() async {
        guard !demo, !started else { return }
        started = true
        do {
            if let text = try await DM.storageGet(key) {
                prefs = try Preferences.read(text)
                if let report = prefs.report { forecast = try? Forecast.parse(report) }
            }
        } catch {
            storageIssue = true
            started = false
            return
        }
        storageIssue = false
        ready = true
        clockChanged()
        if current == nil || old { await refresh() }
    }
    func save() {
        guard ready, !demo else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, try prefs.encoded())
                    storageIssue = false
                } catch { storageIssue = true }
            }
            saving = false
        }
    }
    func type(_ text: String) {
        lookup = UUID()
        searching = false
        matches = []
        searchNote = nil
        prefs.draft = String(decoding: text.utf8.prefix(1900), as: UTF8.self)
        save()
    }
    func search() async {
        guard !searching, ready else { return }
        guard let url = Town.search(prefs.draft) else {
            searchNote = "Enter at least two letters and keep the town name short."
            return
        }
        let token = UUID()
        lookup = token
        searching = true
        matches = []
        searchNote = nil
        defer { if lookup == token { searching = false } }
        do {
            let response = try await DM.http(url)
            guard lookup == token else { return }
            guard response.status == 200, !response.truncated else { throw Forecast.Problem.invalid }
            matches = try Town.matches(response.text)
            if matches.isEmpty { searchNote = "No matches. Try another spelling or add the country." }
        } catch {
            guard lookup == token else { return }
            searchNote = Self.message(error) + ". Check your connection and town lookup access."
        }
    }
    static func message(_ error: Error) -> String {
        if case DMError.offline = error { return "Offline" }
        if case DMError.permissionDenied = error { return "Network access needed" }
        return "Data unavailable"
    }
    func change(_ town: Town?) {
        request = UUID()
        lookup = UUID()
        loading = false
        searching = false
        matches = []
        selection = nil
        searchNote = nil
        issue = nil
        forecast = nil
        prefs.replace(town)
        save()
        if town != nil { Task { await refresh() } }
    }
    func refresh() async {
        guard !demo, ready, !loading, let place = prefs.town else { return }
        clockChanged()
        let token = UUID()
        request = token
        loading = true
        defer { if request == token { loading = false } }
        do {
            let r = try await DM.http(place.url)
            guard token == request else { return }
            guard r.status == 200, !r.truncated else { throw Forecast.Problem.invalid }
            let values = try Forecast.parse(r.text)
            clockChanged()
            guard values.day(now).contains(where: { $0.contains(now) }), !values.day(now, offset: 1).isEmpty
            else { throw Forecast.Problem.invalid }
            forecast = values
            prefs.report = r.text
            prefs.updated = now
            issue = nil
            save()
        } catch {
            guard token == request else { return }
            issue = Self.message(error)
            DM.retryRefresh("paw-heat")
        }
    }
}
