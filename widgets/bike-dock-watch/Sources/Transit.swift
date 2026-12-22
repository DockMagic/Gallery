import Foundation
import CoreFoundation
import Combine
import DockMagicKit

struct Network: Identifiable, Codable, Equatable {
    var id: String
    var city: String
    var country: String
    var name: String
    var region: String { Locale(identifier: "en").localizedString(forRegionCode: country) ?? country }
    func detail(in group: [Network]) -> String {
        guard group.count > 1, let i = group.firstIndex(where: { $0.id == id }) else { return region }
        return "\(region) · Network \(i+1) of \(group.count)"
    }
}

struct Station: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    var latitude: Double
    var longitude: Double
    var bikes: Int?
    var slots: Int?
    var stamp: String? = nil
    var closed = false
    var mapped: Bool { (-90...90).contains(latitude) && (-180...180).contains(longitude) }
    var counts: String {
        if closed { return "Station closed" }
        return "\(bikes.map(String.init) ?? "—") \(bikes == 1 ? "bike" : "bikes") · \(slots.map(String.init) ?? "—") \(slots == 1 ? "slot" : "slots")"
    }
    var date: Date? {
        guard var value = stamp else { return nil }
        if value.hasSuffix("+00:00Z") { value.removeLast(7); value += "Z" }
        if let point = value.firstIndex(of: "."), let end = value[point...].firstIndex(where: { "Z+-".contains($0) }) {
            value.removeSubrange(point..<end)
        }
        return try? Date(value, strategy: .iso8601)
    }
    func stale(_ now: Date) -> Bool {
        guard let date else { return stamp != nil }
        return !(-300...900).contains(now.timeIntervalSince(date))
    }
}

func matches(_ text: String, _ search: String) -> Bool {
    let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
    return term.isEmpty || text.range(of: term, options: [.caseInsensitive, .diacriticInsensitive]) != nil
}

enum FeedError: Error { case invalid, tooLarge }
enum Feed {
    typealias Record = [String: Any]
    static func networks(_ data: Data) throws -> [Network] {
        guard let rows = (try JSONSerialization.jsonObject(with: data) as? Record)?["networks"] as? [Record] else { throw FeedError.invalid }
        var seen = Set<String>()
        let items = rows.compactMap { row -> Network? in
            guard let id = row["id"] as? String, !id.isEmpty,
                  id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }),
                  let location = row["location"] as? Record, let city = location["city"] as? String,
                  !city.isEmpty, seen.insert(id).inserted else { return nil }
            return Network(id: id, city: city, country: location["country"] as? String ?? "", name: row["name"] as? String ?? city)
        }
        guard !items.isEmpty else { throw FeedError.invalid }
        return items.sorted { $0.city.localizedCaseInsensitiveCompare($1.city) == .orderedAscending }
    }
    static func count(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), let n = value as? Int, (0...9999).contains(n) else { return nil }
        return n
    }
    static func stations(_ data: Data) throws -> [Station] {
        guard let network = (try JSONSerialization.jsonObject(with: data) as? Record)?["network"] as? Record,
              let rows = network["stations"] as? [Record] else { throw FeedError.invalid }
        var seen = Set<String>()
        let items = rows.compactMap { row -> Station? in
            guard let id = row["id"] as? String, !id.isEmpty, let name = row["name"] as? String,
                  !name.isEmpty, seen.insert(id).inserted else { return nil }
            let extra = row["extra"] as? Record
            let blocked = (extra?["locked"] as? Bool == true) || (extra?["installed"] as? Bool == false)
            let rent = blocked ? 0 : extra?["renting"] as? Int
            let giveBack = blocked ? 0 : extra?["returning"] as? Int
            return Station(id: id, name: name, latitude: row["latitude"] as? Double ?? 999,
                longitude: row["longitude"] as? Double ?? 999,
                bikes: rent == 0 ? nil : count(row["free_bikes"]),
                slots: giveBack == 0 ? nil : count(row["empty_slots"]),
                stamp: row["timestamp"] as? String, closed: rent == 0 && giveBack == 0)
        }
        guard rows.isEmpty || !items.isEmpty else { throw FeedError.invalid }
        return items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    static func fetch(_ id: String?) async throws -> Data {
        let path = id.map { "/\($0)?fields=stations" } ?? ""
        let r = try await DM.http("https://api.citybik.es/v2/networks" + path)
        guard !r.truncated else { throw FeedError.tooLarge }
        guard r.status == 200 else { throw FeedError.invalid }
        return r.body
    }
}

struct Watch: Codable, Equatable {
    var network: Network?
    var saved: [Station] = []
    var main: Station? { saved.first }
    var checked: Date?
    var missing: Set<String> = []
    var morningID: String?
    var morning: Station? { saved.first { $0.id == morningID } }
    var enabled = false
    var limit = 4
    var warned: Date?
    var alertBlocked = false

    mutating func toggle(_ station: Station) {
        if let i = saved.firstIndex(where: { $0.id == station.id }) {
            saved.remove(at: i)
            missing.remove(station.id)
            if station.id == morningID {
                enabled = false
                morningID = saved.first?.id
                warned = nil
            }
        } else {
            saved.append(station)
            if morningID == nil { morningID = station.id }
        }
    }
    mutating func promote(_ station: Station) {
        guard let index = saved.firstIndex(where: { $0.id == station.id }) else { return }
        let item = saved.remove(at: index)
        saved.insert(item, at: 0)
    }
    mutating func update(_ stations: [Station], at time: Date) {
        checked = time
        missing.removeAll()
        let index = Dictionary(stations.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        saved = saved.map { row in
            if let fresh = index[row.id] { return fresh }
            missing.insert(row.id)
            return row
        }
    }
    func old(_ station: Station, at time: Date) -> Bool {
        missing.contains(station.id) || station.stale(time) || !(-60...300).contains(time.timeIntervalSince(checked ?? .distantPast))
    }
    mutating func warning(at time: Date, calendar: Calendar = .current) -> Station? {
        guard enabled, let s = morning, !old(s, at: time), !s.closed, let count = s.bikes else { return nil }
        if count >= limit { warned = nil; return nil }
        guard (5..<12).contains(calendar.component(.hour, from: time)),
              warned.map({ !calendar.isDate($0, inSameDayAs: time) }) ?? true else { return nil }
        return s
    }
    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func restore(_ raw: String?) throws -> Watch {
        guard let raw else { return Watch() }
        var w = try JSONDecoder().decode(Watch.self, from: Data(raw.utf8))
        w.limit = max(1, min(w.limit, 99))
        if w.morning == nil { w.enabled = false; w.morningID = w.main?.id }
        return w
    }
}

@MainActor final class Transit: ObservableObject {
    static let shared = Transit()
    @Published var watch = Watch()
    @Published var networks: [Network] = []
    @Published var stops: [Station] = []
    @Published var ready = false
    @Published var loading = false
    @Published var loadingCities = false
    @Published var citiesError: String?
    @Published var error: String?
    @Published var storageError = false
    private var run = 0
    private var saving = false
    private var sending = false
    private var bag = Set<AnyCancellable>()
    private let key = "bike-watch-v1"

    init(preview: Bool = false) {
        guard !preview else { return }
        DM.refreshes.filter { $0 == "bike-dock-watch" }.receive(on: RunLoop.main).sink { [weak self] _ in
            Task { await self?.load() }
        }.store(in: &bag)
        Task { await start() }
    }
    func start() async {
        guard !ready else { return }
        storageError = false
        do { watch = try Watch.restore(try await DM.storageGet(key)); ready = true }
        catch { storageError = true; return }
        await load()
    }
    func persist() {
        guard ready, !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            repeat {
                let snapshot = watch
                do { try await DM.storageSet(key, snapshot.encode()); storageError = false }
                catch { storageError = true; return }
                if snapshot == watch { break }
            } while true
        }
    }
    func change(_ edit: (inout Watch) -> Void) {
        edit(&watch)
        persist()
    }
    func choose(_ network: Network) {
        guard network.id != watch.network?.id else { return }
        run += 1
        loading = false
        error = nil
        stops = []
        change { $0 = Watch(network: network) }
        Task { await load() }
    }
    func message(_ err: Error) -> String {
        if case DMError.permissionDenied = err { return "Allow network access to load data." }
        if case FeedError.tooLarge = err { return "Network exceeds the download limit." }
        return "Update failed. Check your connection."
    }
    func directory() async {
        guard networks.isEmpty, !loadingCities else { return }
        loadingCities = true
        citiesError = nil
        defer { loadingCities = false }
        do { networks = try await Feed.networks(Feed.fetch(nil)) }
        catch { citiesError = message(error) }
    }
    func load() async {
        guard ready, let id = watch.network?.id, !loading else { return }
        let token = run
        loading = true
        defer { if token == run { loading = false } }
        do {
            let rows = try await Feed.stations(Feed.fetch(id))
            guard token == run else { return }
            stops = rows
            error = nil
            change { $0.update(rows, at: Date()) }
            await checkAlert()
        } catch {
            guard token == run else { return }
            self.error = message(error)
            DM.retryRefresh("bike-dock-watch")
        }
    }
    func checkAlert() async {
        guard !sending, error == nil, let row = watch.warning(at: Date()), let count = row.bikes else {
            persist()
            return
        }
        sending = true
        defer { sending = false }
        let limit = watch.limit
        let token = run
        do {
            try await DM.notify(title: "Low bikes at \(row.name)", body: "\(count) \(count == 1 ? "bike" : "bikes") available, below your limit of \(limit).", sound: true)
            if run == token && watch.enabled && watch.morningID == row.id && watch.limit == limit {
                change { $0.warned = Date(); $0.alertBlocked = false }
            }
        } catch {
            guard run == token, watch.morningID == row.id else { return }
            change { $0.alertBlocked = true; $0.enabled = false }
        }
    }
}
