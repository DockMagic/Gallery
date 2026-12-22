import Foundation
import DockMagicKit
import Combine

struct Flight: Codable, Identifiable, Equatable {
    let id: String
    let rocket, site, brief, status, precision: String
    let net: Date

    var timed: Bool { ["MIN", "HR", "SEC"].contains(precision) && ["GO", "TBC"].contains(status) }
    var firm: Bool { status == "GO" && precision != "HR" }
    var label: String {
        switch status {
        case "HOLD": return "HOLD"
        case "TBD": return "TBD"
        case "TBC": return "TBC"
        default: return !timed ? "TBD" : firm ? "GO" : "EST"
        }
    }
    func alertDate(_ now: Date) -> Date? {
        let at = net.addingTimeInterval(-600)
        return timed && at > now && at.timeIntervalSince(now) <= 30*86400 ? at : nil
    }

    var shortName: String {
        let name = rocket.uppercased()
        if name.count <= 9 { return name }
        let words = name.split(separator: " ")
        if name.hasPrefix("SMART DRAGON ") { return "SD-" + words.dropFirst(2).prefix(1).joined() }
        if name.hasPrefix("LONG MARCH ") { return "LM-" + words.dropFirst(2).prefix(1).joined() }
        let pair = words.prefix(2).joined(separator: " ")
        if pair.count <= 9 { return pair }
        return words.first.map { $0.count <= 9 ? String($0) : "LAUNCH" } ?? "LAUNCH"
    }

    private static func formatter(_ format:String, utc:Bool) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = utc ? TimeZone(secondsFromGMT: 0) : .autoupdatingCurrent
        f.dateFormat = format
        return f
    }
    private static let localTime = formatter("MMM d  HH:mm",utc:false)
    private static let universalTime = formatter("MMM d  HH:mm",utc:true)
    private static let year = formatter("yyyy",utc:true)
    private static let month = formatter("MMM yyyy",utc:true)
    private static let day = formatter("MMM d",utc:true)
    func stamp(utc: Bool) -> String {
        let f:DateFormatter
        if timed { f = utc ? Self.universalTime : Self.localTime }
        else if precision == "Y" { f = Self.year }
        else if ["M","Q","H","HY"].contains(precision) { f = Self.month }
        else { f = Self.day }
        return f.string(from: net)
    }
}

enum Library {
    static let url = "https://ll.thespacedevs.com/2.3.0/launches/upcoming/?format=json&mode=normal&limit=20&ordering=net&hide_recent_previous=true"
    typealias Object = [String:Any]
    enum FeedError: Error { case invalid }
    static func parse(_ data: Data) throws -> [Flight] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? Object,
              let results = root["results"] as? [Any] else { throw FeedError.invalid }
        let iso = ISO8601DateFormatter(), fine = ISO8601DateFormatter()
        fine.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var seen = Set<String>()
        var valid = 0
        var flights = [Flight]()
        for case let item as Object in results {
            guard let id = item["id"] as? String, !id.isEmpty,
                  let time = item["net"] as? String, let date = iso.date(from: time) ?? fine.date(from: time),
                  let status = (item["status"] as? Object)?["abbrev"] as? String,
                  seen.insert(id).inserted else { continue }
            valid += 1
            let state = status.uppercased()
            guard ["GO","TBC","TBD","HOLD"].contains(state) else { continue }
            let precision = (item["net_precision"] as? Object)?["abbrev"] as? String ?? ""
            let config = (item["rocket"] as? Object)?["configuration"] as? Object
            let name = config?["name"] as? String ?? config?["full_name"] as? String ??
                (item["name"] as? String)?.components(separatedBy: " | ").first ?? ""
            let pad = item["pad"] as? Object
            let place = (pad?["location"] as? Object)?["name"] as? String ?? pad?["name"] as? String ?? ""
            let provider = (item["launch_service_provider"] as? Object)?["name"] as? String ?? ""
            func clean(_ s: String, _ fallback: String) -> String {
                let value = s.replacingOccurrences(of: provider, with: "", options: .caseInsensitive)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return value.isEmpty || value.lowercased().hasPrefix("unknown") ? fallback : String(value.prefix(180))
            }
            flights.append(Flight(id:id, rocket:clean(name, "Vehicle pending"), site:clean(place,"Site pending"),
                brief:summary(item["mission"] as? Object), status:state, precision:precision, net:date))
        }
        if valid == 0 && !results.isEmpty { throw FeedError.invalid }
        return flights.sorted { $0.net < $1.net }
    }

    // Keep the useful mission facts without copying sponsors, credits or crew names.
    static func summary(_ mission: Object?) -> String {
        let kind = mission?["type"] as? String ?? "Unknown"
        let raw = (mission?["description"] as? String ?? "").lowercased()
        let orbit = (mission?["orbit"] as? Object)?["name"] as? String
        var goal: String
        if raw.contains("cryogenic oxygen") { goal = "Testing the storage and transfer of cryogenic oxygen in space" }
        else if raw.contains("ultraviolet telescope") { goal = "Observing the sky with an ultraviolet telescope" }
        else if raw.contains("weather satellite") { goal = "Deploying weather monitoring equipment" }
        else if raw.contains("reconnaissance") { goal = "Reconnaissance mission" }
        else if raw.contains("test flight") { goal = "Vehicle test flight" }
        else {
            switch kind {
            case "Communications":
                let count = raw.range(of: #"\b[0-9]{1,3}(?= (?:leo |low earth orbit )?(?:communications? )?satellites\b)"#, options:.regularExpression)
                goal = count.map { "Deploying \(raw[$0]) communications satellites" } ?? "Satellite communications mission"
            case "Earth Science": goal = "Observing Earth from space"
            case "Government/Top Secret": goal = "Classified government payload"
            case "Test Flight": goal = "Vehicle test flight"
            case "Technology": goal = "Demonstrating new space technology"
            case "Human Exploration": goal = "Human spaceflight mission"
            case "Space Situational Awareness": goal = "Monitoring objects in space"
            case "Unknown", "": goal = "Mission details pending"
            default: goal = "\(kind) mission"
            }
        }
        if let orbit, !orbit.isEmpty && orbit != "Unknown" { goal += " · " + orbit }
        return goal
    }
}

struct Schedule: Codable, Equatable {
    var flights: [Flight] = []
    var updated: Date?
    var attempted: Date?
    var error: String?
    func canLoad(_ now: Date) -> Bool { attempted.map { now.timeIntervalSince($0) >= 3600 } ?? true }
    func upcoming(_ now: Date) -> [Flight] {
        flights.filter { $0.net.timeIntervalSince(now) > ($0.timed ? -4 : 0) }
    }
    func nextTick(after now:Date, pin:String?) -> Date {
        guard let flight = target(now,pin:pin), flight.timed else { return now.addingTimeInterval(60) }
        let left = flight.net.timeIntervalSince(now)
        // Tick on the second during final approach, otherwise only when the minute changes.
        if left <= 3660 { return now.addingTimeInterval(1) }
        let delta = (left+1).truncatingRemainder(dividingBy:60)
        return now.addingTimeInterval(delta == 0 ? 60 : max(1,delta))
    }
    func target(_ now: Date, pin: String?) -> Flight? {
        let next = upcoming(now)
        return next.first { $0.id == pin } ?? next.first(where: \.timed) ?? next.first
    }
    func age(_ now: Date) -> String {
        guard let updated else { return "No data" }
        let min = max(0, Int(now.timeIntervalSince(updated) / 60))
        if min < 1 { return "Just now" }
        if min < 60 { return "\(min) min ago" }
        if min < 1440 { return "\(min / 60) hr ago" }
        return "\(min / 1440) d ago"
    }
}

struct Choices: Codable, Equatable {
    var pin: String?
    var utc = false
    var alerts = [String:Date]()
}

struct Countdown {
    let seconds: Int
    init(_ interval: TimeInterval) { seconds = Int(ceil(max(0,interval))) }
    var days: Int { seconds / 86400 }
    var hours: Int { seconds / 3600 % 24 }
    var minutes: Int { seconds / 60 % 60 }
    var remainder: Int { seconds % 60 }
    static func pair(_ value: Int) -> String { String(format:"%02d",value) }
    var short: String {
        if days > 0 { return "\(days)d" }
        if seconds >= 3600 { return Self.pair(hours) + ":" + Self.pair(minutes) }
        return Self.pair(minutes) + ":" + Self.pair(remainder)
    }
    var tiny: String {
        if days > 0 { return "\(days)d" }
        if seconds >= 3600 { return "\(hours)h" }
        if seconds >= 60 { return "\(minutes)m" }
        return "\(seconds)s"
    }
}

@MainActor
final class BoardModel: ObservableObject {
    static let shared = BoardModel()
    @Published var schedule = Schedule()
    @Published var choices = Choices()
    @Published var busy = false
    @Published var notice: String?
    @Published var loading = false
    private var hydrated = false
    private var writing = false

    nonisolated static func encode<T: Encodable>(_ value:T) throws -> String {
        String(decoding:try JSONEncoder().encode(value),as:UTF8.self)
    }
    nonisolated static func decode<T: Decodable>(_ type:T.Type, _ string:String?) -> T? {
        guard let string else { return nil }
        return try? JSONDecoder().decode(type,from:Data(string.utf8))
    }

    // Save one snapshot at a time, folding in clicks received during a write.
    func save() async {
        guard !writing else { return }
        writing = true
        defer { writing = false }
        do {
            while true {
                let state = choices
                try await DM.storageSet("controls", try Self.encode(state))
                if state == choices { break }
            }
        } catch { notice = "Could not save controls." }
    }
    func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if !hydrated {
                let feed = try await DM.storageGet("schedule")
                let saved = try await DM.storageGet("controls")
                choices = Self.decode(Choices.self,saved) ?? Choices()
                schedule = Self.decode(Schedule.self,feed) ?? Schedule()
                hydrated = true
            }
            guard schedule.canLoad(Date()) else { return }
            // Reserve the hour durably, including on interruption and HTTP errors.
            schedule.attempted = Date()
            schedule.error = "Schedule update incomplete"
            try await DM.storageSet("schedule", try Self.encode(schedule))
            do {
                let response = try await DM.http(Library.url)
                guard response.status == 200, !response.truncated else { throw Library.FeedError.invalid }
                let flights = try Library.parse(response.body)
                schedule.flights = flights
                schedule.updated = Date()
                schedule.error = nil
            } catch DMError.permissionDenied { schedule.error = "Network access is off" }
              catch DMError.offline { schedule.error = "Offline" }
              catch { schedule.error = "Schedule unavailable" }
            try await DM.storageSet("schedule", try Self.encode(schedule))
            await reconcile()
        } catch { schedule.error = "Local storage unavailable" }
    }

    func pin(_ f: Flight?) {
        choices.pin = f?.id == choices.pin ? nil : f?.id
        Task { await save() }
    }
    func zone() {
        choices.utc.toggle()
        Task { await save() }
    }
    func changeAlert(_ id:String, flight:Flight?) async {
        let key = "liftoff-" + id
        do {
            if let old = choices.alerts[id] {
                if old > Date() { try await DM.cancelNotification(id:key) }
                choices.alerts[id] = nil
            }
            if let flight, let at = flight.alertDate(Date()) {
                try await DM.scheduleNotification(id:key, title:"Liftoff Board",
                    body:"\(flight.rocket) is scheduled in 10 minutes from \(flight.site).", at:at)
                choices.alerts[id] = at
            }
        } catch {
            notice = choices.alerts[id] != nil ? "Could not cancel reminder. Check notification access." : "Reminder off. Check notification access or limits."
        }
        await save()
    }
    func toggle(_ f:Flight) async {
        guard !busy, !loading else { return }
        busy = true
        notice = nil
        await changeAlert(f.id,flight: choices.alerts[f.id] == nil ? f : nil)
        busy = false
    }
    func reconcile() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let now = Date(), current = schedule.upcoming(now)
        if let pin = choices.pin, !current.contains(where: { $0.id == pin }) {
            choices.pin = nil
            await save()
        }
        for (id,at) in choices.alerts {
            let flight = current.first { $0.id == id }
            if flight?.alertDate(now) != at { await changeAlert(id,flight:flight) }
        }
    }
}
