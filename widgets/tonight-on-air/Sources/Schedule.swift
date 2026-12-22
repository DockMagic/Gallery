import Foundation
import Combine
import DockMagicKit

struct Series: Codable, Identifiable {
    let id: Int
    let name: String
    var premiered: String?
    var genres: [String]?
}
struct Match: Decodable { let show: Series }
struct Episode: Codable {
    let season: Int
    let number: Int?
    let airdate: String?
    var label: String { "Season \(season) · Episode " + (number.map(String.init) ?? "pending") }
    func date(_ zone: TimeZone = .current) -> Date? {
        guard let airdate, airdate.count == 10 else { return nil }
        let p = airdate.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let parts = DateComponents(year:p[0],month:p[1],day:p[2])
        return parts.isValidDate(in: cal) ? cal.date(from:parts) : nil
    }
    func days(_ now: Date, zone: TimeZone = .current) -> Int? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        guard let d = date(zone) else { return nil }
        return cal.dateComponents([.day], from:cal.startOfDay(for:now), to:d).day
    }
}
struct Channel: Codable, Identifiable {
    var show: Series
    var id: Int { show.id }
    var episodes: [Episode] = []
    var updated: Date?
    var failed = false
    func next(_ now: Date) -> Episode? { episodes.first { ($0.days(now) ?? -1) >= 0 } }
    static func upcoming(_ list: [Episode], _ now: Date) -> [Episode] {
        let sorted = list.filter { ($0.days(now) ?? -1) >= 0 }.sorted {
            ($0.airdate ?? "", $0.season, $0.number ?? Int.max) < ($1.airdate ?? "", $1.season, $1.number ?? Int.max)
        }
        var seen = Set<String>()
        return Array(sorted.filter { seen.insert($0.airdate ?? "").inserted }.prefix(31))
    }
}
struct Guide: Codable {
    var channels: [Channel] = []
    var alerts = true
    var pending: [String:String] = [:]
    var query = ""
    func lineup(_ now: Date) -> [Channel] {
        channels.sorted {
            ($0.next(now)?.airdate ?? "~", $0.show.name) < ($1.next(now)?.airdate ?? "~", $1.show.name)
        }
    }
    func reminders(_ now: Date) -> [String:String] {
        var result = [String:[String]]()
        guard alerts else { return [:] }
        for channel in channels {
            for e in channel.episodes {
                guard let at = Self.morning(e.airdate), at > now, at.timeIntervalSince(now) < 30*86400 else { continue }
                result[e.airdate!, default:[]].append(channel.show.name + " · " + e.label)
            }
        }
        return result.mapValues { $0.joined(separator:"\n") }
    }
    static func morning(_ day: String?) -> Date? {
        guard let date = Episode(season:0,number:nil,airdate:day).date() else { return nil }
        return Calendar.current.date(bySettingHour:8,minute:0,second:0,of:date)
    }
    static func searchURL(_ term: String) -> String {
        "https://api.tvmaze.com/search/shows?q=" + (term.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "")
    }
}

@MainActor final class Receiver: ObservableObject {
    static let shared = Receiver()
    @Published var guide = Guide()
    @Published var ready = false
    @Published var busy = false
    @Published var results: [Series]?
    @Published var searching = false
    @Published var error = ""
    @Published var alertError = false
    @Published var saveError = false
    @Published var selected: Int?
    private var saving = false, dirty = false
    private var handlingAlerts = false, repeatAlerts = false
    private var searchID = 0
    private let key = "air.guide"
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(guide)
                    try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                    saveError = false
                } catch { saveError = true }
            }
            saving = false
        }
    }
    func tune(_ value: String) {
        guide.query = value
        searchID += 1
        searching = false
        results = nil
        error = ""
        save()
    }
    func search() {
        let term = guide.query.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        tune(term)
        let token = searchID
        searching = true
        Task {
            do {
                let r = try await DM.http(Guide.searchURL(term))
                guard token == searchID else { return }
                guard r.status == 200 else { throw URLError(.badServerResponse) }
                results = try JSONDecoder().decode([Match].self,from:r.body).map(\.show)
            } catch {
                guard token == searchID else { return }
                self.error = "Search unavailable. Check access and retry."
            }
            searching = false
        }
    }
    func add(_ show: Series) {
        guard !guide.channels.contains(where: { $0.id == show.id }) else { return }
        guide.channels.append(Channel(show:show))
        selected = show.id
        tune("")
        Task { await refresh(only:show.id) }
    }
    func remove(_ id: Int) {
        guide.channels.removeAll { $0.id == id }
        if selected == id { selected = nil }
        save()
        reconcile()
    }
    func refresh(only: Int? = nil) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if !ready {
            do {
                if let raw = try await DM.storageGet(key) {
                    guide = try JSONDecoder().decode(Guide.self,from:Data(raw.utf8))
                }
                ready = true
                error = ""
            } catch {
                self.error = "Could not load your list."
                DM.retryRefresh("tonight-on-air")
                return
            }
        }
        for ch in guide.channels where only == nil || only == ch.id {
            do {
                let r = try await DM.http("https://api.tvmaze.com/shows/\(ch.id)/episodes")
                guard r.status == 200, !r.truncated else { throw URLError(.badServerResponse) }
                let list = try JSONDecoder().decode([Episode].self,from:r.body)
                guard let i = guide.channels.firstIndex(where: { $0.id == ch.id }) else { continue }
                guide.channels[i] = Channel(show:ch.show,episodes:Channel.upcoming(list,Date()),updated:Date())
            } catch {
                if let i = guide.channels.firstIndex(where: { $0.id == ch.id }) { guide.channels[i].failed = true }
                DM.retryRefresh("tonight-on-air")
            }
            save()
        }
        reconcile()
    }
    func reconcile() {
        repeatAlerts = true
        guard !handlingAlerts else { return }
        handlingAlerts = true
        Task {
            while repeatAlerts {
                repeatAlerts = false
                let target = guide.reminders(Date())
                alertError = false
                for day in guide.pending.keys.sorted() where target[day] == nil {
                    do {
                        if (Guide.morning(day) ?? .distantPast) > Date() {
                            try await DM.cancelNotification(id:"air-"+day)
                        }
                        guide.pending[day] = nil
                    } catch { alertError = true }
                }
                for day in target.keys.sorted() where target[day] != guide.pending[day] {
                    guard let at = Guide.morning(day), let body = target[day], !repeatAlerts else { break }
                    do {
                        try await DM.scheduleNotification(id:"air-"+day,title:"Airing today",body:body,at:at)
                        guide.pending[day] = body
                    } catch DMError.tooMany {
                        alertError = true
                        DM.retryRefresh("tonight-on-air")
                        break
                    } catch { alertError = true; break }
                }
                save()
            }
            handlingAlerts = false
        }
    }
}
