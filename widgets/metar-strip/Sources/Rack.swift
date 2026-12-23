import Foundation
import Combine
import DockMagicKit

struct Rack: Codable {
    static let capacity = 5
    var codes = [String]()
    var home = ""
    var selected = ""
    var draft = ""
    var quiz = false
    var reports = [String:Report]()
    var version = 1

    static func code(_ input: String) -> String? {
        let s = input.trimmingCharacters(in:.whitespacesAndNewlines)
        guard s.utf8.count == 4, matches(s, "[a-zA-Z][a-zA-Z0-9]{3}") else { return nil }
        return s.uppercased()
    }
    mutating func add(_ input: String) -> String? {
        guard let code = Self.code(input) else { return "Use a four-character ICAO code." }
        guard !codes.contains(code) else { return "\(code) is already saved." }
        guard codes.count < Self.capacity else { return "Remove an airport to add another." }
        codes.append(code)
        if home.isEmpty { home = code }
        selected = code
        draft = ""
        return nil
    }
    mutating func removeSelected() {
        reports[selected] = nil
        codes.removeAll { $0 == selected }
        if !codes.contains(home) { home = codes.first ?? "" }
        selected = home
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ s: String) throws -> Rack {
        let data = Data(s.utf8)
        let decoder = JSONDecoder()
        var rack = Rack()
        if let list = try? decoder.decode([String].self, from:data) {
            rack.codes = list
        } else {
            guard let object = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                  let codes = (object["codes"] ?? object["airports"]) as? [String],
                  (object["version"] as? Int ?? 0) <= 1 else { throw ParseIssue.unknown }
            rack.codes = codes
            rack.home = object["home"] as? String ?? ""
            rack.selected = object["selected"] as? String ?? ""
            rack.quiz = object["quiz"] as? Bool ?? false
            rack.draft = String((object["draft"] as? String ?? "").prefix(64))
            if let cache = object["reports"] as? [String:Any] {
                for (key,item) in cache where JSONSerialization.isValidJSONObject(item) {
                    if let r = try? decoder.decode(Report.self, from:JSONSerialization.data(withJSONObject:item)),
                       r.station == key, r.raw.utf8.count <= 4096,
                       (1...4102444800).contains(r.observed.timeIntervalSince1970) { rack.reports[key] = r }
                }
            }
        }
        var clean = [String]()
        for code in rack.codes.compactMap(Self.code) where !clean.contains(code) { clean.append(code) }
        guard clean.count <= capacity, clean.count > 0 || rack.codes.isEmpty else { throw ParseIssue.unknown }
        rack.codes = clean
        rack.home = code(rack.home).flatMap { clean.contains($0) ? $0 : nil } ?? clean.first ?? ""
        rack.selected = code(rack.selected).flatMap { clean.contains($0) ? $0 : nil } ?? rack.home
        rack.reports = rack.reports.filter { clean.contains($0.key) }
        return rack
    }
    enum ParseIssue: Error { case unknown }
}

enum Condition: String {
    case ready = "Ready", empty = "Add", loading = "Loading", offline = "Offline", failed = "Retry"
    case absent = "No data", denied = "Access", unreadable = "Storage"
    var guidance: String {
        switch self {
        case .empty: "Enter a four-character ICAO code above. The first airport you save becomes your home airport."
        case .loading: "Looking for the latest observation. The report will slip into this holder when it arrives."
        case .offline: "The network is offline. Reconnect and press Refresh to check for a report."
        case .failed: "The weather service did not return a readable report. Press Refresh to try again."
        case .denied: "Allow access to aviationweather.gov in the widget permissions, then press Refresh."
        case .unreadable: "Saved airports could not be read. Your data is untouched. Press Retry to read it again."
        case .absent: "No recent report for this code. Check the airport identifier or try again later."
        case .ready: "Choose any group in the report to study its meaning."
        }
    }
    var title: String {
        switch self {
        case .empty: "Add your home airport"
        case .loading: "Getting a report"
        case .offline: "Offline"
        case .failed: "Report unavailable"
        case .denied: "Network access needed"
        case .absent: "No recent observation"
        case .unreadable: "Couldn’t read saved airports"
        case .ready: "Read the report"
        }
    }
}

struct Display {
    var rack = Rack()
    var phase: Condition = .loading
    var previewDate: Date?
    var missing = Set<String>()
    func status(_ code: String) -> Condition {
        phase == .ready && (rack.reports[code] == nil || missing.contains(code)) ? .absent : phase
    }
    func old(_ code: String, at now: Date) -> Bool {
        guard let r = rack.reports[code] else { return false }
        return status(code) != .ready || now >= r.staleAt
    }
    static func preview(_ state: PreviewState?, _ example: String?) -> Display {
        if state == .empty { return Display(phase:.empty) }
        var d = Display(phase:.ready, previewDate:Date(timeIntervalSince1970:1798038600))
        d.rack.codes = ["KJFK","KSEA","EGLL"]
        d.rack.home = "KJFK"
        d.rack.selected = "KJFK"
        if example == "No network" { d.phase = .offline; return d }
        if state == .failed { d.phase = .failed; return d }
        if state == .loading { d.phase = .loading; return d }
        d.rack.quiz = example == "Quiz"
        let body = d.rack.quiz ? "09006KT 1/2SM FG VV002" : example == "Offline" ? "15008KT 2SM BR OVC008" : example == "Clear" ? "23012KT 10SM FEW040" : "21012G20KT 4SM -RA BR BKN018 OVC035"
        let json = """
        [{"icaoId":"KJFK","obsTime":1798037460,"rawOb":"METAR KJFK 231451Z \(body) 14/12 A2992 RMK AO2 SLP132 T01440122"}]
        """
        d.rack.reports = (try? Report.parse(json, stations:d.rack.codes)) ?? [:]
        if example == "Offline" { d.phase = .offline }
        return d
    }
}

@MainActor
final class StripModel: ObservableObject {
    static let shared = StripModel()
    @Published var display = Display()
    @Published var notice = ""
    @Published var writeFailed = false
    private let key = "metar-strip.rack"
    private var ready = false
    private var writing = false
    private var dirty = false
    private var busy = false
    private var lastAttempt: Date?
    private var attemptedCodes = [String]()
    private var subscription: AnyCancellable?

    private init() {
        subscription = DM.refreshes.filter { $0 == "metar-strip" }.receive(on:RunLoop.main)
            .sink { _ in Task { @MainActor in await StripModel.shared.refresh() } }
    }
    private var started = false
    func start() async {
        guard !started else { return }
        started = true
        do {
            if let data = try await DM.storageGet(key) { display.rack = try Rack.read(data) }
            ready = true
            if display.rack.codes.isEmpty { display.phase = .empty }
            else { await refresh() }
        } catch {
            display.phase = .unreadable
            started = false
        }
    }
    func save() {
        guard ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, display.rack.encoded())
                    writeFailed = false
                } catch { writeFailed = true }
            }
            writing = false
        }
    }
    func edit(_ value: String) {
        guard ready else { return }
        display.rack.draft = String(value.prefix(64))
        notice = ""
        save()
    }
    func add() {
        guard ready else { return }
        let input = display.rack.draft
        if let msg = display.rack.add(input) { notice = msg; return }
        display.phase = .loading
        notice = ""
        save()
        Task { await refresh() }
    }
    func remove() {
        display.rack.removeSelected()
        if display.rack.codes.isEmpty { display.phase = .empty }
        notice = ""
        save()
    }
    func refresh(manual: Bool = false) async {
        guard ready else { if manual { await start() }; return }
        let codes = display.rack.codes
        guard !busy, !codes.isEmpty else { return }
        if display.phase != .loading, codes == attemptedCodes, let lastAttempt, Date().timeIntervalSince(lastAttempt) < (manual ? 2 : 15) {
            if manual { notice = "Just checked. Try again in a moment." }
            return
        }
        lastAttempt = Date()
        attemptedCodes = codes
        busy = true
        notice = ""
        if display.rack.reports.isEmpty { display.phase = .loading }
        else if manual { notice = "Checking for new reports…" }
        defer {
            busy = false
            if codes != display.rack.codes && !display.rack.codes.isEmpty { Task { await refresh() } }
        }
        do {
            let url = "https://aviationweather.gov/api/data/metar?ids=" + codes.joined(separator:",") + "&format=json"
            let result = try await DM.http(url, headers:["User-Agent":"MetarStrip/1.0"])
            guard codes == display.rack.codes else { return }
            guard [200,204].contains(result.status), !result.truncated else { throw Report.ParseIssue.malformed }
            let reports = try Report.parse(result.status == 204 ? "[]" : result.text, stations:codes)
            for (code,r) in reports where r.observed >= (display.rack.reports[code]?.observed ?? .distantPast) {
                display.rack.reports[code] = r
            }
            display.phase = .ready
            display.missing = Set(codes).subtracting(reports.keys)
            if !display.missing.isEmpty { DM.retryRefresh("metar-strip") }
            if manual { notice = "Checked for new reports." }
            save()
        } catch {
            guard codes == display.rack.codes else { return }
            notice = ""
            switch error {
            case DMError.offline: display.phase = .offline
            case DMError.permissionDenied: display.phase = .denied
            default: display.phase = .failed
            }
            if display.phase != .denied { DM.retryRefresh("metar-strip") }
        }
    }
}
