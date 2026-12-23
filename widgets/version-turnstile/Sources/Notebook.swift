import SwiftUI
import DockMagicKit
import Combine

struct Bookmark: Codable, Equatable {
    var range: String
    var changed: Date?
    func stamp(now: Date, calendar: Calendar = .current) -> String {
        guard let date = changed else { return "Saved" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        switch days {
        case 0: return "Today"
        case 1: return "Yesterday"
        case -1: return "Tomorrow"
        case let d? where d > 1: return "\(d) days ago"
        default: return "Saved"
        }
    }
}

struct Notebook: Codable, Equatable {
    var range = ""
    var versions = ""
    var saved = [Bookmark]()
    var schema = 1

    var report: Report { Report(range, versions) }
    static func decode(_ text: String?) throws -> Notebook {
        guard let text else { return Notebook() }
        let bytes = Data(text.utf8)
        let decoder = JSONDecoder()
        if let book = try? decoder.decode(Notebook.self, from: bytes), book.schema == 1 { return book }
        struct Legacy: Decodable {
            let schema: Int?
            let range: String
            let versions: String
            let saved: [String]?
        }
        let old = try decoder.decode(Legacy.self, from: bytes)
        guard (old.schema ?? 0) == 0 else { throw RuleIssue("Unknown data version.") }
        return Notebook(range: old.range, versions: old.versions, saved: (old.saved ?? []).map { Bookmark(range: $0) })
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 480 * 1024 else { throw RuleIssue("Storage is full. Shorten the list or remove a saved range.") }
        return String(decoding: data, as: UTF8.self)
    }

    static let example = Notebook(range: "^0.2.3", versions: "0.2.3, 0.2.9, 0.2.8-rc.1, 0.3.0",
                                   saved: [Bookmark(range: "~1.4"), Bookmark(range: "1.x || >=2.1.0")])
}

@MainActor
final class Station: ObservableObject {
    enum Phase { case loading, ready, failed }
    static let shared = Station()
    private static let key = "version-turnstile"
    @Published private(set) var book = Notebook()
    @Published private(set) var phase = Phase.loading
    @Published private(set) var report = Report("", "")
    @Published var warning: String?
    @Published var unsaved = false
    @Published var undo: Notebook?
    private var reading = false
    private var writing = false
    private var pending: String?
    private let read: () async throws -> String?
    private let write: (String) async throws -> Void

    init(read: @escaping () async throws -> String? = { try await DM.storageGet(Station.key) },
         write: @escaping (String) async throws -> Void = { try await DM.storageSet(Station.key, $0) }) {
        self.read = read
        self.write = write
    }
    static func model(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> Station {
        if !preview { return .shared }
        let m = Station(read: { nil }, write: { _ in })
        if state == .failed { m.phase = .failed; return m }
        if state == .loading { return m }
        m.phase = .ready
        var page = state == .empty ? Notebook() : Notebook.example
        if example == "Choices" {
            page.range = "~1.4 || >=2.0.0-beta.1 <2.1"
            page.versions = "1.4.8 2.0.0-beta.3 2.1.0 1.5.0 1.4.0 2.0.0"
        }
        if example == "Invalid range" { page.range = "^oops" }
        if example == "Long list" {
            page.range = ">=1.2.3-beta.1 <1.2.3 || 2.x"
            page.versions = "1.2.3-beta.10 1.2.4-alpha 1.0.0 2.0.0+build.098 2.9.9 3.0.0 1.0.0 1.4.9 1.2.0"
        }
        m.book = page
        m.report = page.report
        return m
    }

    func load() async {
        guard !reading, phase != .ready else { return }
        phase = .loading
        reading = true
        defer { reading = false }
        do {
            book = try Notebook.decode(try await read())
            report = book.report
            phase = .ready
        } catch { phase = .failed }
    }
    @discardableResult
    func change(_ new: Notebook, reversible: Bool = true) -> Bool {
        guard phase == .ready, book != new else { return false }
        do {
            pending = try new.encoded()
            warning = nil
            if reversible || new.range.isEmpty && !book.range.isEmpty || new.versions.isEmpty && !book.versions.isEmpty {
                undo = book
            } else if var prior = undo {
                if new.range != book.range { prior.range = new.range }
                if new.versions != book.versions { prior.versions = new.versions }
                undo = prior == new ? nil : prior
            }
            book = new
            report = new.report
            Task { await flush() }
            return true
        } catch {
            warning = (error as? RuleIssue)?.message ?? "Unable to store this edit."
            return false
        }
    }
    func deleteBookmark(at i: Int) {
        guard book.saved.indices.contains(i) else { return }
        var next = book
        next.saved.remove(at:i)
        change(next)
    }
    func restore() {
        if let previous = undo, change(previous) { undo = nil }
    }
    func flush() async {
        guard phase == .ready, !writing else { return }
        writing = true
        defer { writing = false }
        while let text = pending {
            pending = nil
            do {
                try await write(text)
                unsaved = false
            } catch {
                if pending == nil { pending = text }
                unsaved = true
                break
            }
        }
    }
}
