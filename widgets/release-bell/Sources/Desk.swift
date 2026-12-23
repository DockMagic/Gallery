import Foundation
import Combine
import DockMagicKit

struct Edition: Codable {
    let id: Int
    let tag_name: String
    let published_at: Date
    let html_url: String
    var body: String?

    static func parse(_ data: Data) throws -> Edition? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let items = try decoder.decode([Edition].self, from: data)
        guard var item = items.max(by: { ($0.published_at,$0.id) < ($1.published_at,$1.id) }) else { return nil }
        guard let url = URL(string:item.html_url), url.scheme == "https", url.host == "github.com",
              url.user == nil, url.path.contains("/releases/"), !item.tag_name.isEmpty else { throw URLError(.badServerResponse) }
        item.body = item.body?.split(whereSeparator: {$0.isNewline}).compactMap { line -> String? in
            let s = line.trimmingCharacters(in: CharacterSet(charactersIn:" #*-\t"))
                .replacingOccurrences(of:#"\[([^\]]+)\]\([^)]+\)"#,with:"$1",options:.regularExpression)
                .replacingOccurrences(of:"**",with:"")
            return s.isEmpty ? nil : String(s.prefix(240))
        }.prefix(2).joined(separator:"\n")
        return item
    }
    static func date(_ date: Date, time: Bool = false, zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = time ? "MMM d, yyyy · HH:mm" : "MMM d, yyyy"
        return f.string(from:date)
    }
}

struct Project: Codable, Identifiable {
    var id = UUID()
    let name: String
    var latest: Edition?
    var unseen = false
    var scheduled: Date?
    var checked: Date?
    var error: String?
    mutating func accept(_ item: Edition?, at now: Date) -> Bool {
        let changed = latest?.id != item?.id
        let ring = checked != nil && changed && item != nil && (latest == nil || item!.published_at >= latest!.published_at)
        if changed { unseen = ring }
        latest = item
        checked = now
        error = nil
        return ring
    }
}

struct Ledger: Codable {
    var projects = [Project]()
    var draft = ""
    var attempts = [Date]()
    var pause: Date?
    var muted = false
    var count: Int { projects.filter(\.unseen).count }
    mutating func markSeen(_ project: Project) {
        guard let index = projects.firstIndex(where: {
            $0.id == project.id && $0.latest?.id == project.latest?.id
        }) else { return }
        projects[index].unseen = false
    }
    mutating func markAllSeen() {
        for index in projects.indices { projects[index].unseen = false }
    }
    static func valid(_ name:String) -> Bool {
        name.range(of:#"^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_.-]{1,100}$"#, options:.regularExpression) != nil && !name.hasSuffix("/.") && !name.hasSuffix("/..")
    }
    mutating func reserve(_ now:Date) -> Bool {
        attempts.removeAll { now.timeIntervalSince($0) >= 3600 }
        guard attempts.count < 45, (pause ?? .distantPast) <= now else { return false }
        attempts.append(now)
        return true
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s:String) throws -> Ledger { try JSONDecoder().decode(Self.self,from:Data(s.utf8)) }
}

@MainActor final class Desk: ObservableObject {
    static let shared = Desk()
    @Published var book = Ledger()
    @Published var loaded = false
    @Published var message = ""
    @Published var strike = 0
    @Published var active: UUID?
    private var loading = false
    private var saving = false
    private var dirty = false
    private var running = false
    private var queue = [UUID]()
    private let key = "release-bell.v1"
    private var tick: AnyCancellable?
    private init() {
        tick = DM.refreshes.filter { $0 == "release-bell" }.receive(on:RunLoop.main).sink { _ in
            Task { @MainActor in await Desk.shared.refresh() }
        }
    }
    func refresh() async {
        if !loaded {
            guard !loading else { return }
            loading = true
            defer { loading = false }
            do {
                if let s = try await DM.storageGet(key) { book = try Ledger.read(s) }
                loaded = true
            } catch { message = "Could not load saved projects."; return }
        }
        let now = Date()
        enqueue(book.projects.filter { now.timeIntervalSince($0.scheduled ?? .distantPast) >= 3595 }.map(\.id))
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do { try await DM.storageSet(key,book.encode()) }
                catch { message = "Changes could not be saved." }
            }
            saving = false
        }
    }
    func add() {
        let name = book.draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard Ledger.valid(name) else { message = "Enter a public project as owner/repository."; return }
        guard !book.projects.contains(where:{$0.name.lowercased() == name.lowercased()}) else { message = "Already watching this project."; return }
        guard book.projects.count < 30 else { message = "Watching 30 projects. Remove one to add another."; return }
        let p = Project(name:name)
        book.projects.insert(p,at:0)
        book.draft = ""
        message = ""
        save()
        enqueue([p.id])
    }
    func markSeen(_ project: Project) {
        book.markSeen(project)
        save()
    }
    func markAllSeen() {
        book.markAllSeen()
        save()
    }
    func open(_ p:Project) async {
        guard let release = p.latest else { return }
        do {
            try await DM.openURL(release.html_url)
            markSeen(p)
        } catch { message = "Allow links to open release pages." }
    }
    private func enqueue(_ ids:[UUID]) {
        for id in ids where active != id && !queue.contains(id) { queue.append(id)
            if let i = book.projects.firstIndex(where:{$0.id == id}) { book.projects[i].scheduled = Date() } }
        guard !running, !queue.isEmpty else { return }
        running = true
        Task {
            var arrivals = [String]()
            while !queue.isEmpty {
                let id = queue.removeFirst()
                guard let p = book.projects.first(where:{$0.id == id}) else { continue }
                guard book.reserve(Date()) else {
                    fail(id,"Request limit reached. Waiting for the next check.")
                    continue
                }
                active = id
                save()
                do {
                    let r = try await DM.http("https://api.github.com/repos/\(p.name)/releases?per_page=5",headers:["User-Agent":"Release-Bell"])
                    switch r.status {
                    case 200:
                        let item = try Edition.parse(r.body)
                        if let i = book.projects.firstIndex(where:{$0.id == id}),
                           book.projects[i].accept(item,at:Date()), let item {
                            strike += 1
                            arrivals.append(p.name + " " + item.tag_name)
                        }
                    case 403,429:
                        book.pause = Date().addingTimeInterval(3600)
                        fail(id,"Access limited. Paused for an hour.")
                    case 404: fail(id,"Project not found. Check the public name.")
                    default: fail(id,"Service unavailable.")
                    }
                } catch DMError.permissionDenied { fail(id,"Allow network access to check releases.") }
                catch DMError.offline { fail(id,"Offline.") }
                catch { fail(id,"Could not read releases.") }
                active = nil
                save()
                try? await Task.sleep(for:.seconds(2))
            }
            running = false
            if !arrivals.isEmpty {
                let extra = arrivals.count > 1 ? " and \(arrivals.count - 1) more" : ""
                do {
                    try await DM.notify(title:"Release Bell",body:arrivals[0]+extra,sound:true)
                    book.muted = false
                } catch { book.muted = true }
                save()
            }
        }
    }
    private func fail(_ id:UUID,_ text:String) {
        if let i = book.projects.firstIndex(where:{$0.id == id}) {
            book.projects[i].error = text
            save()
        }
    }
}
