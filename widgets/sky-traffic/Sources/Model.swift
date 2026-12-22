import DockMagicKit
import SwiftUI

@MainActor
final class TrafficModel: ObservableObject {
    static let shared = TrafficModel()
    @Published var book = Journal()
    @Published var ready = false
    @Published var loading = false
    @Published var storageProblem: String?
    @Published var searching = false
    @Published var choices: [Town] = []
    @Published var searchNote: String?
    var popupOpen = false
    private var restoring = false
    private var saving = false
    private var dirty = false
    private var generation = 0
    private var lookup = 0
    private let key = "traffic.v1"

    func restore() async {
        guard !ready, !restoring else { return }
        restoring = true
        defer { restoring = false }
        do {
            if let value = try await DM.storageGet(key) { book = try Journal.decode(value) }
            ready = true
            storageProblem = nil
        } catch { storageProblem = "Could not read the logbook" }
    }

    func save() {
        guard ready else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, book.encoded())
                    storageProblem = nil
                } catch { storageProblem = "Changes could not be saved" }
            }
            saving = false
        }
    }

    func edit(_ query: String) {
        lookup += 1
        choices = []
        searchNote = nil
        searching = false
        book.query = String(query.prefix(100))
        save()
    }

    func find() {
        let term = book.query.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !searching, term.count >= 2, let url = Town.search(term) else {
            searchNote = "Enter at least two letters."
            return
        }
        searching = true
        searchNote = nil
        choices = []
        let token = lookup
        Task {
            defer { if token == lookup { searching = false } }
            do {
                let r = try await DM.http(url)
                guard token == lookup else { return }
                if r.status == 429 { searchNote = "Town search limit reached. Try later."; return }
                guard r.status == 200, !r.truncated else { throw FeedError.invalid }
                choices = try Town.parse(r.body)
                if choices.isEmpty { searchNote = "No matches. Try a larger town nearby." }
            } catch {
                if token == lookup { searchNote = "Town search unavailable. Check network access." }
            }
        }
    }

    func setRadius(_ radius: Double) {
        book.radiusDraft = nil
        save()
        configure(book.town,radius)
    }
    func configure(_ town: Town?, _ radius: Double) {
        if let town, town != book.town { edit("") }
        guard book.town != town || book.radius != radius else { return }
        generation += 1
        book.reset(town:town, radius:radius)
        loading = false
        save()
        Task { await refresh(open:true) }
    }
    func follow(_ id: String) {
        book.following = book.following == id ? nil : id
        save()
    }
    func refresh(open: Bool, manual: Bool = false) async {
        await restore()
        let now = Date().timeIntervalSince1970
        guard ready, !loading, let town = book.town, now >= book.retryAfter,
              manual || book.due(now:now, open:open) else { return }
        let version = generation, radius = book.radius
        loading = true
        book.lastRequest = now
        defer { if generation == version { loading = false; save() } }
        do {
            var combined = Report(time: .infinity, planes:[])
            var ids = Set<String>()
            for url in town.point.requests(radius:radius) {
                let response = try await DM.http(url)
                guard version == generation else { return }
                if response.status == 429 { throw FeedError.limited }
                guard response.status == 200 else { throw FeedError.http(response.status) }
                guard !response.truncated else { throw FeedError.invalid }
                let result = try Report.parse(response.body, center:town.point, radius:radius)
                combined.time = min(combined.time,result.time)
                combined.planes += result.planes.filter { ids.insert($0.id).inserted }
            }
            guard combined.time >= (book.report?.time ?? 0), combined.time <= now + 120 else { throw FeedError.invalid }
            book.accept(combined)
        } catch {
            guard version == generation else { return }
            book.retryAfter = 0
            switch error {
            case FeedError.limited: book.limit(now:now)
            case FeedError.http(let code): book.issue = "Feed unavailable (\(code))"
            case DMError.offline: book.issue = "Offline"
            case DMError.permissionDenied: book.issue = "Network access needed"
            case DMError.tooMany: book.issue = "Request limit reached"
            case FeedError.invalid: book.issue = "Incomplete traffic report"
            default: book.issue = "Could not load traffic"
            }
            if book.retryAfter == 0 { DM.retryRefresh("sky-traffic") }
        }
    }
}

struct Face {
    var book: Journal
    var loading: Bool
    var problem: String?
    var preview = false
    var planes: [Aircraft] { book.report?.sorted(highest:book.highest) ?? [] }
    var followed: Aircraft? { book.report?.planes.first { $0.id == book.following } }
    var now: Double { Date().timeIntervalSince1970 }
    var setup: Bool { book.town == nil && !loading && problem == nil }
    var old: Bool { book.report.map { now - $0.time > 660 || book.issue != nil } ?? false }
    var issue: String? { problem ?? book.issue }
    @MainActor init(_ m: TrafficModel) {
        book = m.book
        loading = m.loading || (!m.ready && m.storageProblem == nil)
        problem = m.storageProblem
    }
    init(_ state: PreviewState?, _ example: String?) {
        book = Journal()
        loading = state == .loading
        preview = true
        if state == .empty { return }
        book.town = Town(id:1,name:"Oxford",latitude:51.75,longitude:-1.26,admin1:"England",country:"United Kingdom")
        if loading { return }
        let sample: [(String,String,Double,Double,Double,Double,Double)] = [
            ("BAW284","United Kingdom", 0.065,0.16, 42, 2438, 149),
            ("KLM76A","Netherlands", 0.19,-0.23, 103, 5810, 182),
            ("AFR16Q","France",-0.17,-0.4, 214, 9740, 233),
            ("EZY43L","United Kingdom",0.26,0.37, 320, 6620, 214),
            ("DLH91T","Germany",-0.31,0.2, 80, 10500, 241),
            ("SAS519","Sweden",-0.12,0.61, 177, 8940, 219),
            ("IBE34R","Spain",0.04,-0.66, 17, 11000, 237),
            ("AAL106","United States",0.39,-0.22, 131, 8020, 221)]
        let time = Date().timeIntervalSince1970 - (state == .failed ? 1380 : 12)
        var flights: [Aircraft] = []
        for s in sample {
            let p = Point(lat:51.75+s.2, lon: -1.26+s.3)
            let d = book.town!.point.project(p)
            flights.append(Aircraft(id:s.0,call:s.0,country:s.1,point:p,time:time,
                                    metres:s.5,speed:s.6,track:s.4,distance:hypot(d.x,d.y)))
        }
        book.accept(Report(time:time, planes:example == "Quiet" ? [] : flights))
        if state == .failed { book.limit(now:time) }
        if example == "Radius" { book.radiusDraft = "42" }
        if example == "Follow" {
            book.highest = true
            book.following = "BAW284"
            book.trails["BAW284"] = (0...7).map { i in
                Point(lat:51.54+Double(i)*0.039,lon: -1.43+Double(i*i)*0.0068)
            }
        }
    }
}
