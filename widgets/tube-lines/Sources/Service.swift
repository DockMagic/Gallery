import Foundation
import Combine
import DockMagicKit

struct Route: Identifiable, Equatable {
    let id: String
    let name: String
    let paint: Int
    init(_ id: String, _ name: String, _ paint: Int) {
        self.id = id
        self.name = name
        self.paint = paint
    }

    static let all = [
        Route("bakerloo", "Bakerloo", 0xB36305),
        Route("central", "Central", 0xE32017),
        Route("circle", "Circle", 0xFFD300),
        Route("district", "District", 0x00782A),
        Route("hammersmith-city", "Hammersmith & City", 0xF3A9BB),
        Route("jubilee", "Jubilee", 0xA0A5A9),
        Route("metropolitan", "Metropolitan", 0x9B0056),
        Route("northern", "Northern", 0x000000),
        Route("piccadilly", "Piccadilly", 0x003688),
        Route("victoria", "Victoria", 0x0098D4),
        Route("waterloo-city", "Waterloo & City", 0x95CDBA)
    ]
    static func find(_ id: String) -> Route? { all.first { $0.id == id } }
}

struct Notice: Codable, Equatable {
    let status: String
    var reason: String? = nil

    // Service update presentation order, with closed services (including
    // the overnight "Service Closed" code 20) ahead of partial closures.
    var rank: Int {
        switch status.lowercased() {
        case "closed", "no service", "service closed", "not running", "suspended": return 10
        case "part suspended": return 9
        case "planned closure": return 8
        case "part closed", "part closure": return 7
        case "severe delays": return 6
        case "reduced service": return 5
        case "bus service": return 4
        case "minor delays": return 2
        case "information": return 1
        case "good service", "no issues": return 0
        default: return 3
        }
    }
    var broken: Bool { rank > 1 }
    var headline: String {
        switch rank {
        case 10: return status.lowercased() == "suspended" ? "Suspended" : "Closed"
        case 9: return "Part suspended"
        case 8: return "Planned closure"
        case 7: return "Part closed"
        case 6: return "Severe delays"
        case 5: return "Reduced service"
        case 4: return "Bus service"
        case 2: return "Minor delays"
        case 1: return "Information"
        case 0: return "Good service"
        default: return "Disruption"
        }
    }
    var short: String {
        switch rank {
        case 10: return "Closed"
        case 9, 7: return "Part shut"
        case 8: return "Closure"
        case 6, 2: return "Delays"
        case 5: return "Reduced"
        case 4: return "Buses"
        case 1: return "Notice"
        case 0: return "Good"
        default: return "Issues"
        }
    }
}

enum BoardError: Error { case incomplete, damaged }

struct Report: Codable, Equatable {
    let received: Date
    let lines: [String: [Notice]]

    private struct Entry: Decodable {
        let id: String
        let lineStatuses: [Message]
        struct Message: Decodable {
            let statusSeverityDescription: String
            let reason: String?
            let disruption: Detail?
            struct Detail: Decodable { let description: String? }
        }
    }

    static func parse(_ text: String, at date: Date) throws -> Report {
        let entries = try JSONDecoder().decode([Entry].self, from: Data(text.utf8))
        var lines = [String: [Notice]]()
        for entry in entries where Route.find(entry.id) != nil {
            for message in entry.lineStatuses {
                let title = message.statusSeverityDescription.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty, title.count <= 100 else { throw BoardError.incomplete }
                let reason = [message.reason, message.disruption?.description].compactMap {
                    $0?.trimmingCharacters(in: .whitespacesAndNewlines)
                }.first { !$0.isEmpty }
                lines[entry.id, default: []].append(Notice(status: title, reason: reason))
            }
        }
        let result = Report(received: date, lines: lines.mapValues { $0.sorted { $0.rank > $1.rank } })
        guard !lines.isEmpty, result.valid, try JSONEncoder().encode(result).count < 320_000 else {
            throw BoardError.incomplete
        }
        return result
    }
    // Wake only at a visible change of the age label. A missed pair of
    // scheduled updates also changes a current sign to a saved one.
    func nextAgeChange(_ now: Date, saved: Bool) -> TimeInterval? {
        let elapsed = now.timeIntervalSince(received)
        guard elapsed.isFinite, elapsed >= -60, elapsed < 31536000 else { return nil }
        if !saved && elapsed < 300 { return 300 - elapsed }
        let step: Double = elapsed < 3600 ? 60 : elapsed < 86400 ? 3600 : 86400
        return step - max(0,elapsed).truncatingRemainder(dividingBy: step)
    }
    var valid: Bool {
        (0...253402300799).contains(received.timeIntervalSince1970) &&
        lines.values.allSatisfy { !$0.isEmpty && $0.allSatisfy { !$0.status.isEmpty && $0.status.count <= 100 } }
    }
    func covers(_ order: [String]) -> Bool { order.allSatisfy { lines[$0]?.first != nil } }

    func age(_ now: Date, compact: Bool = false) -> String {
        let seconds = now.timeIntervalSince(received)
        guard seconds.isFinite, seconds >= -60 else { return compact ? "Clock" : "Check clock" }
        if seconds < 60 { return compact ? "<1m" : "Just now" }
        if seconds < 3600 { return "\(Int(seconds / 60))" + (compact ? "m" : " min ago") }
        if seconds < 86400 { return "\(Int(seconds / 3600))" + (compact ? "h" : " hr ago") }
        if seconds >= 86400 * 365 { return compact ? "1y+" : "A year+" }
        let days = Int(seconds / 86400)
        if compact { return "\(days)d" }
        return days == 1 ? "1 day ago" : "\(days) days ago"
    }
    var london: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = TimeZone(identifier: "Europe/London")
        f.dateFormat = "d MMM, HH:mm"
        return f.string(from: received)
    }
}

struct Commute: Codable, Equatable {
    var version = 1
    var order: [String] = []
    var report: Report?
    var routes: [Route] { order.compactMap(Route.find) }
    var worst: (Route, Notice)? {
        var choice: (Route, Notice)?
        for line in routes {
            if let n = report?.lines[line.id]?.first, n.rank > (choice?.1.rank ?? -1) {
                choice = (line, n)
            }
        }
        return choice
    }
    mutating func add(_ id: String, at index: Int = .max) {
        guard Route.find(id) != nil, !order.contains(id) else { return }
        order.insert(id, at: min(order.count, max(0, index)))
    }
    mutating func move(_ id: String, up: Bool) {
        guard let i = order.firstIndex(of: id) else { return }
        let end = up ? i - 1 : i + 1
        if order.indices.contains(end) { order.swapAt(i, end) }
    }
}

struct Archive {
    private(set) var ready = false
    mutating func read(_ raw: String?) throws -> Commute {
        ready = false
        var result = Commute()
        if let raw {
            let data = Data(raw.utf8)
            if let old = try? JSONDecoder().decode([String].self, from: data) {
                for id in old { result.add(id) }
            } else {
                result = try JSONDecoder().decode(Commute.self, from: data)
                guard (0...1).contains(result.version), result.report?.valid != false else { throw BoardError.damaged }
                let previous = result.order
                result.order = []
                result.version = 1
                for id in previous { result.add(id) }
            }
        }
        ready = true
        return result
    }
    func write(_ value: Commute) throws -> String {
        guard ready else { throw BoardError.damaged }
        return String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }
}

enum Issue: String {
    case offline = "Offline"
    case failed = "Update failed"
    case permission = "Access denied"
    case stored = "Saved report"
    case read = "Read failed"
    var explanation: String {
        switch self {
        case .offline: return "Check your connection and try again."
        case .failed: return "The service feed didn’t return a complete report."
        case .permission: return "Allow access to api.tfl.gov.uk to check service."
        case .read: return "Your saved lines couldn’t be read. They’ve been left untouched."
        case .stored: return "Refresh to check current service."
        }
    }
}
struct Board {
    var trip = Commute()
    var ready = false
    var busy = false
    var issue: Issue?
    var breaks: [String: Date] = [:]
    var saveFailed = false
    var removed: (String, Int)?
    var now = Date()
    var picking = false
    var empty: Bool { ready && trip.order.isEmpty }
    var age: String { trip.report?.age(now) ?? "" }
    var hasData: Bool { !empty && trip.worst != nil }
    var ageDelay: TimeInterval? {
        guard hasData else { return nil }
        return trip.report?.nextAgeChange(now,saved:issue != nil)
    }
    mutating func updateClock(_ date: Date) {
        now = date
        if issue == nil, let report = trip.report {
            let elapsed = date.timeIntervalSince(report.received)
            if elapsed >= 300 || elapsed < -60 { issue = .stored }
        }
    }
    var summary: String {
        if empty { return "Pick lines" }
        if let issue, !hasData { return issue.rawValue }
        guard let worst = trip.worst else { return "Checking" }
        if trip.report?.covers(trip.order) != true && !worst.1.broken { return "Incomplete" }
        return worst.1.headline
    }
    mutating func accept(_ report: Report, now: Date) throws {
        let previous = trip.report.map { Array($0.lines.keys) } ?? []
        guard report.covers(trip.order), report.covers(previous) else {
            throw BoardError.incomplete
        }
        for line in trip.routes where report.lines[line.id]?.first?.broken == true &&
            trip.report?.lines[line.id]?.first?.broken != true {
            breaks[line.id] = now
        }
        trip.report = report
        issue = nil
        self.now = now
    }
}

@MainActor final class Service: ObservableObject {
    static let shared = Service()
    @Published private(set) var board = Board()
    private let key = "tube-lines.commute"
    private var archive = Archive()
    private var reading: Task<String?, Error>?
    private var writing = false
    private var dirty = false

    func start() async {
        guard !board.ready else { return }
        let task = reading ?? Task { try await DM.storageGet(key) }
        reading = task
        defer { reading = nil }
        do {
            let raw = try await task.value
            guard !board.ready else { return }
            board.trip = try archive.read(raw)
            board.ready = true
            board.issue = board.trip.report == nil ? nil : .stored
            board.now = Date()
        } catch { board.issue = .read }
    }
    func refresh() async {
        await start()
        guard board.ready, !board.empty, !board.busy else { return }
        board.busy = true
        defer { board.busy = false }
        do {
            let response = try await DM.http("https://api.tfl.gov.uk/Line/Mode/tube/Status")
            guard response.status == 200, !response.truncated else { throw BoardError.incomplete }
            let now = Date()
            let report = try Report.parse(response.text, at: now)
            try board.accept(report, now: now)
            save()
            return
        } catch DMError.offline { board.issue = .offline }
        catch DMError.permissionDenied { board.issue = .permission }
        catch { board.issue = .failed }
        board.now = Date()
        if board.issue != .permission && !board.empty { DM.retryRefresh("tube-lines") }
    }
    func opened() async {
        await start()
        board.updateClock(Date())
    }
    func waitForAgeChange() async {
        guard let delay = board.ageDelay else { return }
        let until = board.now.addingTimeInterval(delay)
        do {
            try await Task.sleep(for: .seconds(max(0,until.timeIntervalSinceNow) + 0.1))
            if !Task.isCancelled { board.updateClock(Date()) }
        } catch { return }
    }
    func toggle(_ line: Route) {
        guard board.ready else { return }
        if let i = board.trip.order.firstIndex(of: line.id) {
            board.removed = (line.id, i)
            board.trip.order.remove(at: i)
        } else {
            let first = board.empty
            board.trip.add(line.id)
            board.updateClock(Date())
            if board.trip.report?.lines[line.id]?.first?.broken == true {
                board.breaks[line.id] = board.now
            }
            board.removed = nil
            if first || board.trip.report?.lines[line.id] == nil { Task { await refresh() } }
        }
        save()
    }
    func undo() {
        guard let (id, i) = board.removed else { return }
        board.trip.add(id, at: i)
        board.updateClock(Date())
        board.removed = nil
        save()
    }
    func move(_ line: Route, up: Bool) {
        board.trip.move(line.id, up: up)
        save()
    }
    func save() {
        guard archive.ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    let raw = try archive.write(board.trip)
                    try await DM.storageSet(key, raw)
                    board.saveFailed = false
                } catch { board.saveFailed = true }
            }
        }
    }
}
