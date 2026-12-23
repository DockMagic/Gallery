import Foundation
import Combine
import DockMagicKit

struct Entry: Identifiable, Codable, Equatable {
    var id = UUID()
    var host: String
    var kind: Kind
    var date: Date
    var answer: Answer
}

struct Watch: Identifiable, Codable, Equatable {
    var id = UUID()
    var target: Target
    var answer: Answer?
    var checked: Date?
    var alerted: Bool?
    var log: [Entry]? = []
    static let changeLimit = 200

    // Keep the baseline, then the most recent changes in observation order.
    mutating func trimHistory(keeping changes: Int = Watch.changeLimit) {
        guard let count = log?.count, count > changes + 1 else { return }
        log?.removeSubrange(1..<(count - changes))
    }

    var matches: Bool { answer?.values.contains(where: target.accepts) == true }
    var status: String { answer == nil ? "Awaiting answer" : matches ? "Matched" : "Waiting" }

    mutating func observe(_ new: Answer, at date: Date) -> Bool {
        if answer?.sameData(new) != true {
            if log == nil { log = [] }
            log?.append(Entry(host: target.host, kind: target.kind, date: date, answer: new))
            trimHistory()
        }
        checked = date
        answer = new
        guard matches, alerted != true else { return false }
        alerted = true
        return true
    }

    mutating func change(to new: Target) {
        guard target != new else { return }
        if target.host != new.host || target.kind != new.kind {
            answer = nil
            checked = nil
        }
        target = new
        alerted = false
    }
}

struct Book: Codable, Equatable {
    static let currentVersion = 2
    var version: Int? = currentVersion
    var watches: [Watch] = []
    var draft: Draft?
    var alertsOff: Bool?
    var matched: Int { watches.filter(\.matches).count }
    var countLabel: String { "\(matched) of \(watches.count)" }
    var history: [Entry] { watches.flatMap { $0.log ?? [] }.sorted { $0.date > $1.date } }
}

struct Archive {
    private(set) var loaded = false
    enum Problem: Error { case locked, unreadable, full }

    mutating func read(_ data: Data?) throws -> Book {
        loaded = false
        guard let data else { loaded = true; return Book() }
        var book: Book
        if let current = try? JSONDecoder().decode(Book.self, from: data) {
            book = current
        } else {
            book = Book(version: 0, watches: try JSONDecoder().decode([Watch].self, from: data))
        }
        let version = book.version ?? 0
        guard version <= Book.currentVersion, Set(book.watches.map(\.id)).count == book.watches.count,
              book.watches.allSatisfy({ DNS.host($0.target.host) == $0.target.host }) else {
            throw Problem.unreadable
        }
        for i in book.watches.indices {
            book.watches[i].trimHistory()
            if book.watches[i].alerted == nil {
                book.watches[i].alerted = book.watches[i].matches
            }
            // Older archives already removed quotes. Trim pasted tokens only once.
            if version < 2, book.watches[i].target.kind == .TXT {
                let token = book.watches[i].target.expected.trimmingCharacters(in: .whitespacesAndNewlines)
                // Whitespace alone was valid only inside quotes.
                if !token.isEmpty { book.watches[i].target.expected = token }
            }
        }
        book.version = Book.currentVersion
        loaded = true
        return book
    }

    // A long TXT value can fill the file even with a bounded number of readings.
    // Only shorten histories if necessary, keeping the first and latest readings.
    func fittingSnapshot(_ book: Book) throws -> (data: Data, trimmed: Book?) {
        do { return (try save(book), nil) }
        catch Problem.full {
            var limit = Watch.changeLimit
            var smaller = book
            while limit > 1 {
                limit = max(1, limit / 2)
                for i in smaller.watches.indices { smaller.watches[i].trimHistory(keeping: limit) }
                do { return (try save(smaller), smaller) }
                catch Problem.full { continue }
            }
            throw Problem.full
        }
    }

    func save(_ book: Book) throws -> Data {
        guard loaded else { throw Problem.locked }
        let data = try JSONEncoder().encode(book)
        guard data.count < 5_000_000 else { throw Problem.full }
        return data
    }
}

enum Trouble: String {
    case offline = "Offline"
    case denied = "Network access is off"
    case service = "Resolver error"
    case limit = "Request limit reached"
    case failed = "Lookup failed"
}

final class Observatory: ObservableObject {
    static let shared = Observatory()
    @Published private(set) var book = Book()
    @Published private(set) var ready = false
    @Published private(set) var readError = false
    @Published private(set) var saveMessage: String?
    var saveError: Bool { saveMessage != nil }
    @Published private(set) var trouble: [UUID:Trouble] = [:]
    @Published private(set) var checking = false
    @Published private(set) var sweep = 0
    @Published private(set) var lastLit: UUID?
    @Published private(set) var muted = false
    private let location = "observations.json"
    private var archive = Archive()
    private var loading = false
    private var writing = false
    private var revision = 0
    private var saved = 0
    private var queue = Set<UUID>()
    private var tick: AnyCancellable?

    private init() {
        tick = DM.refreshes.filter { $0 == "record-telescope" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    await self.load()
                    self.check()
                }
            }
    }

    @MainActor func load() async {
        guard !ready, !loading else { return }
        loading = true
        readError = false
        defer { loading = false }
        do {
            let bytes = try await DM.dataGet(location)
            book = try archive.read(bytes)
            ready = true
        } catch { readError = true }
    }

    @MainActor private func changed() {
        guard ready else { return }
        revision += 1
        Task { await flush() }
    }

    // Coalesce edits that arrive while the previous snapshot is being written.
    @MainActor func flush() async {
        guard ready, !writing else { return }
        writing = true
        defer { writing = false }
        do {
            while saved < revision {
                let current = revision
                let snapshot = try archive.fittingSnapshot(book)
                try await DM.dataSet(location, snapshot.data)
                if revision == current, let trimmed = snapshot.trimmed { book = trimmed }
                saved = current
            }
            saveMessage = nil
        } catch Archive.Problem.full {
            saveMessage = "Unsaved changes exceed the 5 MB archive limit. Shorten the draft or remove an unused watch."
        } catch {
            saveMessage = "Couldn’t save changes. The last saved chart is still available."
        }
    }

    @MainActor func draft(_ draft: Draft?) {
        guard ready else { return }
        book.draft = draft
        changed()
    }

    @MainActor func commit(_ target: Target, id: UUID?) -> UUID? {
        guard ready else { return nil }
        let selected: UUID
        if let id {
            guard let i = book.watches.firstIndex(where: { $0.id == id }) else { return nil }
            book.watches[i].change(to: target)
            selected = id
        } else {
            let watch = Watch(target: target, alerted: false)
            book.watches.append(watch)
            selected = watch.id
        }
        book.draft = nil
        changed()
        check(selected)
        return selected
    }

    @MainActor func remove(_ id: UUID) {
        guard ready else { return }
        book.watches.removeAll { $0.id == id }
        if book.draft?.id == id { book.draft = nil }
        trouble[id] = nil
        queue.remove(id)
        changed()
    }

    @MainActor func check(_ id: UUID? = nil) {
        guard ready, !book.watches.isEmpty, id == nil || book.watches.contains(where: { $0.id == id }) else { return }
        if let id { queue.insert(id) } else { queue.formUnion(book.watches.map(\.id)) }
        sweep += 1
        guard !checking else { return }
        checking = true
        Task { await poll() }
    }

    @MainActor private func poll() async {
        defer {
            checking = false
            // A watch can be added while the notification is in flight.
            if !queue.isEmpty {
                checking = true
                Task { await poll() }
            }
        }
        var notify: [Watch] = []
        while let item = book.watches.filter({ queue.contains($0.id) }).min(by: {
            ($0.checked ?? .distantPast) < ($1.checked ?? .distantPast)
        }) {
            let target = item.target
            let batch = book.watches.filter { queue.contains($0.id) && $0.target.query == target.query }
            queue.subtract(batch.map(\.id))
            var failure: Trouble?
            var answer: Answer?
            do {
                let r = try await DM.http(target.query)
                guard r.status == 200, !r.truncated else { throw DNS.Issue.refused }
                answer = try DNS.parse(r.text, for: target)
            } catch DMError.offline { failure = .offline }
              catch DMError.permissionDenied { failure = .denied }
              catch DMError.tooMany { failure = .limit }
              catch DNS.Issue.refused { failure = .service }
              catch { failure = .failed }
            for original in batch {
                guard let i = book.watches.firstIndex(where: { $0.id == original.id && $0.target == original.target }) else { continue }
                trouble[original.id] = failure
                if let answer {
                    let lit = book.watches[i].matches
                    if book.watches[i].observe(answer, at: Date()) { notify.append(book.watches[i]) }
                    if !lit && book.watches[i].matches { lastLit = original.id }
                    changed()
                }
            }
        }
        queue.removeAll()
        if !trouble.isEmpty { DM.retryRefresh("record-telescope") }
        let live = notify.filter { a in book.watches.contains { $0.id == a.id && $0.target == a.target } }
        guard let first = live.first else { return }
        let body = live.count == 1 ? "\(first.target.host) · \(first.target.kind.rawValue) now matches." :
            "\(live.count) DNS records matched for the first time. Open the star chart to see them."
        do {
            try await DM.notify(title: "Record Telescope", body: body, sound: true)
            muted = false
            if book.alertsOff == true { book.alertsOff = false; changed() }
        } catch {
            muted = true
            book.alertsOff = true
            changed()
        }
    }
}
