import Foundation
import Combine
import DockMagicKit

struct Reading: Codable, Equatable {
    let time: Date
    let stars: Int
}

struct Plant: Codable, Equatable, Identifiable {
    let id: String
    var name: String { String(id.split(separator: "/").last ?? "") }
    var history: [Reading] = []
    var forks = 0
    var issues: Int?
    var release: String?
    var commit: Date?
    var warning: String?
    var stars: Int { history.last?.stars ?? 0 }
    var color: Int { id.utf8.reduce(0) { ($0 + Int($1)) % 3 } }
    var height: Double { 48 + 61 * min(1, log10(Double(stars) + 1) / 5.7) }
    var weeds: Int { min(7, Int(ceil(log2(Double(issues ?? 0) + 1)))) }
    func phase(_ now: Date) -> String {
        guard let commit else { return "Growing" }
        let age = now.timeIntervalSince(commit) / 86400
        return age <= 7 ? "Blooming" : age >= 60 ? "Drooping" : "Growing"
    }
    mutating func record(_ count: Int, at date: Date) -> Bool {
        let gained = !history.isEmpty && count > stars
        history.append(Reading(time: date, stars: count))
        if history.count > 720 { history.removeFirst(history.count - 720) }
        return gained
    }
}

struct Garden: Codable {
    var pots: [Plant] = []
    var selected = ""
    var attempts: [String: Date] = [:]
    var top: Plant? { pots.filter { !$0.history.isEmpty }.max { $0.stars < $1.stars } }
    static func identifier(_ input: String) -> String? {
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.range(of: #"^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9._-]{1,100}$"#,
                      options: .regularExpression) != nil,
              !s.hasSuffix("/."), !s.hasSuffix("/.."), !s.contains("-/") else { return nil }
        return s.lowercased()
    }
    mutating func reserve(_ id: String, at now: Date) -> Bool {
        attempts = attempts.filter { now.timeIntervalSince($0.value) < 3600 }
        guard attempts[id] == nil, attempts.count < 10 else { return false }
        attempts[id] = now
        return true
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
    static func decode(_ text: String) throws -> Garden {
        try JSONDecoder().decode(Garden.self, from: Data(text.utf8))
    }
}

enum PublicAPI {
    struct Stats: Decodable {
        let stargazers_count: Int
        let forks_count: Int
        let `private`: Bool
    }
    struct Search: Decodable { let total_count: Int; let incomplete_results: Bool }
    struct Release: Decodable { let tag_name: String }
    struct Entry: Decodable {
        struct Commit: Decodable {
            struct Stamp: Decodable { let date: String }
            let committer: Stamp
        }
        let commit: Commit
    }
    enum Problem: Error { case missing, busy, bad }
    static func parse<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        try JSONDecoder().decode(type, from: data)
    }
    static func date(_ string: String) throws -> Date {
        let iso = ISO8601DateFormatter()
        if let d = iso.date(from: string) { return d }
        iso.formatOptions.insert(.withFractionalSeconds)
        guard let d = iso.date(from: string) else { throw Problem.bad }
        return d
    }
    static func get(_ path: String, empty: Int?) async throws -> Data? {
        let r = try await DM.http("https://api.github.com/" + path, headers: ["User-Agent":"Repo-Garden"])
        if r.status == empty { return nil }
        if r.status == 404 { throw Problem.missing }
        if [403,429].contains(r.status) { throw Problem.busy }
        guard r.status == 200, !r.truncated else { throw Problem.bad }
        return r.body
    }
    typealias Request = @Sendable (String, Int?) async throws -> Data?
    static func fetch(_ previous: Plant, request: Request = { try await get($0, empty: $1) }) async -> (Plant, Bool) {
        var p = previous
        let path = "repos/" + p.id
        do {
            guard let data = try await request(path,nil) else { throw Problem.bad }
            let stats = try parse(Stats.self, data)
            guard !stats.private, stats.stargazers_count >= 0, stats.forks_count >= 0 else { throw Problem.bad }
            let gained = p.record(stats.stargazers_count, at: Date())
            p.forks = stats.forks_count
            var stale = [String]()
            do {
                if let d = try await request(path + "/commits?per_page=1", 409) {
                    let commits = try parse([Entry].self, d)
                    p.commit = try commits.first.map { try date($0.commit.committer.date) }
                } else { p.commit = nil }
            } catch { stale.append("commit") }
            do {
                let repo = p.id.replacingOccurrences(of: "/", with: "%2F")
                guard let d = try await request("search/issues?q=repo%3A" + repo + "%20is%3Aissue%20is%3Aopen&per_page=1",nil) else { throw Problem.bad }
                let result = try parse(Search.self, d)
                guard !result.incomplete_results, result.total_count >= 0 else { throw Problem.bad }
                p.issues = result.total_count
            } catch { stale.append("issues") }
            do {
                if let d = try await request(path + "/releases/latest", 404) {
                    p.release = String(try parse(Release.self, d).tag_name.prefix(256))
                } else { p.release = nil }
            } catch { stale.append("release") }
            p.warning = stale.isEmpty ? nil : "Couldn’t update " + stale.joined(separator: ", ")
            return (p, gained)
        } catch Problem.missing { p.warning = "Public repository not found" }
        catch Problem.busy { p.warning = "Request limit reached" }
        catch DMError.offline { p.warning = "Offline" }
        catch DMError.permissionDenied { p.warning = "Network access needed" }
        catch { p.warning = "Update failed" }
        return (p, false)
    }
}

@MainActor final class GardenModel: ObservableObject {
    static let shared = GardenModel()
    @Published var garden = Garden()
    @Published var ready = false
    @Published var busy = Set<String>()
    @Published var flashes: [String:Date] = [:]
    @Published var draft = ""
    @Published var notice = ""
    private var saves: Task<Bool,Never>?
    private var tick: AnyCancellable?
    private init() {
        tick = DM.refreshes.filter { $0 == "repo-garden" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.refresh() } }
        Task {
            do {
                if let text = try await DM.storageGet("garden") { garden = try Garden.decode(text) }
                draft = try await DM.storageGet("draft") ?? ""
                ready = true
                await refresh()
            } catch { notice = "Couldn’t open saved plants. Reopen the app." }
        }
    }
    // Serialize snapshots so rapid typing or selection never overwrites a newer save.
    @discardableResult private func save(_ key: String = "garden", _ value: String? = nil) -> Task<Bool,Never> {
        let last = saves
        let text = value ?? garden.encoded
        let job = Task {
            _ = await last?.value
            if let text {
                do { try await DM.storageSet(key, text); return true } catch {}
            }
            notice = "Couldn’t save changes. Check storage."
            return false
        }
        saves = job
        return job
    }
    func edit(_ input: String) {
        guard ready else { return }
        draft = String(input.prefix(140))
        notice = ""
        save("draft", draft)
    }
    func select(_ id: String) {
        garden.selected = id
        notice = ""
        save()
    }
    func remove(_ id: String) {
        garden.pots.removeAll { $0.id == id }
        flashes[id] = nil
        select(garden.pots.first?.id ?? "")
    }
    func add() {
        guard ready else { return }
        guard let id = Garden.identifier(draft) else { notice = "Enter a public name in the form owner/repository."; return }
        guard !garden.pots.contains(where: { $0.id == id }) else {
            select(id); notice = "That plant is already on your sill."; return
        }
        guard garden.pots.count < 9 else { notice = "All nine pots are full. Remove a plant to make room."; return }
        guard !busy.contains(id), garden.reserve(id, at: Date()) else {
            notice = "Hourly limit reached. Try again in an hour."; return
        }
        garden.pots.append(Plant(id: id))
        garden.selected = id
        edit("")
        start(id)
    }
    func refresh() async {
        guard ready else { return }
        for p in garden.pots where !busy.contains(p.id) {
            if garden.reserve(p.id, at: Date()) { start(p.id) }
        }
    }
    private func start(_ id: String) {
        busy.insert(id)
        let saved = save()
        Task {
            defer { busy.remove(id) }
            guard await saved.value, let p = garden.pots.first(where: { $0.id == id }) else { return }
            let (result, gained) = await PublicAPI.fetch(p)
            guard let index = garden.pots.firstIndex(where: { $0.id == id }) else { return }
            garden.pots[index] = result
            if gained { flashes[id] = Date() }
            save()
        }
    }
}
