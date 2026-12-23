import SwiftUI
import DockMagicKit
import Combine

enum Signal: String, Codable {
    case clear = "Operational", minor = "Degraded", major = "Major issue", critical = "Critical", maintenance = "Maintenance", incident = "Open incident"
    var trouble: Bool { self != .clear && self != .maintenance }
}

func address(_ input: String) -> String? {
    let raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard raw.count <= 500, !raw.contains(where: { $0.isWhitespace }),
          var parts = URLComponents(string: raw.contains("://") ? raw : "https://" + raw),
          ["https","http"].contains(parts.scheme?.lowercased() ?? ""),
          let host = parts.host?.lowercased(), host.contains("."), !host.hasSuffix(".local"),
          host.last?.isLetter == true, parts.user == nil, parts.password == nil,
          parts.port == nil, parts.query == nil else { return nil }
    parts.host = host
    parts.scheme = "https"
    parts.fragment = nil
    var path = parts.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    for suffix in ["api/v2/summary.json","api/v2/status.json","api/v2/incidents/unresolved.json"] where path == suffix || path.hasSuffix("/" + suffix) {
        path.removeLast(suffix.count)
    }
    parts.path = path.isEmpty ? "" : "/" + path.trimmingCharacters(in: CharacterSet(charactersIn:"/"))
    return parts.url?.absoluteString
}

func instant(_ value: String?) -> Date? {
    guard let value else { return nil }
    let formatter = ISO8601DateFormatter()
    if let date = formatter.date(from:value) { return date }
    formatter.formatOptions.insert(.withFractionalSeconds)
    return formatter.date(from:value)
}

func stamp(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "MMM d, HH:mm"
    return f.string(from:date)
}

struct Report: Codable {
    var state: Signal
    var issues: [String]
    var update: String
    var updated: Date?
    var checked: Date
    func changed(from old: Report?) -> Bool { old.map { $0.state != state } ?? false }
}

struct Summary: Decodable {
    struct Page: Decodable { let updated_at: String? }
    struct Status: Decodable { let indicator: String }
    struct Incident: Decodable {
        struct Note: Decodable { let body: String?; let created_at, updated_at, display_at: String? }
        let name, status: String
        let updated_at: String?
        let incident_updates: [Note]?
    }
    let page: Page
    let status: Status
    let incidents: [Incident]
    func report(now: Date = Date()) -> Report? {
        let open = incidents.filter { !["resolved","postmortem","completed"].contains($0.status) }
        let levels: [String:Signal] = ["none":.clear,"minor":.minor,"major":.major,"critical":.critical,"maintenance":.maintenance]
        guard var level = levels[status.indicator] else { return nil }
        if !open.isEmpty && !level.trouble { level = .incident }
        var latest: Date?
        var body = ""
        for item in open {
            for note in item.incident_updates ?? [] {
                guard let content = note.body, !content.isEmpty else { continue }
                let time = instant(note.display_at) ?? instant(note.created_at) ?? instant(note.updated_at) ?? instant(item.updated_at)
                if body.isEmpty || (time ?? .distantPast) > (latest ?? .distantPast) {
                    latest = time
                    body = content.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
                }
            }
        }
        return Report(state:level, issues:open.map { String($0.name.prefix(240)) }, update:String(body.prefix(1200)), updated:latest ?? instant(page.updated_at), checked:now)
    }
}

struct Station: Codable, Identifiable {
    var id: String
    var report: Report?
    var error: String?
    var host: String { URL(string:id)?.host ?? id }
}

struct Chart: Codable {
    var stations: [Station] = []
    var draft = ""
    var offline = false
    var muted = false
    var checking: Bool { !offline && stations.contains { $0.report == nil && $0.error == nil } }
    var alarm: Bool { stations.contains { $0.report?.state.trouble == true && $0.error == nil } && !offline }
    var label: String {
        if offline { return "Mac offline" }
        if stations.isEmpty { return "No pages yet" }
        if alarm { return "Trouble reported" }
        if stations.contains(where: { $0.error != nil }) { return "Check failed" }
        if stations.contains(where: { $0.report == nil }) { return "Checking pages" }
        if stations.contains(where: { $0.report?.state == .maintenance }) { return "Maintenance" }
        return "All operational"
    }
    var ink: Color {
        if alarm { return coral }
        if offline || stations.contains(where: { $0.error != nil }) { return gold }
        if stations.isEmpty || stations.contains(where: { $0.report == nil }) { return ice }
        return stations.contains(where: { $0.report?.state == .maintenance }) ? gold : mint
    }
    static func demo(_ state: PreviewState?, _ example: String?) -> Chart {
        if state == .empty || example == "Read failure" { return Chart() }
        let now = Date()
        var chart = Chart()
        for name in ["harbor","north","tide"] {
            let bad = name == "harbor" && example != "Clear"
            let report = Report(state:bad ? .minor : .clear, issues:bad ? ["Delayed message delivery"] : [], update:bad ? "A fix is in place. We’re monitoring the queue as it clears." : "", updated:now.addingTimeInterval(-840), checked:now)
            chart.stations.append(Station(id:"https://"+name+".example",report:state == .loading ? nil : report))
        }
        chart.offline = state == .failed
        return chart
    }
}

enum ChartStorage {
    case idle, reading, failed, ready

    mutating func restore(_ result: Result<String?, Error>) -> Chart? {
        do {
            let raw = try result.get()
            let chart = try raw.map { try JSONDecoder().decode(Chart.self, from: Data($0.utf8)) } ?? Chart()
            self = .ready
            return chart
        } catch {
            self = .failed
            return nil
        }
    }

    func payload(for chart: Chart) -> Data? {
        guard self == .ready else { return nil }
        return try? JSONEncoder().encode(chart)
    }
}

@MainActor final class Monitor: ObservableObject {
    static let shared = Monitor()
    @Published var chart = Chart()
    @Published private(set) var storage = ChartStorage.idle
    var ready: Bool { storage == .ready }
    @Published var busy = false
    @Published var notice = ""
    private var tick: AnyCancellable?
    private var writer: Task<Void,Never>?
    private init() {
        tick = DM.refreshes.filter { $0 == "status-beacons" }.receive(on: RunLoop.main).sink { [weak self] _ in
            Task { await self?.refresh() }
        }
    }
    func save() {
        guard let data = storage.payload(for: chart) else { return }
        let previous = writer
        writer = Task {
            await previous?.value
            do { try await DM.storageSet("chart",String(decoding:data,as:UTF8.self)) }
            catch { notice = "Couldn’t save changes. Try removing a page." }
        }
    }
    func start(retry: Bool = false) async {
        guard storage == .idle || (retry && storage == .failed) else { return }
        storage = .reading
        let result: Result<String?, Error>
        do { result = .success(try await DM.storageGet("chart")) }
        catch { result = .failure(error) }
        guard let saved = storage.restore(result) else { return }
        chart = saved
        await refresh()
    }
    func add() async {
        guard !busy, ready else { return }
        guard let url = address(chart.draft) else { notice = "Enter a public status page without credentials or query parameters."; return }
        guard !chart.stations.contains(where: { $0.id == url }) else { notice = "Already watching this page."; return }
        busy = true
        notice = ""
        let station = Station(id:url)
        do {
            try await DM.requestHost(station.host)
            chart.stations.insert(station,at:0)
            chart.draft = ""
            save()
            busy = false
            await refresh()
        } catch {
            busy = false
            notice = "Allow access to this host to add the page."
        }
    }
    func refresh() async {
        guard ready, !busy, !chart.stations.isEmpty else { return }
        busy = true
        defer { busy = false; save() }
        var failed = false
        var changes = [String]()
        for i in chart.stations.indices {
            let station = chart.stations[i]
            do {
                let result = try await DM.http(station.id+"/api/v2/summary.json")
                chart.offline = false
                guard result.status == 200, !result.truncated,
                      let report = try? JSONDecoder().decode(Summary.self,from:Data(result.text.utf8)).report() else {
                    chart.stations[i].error = "Can’t read the public v2 summary"
                    failed = true
                    continue
                }
                if report.changed(from:station.report) { changes.append(station.host+" · "+report.state.rawValue) }
                chart.stations[i].report = report
                chart.stations[i].error = nil
            } catch DMError.offline {
                chart.offline = true
                failed = true
                break
            } catch {
                chart.stations[i].error = "Page unavailable or access denied"
                failed = true
            }
        }
        if failed { DM.retryRefresh("status-beacons") }
        if !changes.isEmpty {
            do {
                try await DM.notify(title:"Status Beacons",body:changes.joined(separator:"\n"),sound:false)
                chart.muted = false
            } catch { chart.muted = true }
        }
    }
}
