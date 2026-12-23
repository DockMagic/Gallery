import SwiftUI
import DockMagicKit
import Combine

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
struct Passage: Codable, Identifiable, Equatable {
    var id = UUID()
    var quote = "", book = "", author = "", page = "", tags = "", thought = ""
    var seen: Date?
    var valid: Bool { !quote.clean.isEmpty }
    var source: String {
        [author.clean, book.clean, page.clean.isEmpty ? "" : "p. " + page.clean].filter { !$0.isEmpty }.joined(separator: ", ")
    }
    var attributed: String { quote.clean + (source.isEmpty ? "" : "\n— " + source) }
    var markdown: String {
        let block = quote.clean.components(separatedBy: .newlines).map { "> " + $0 }.joined(separator:"\n")
        return [block, source.isEmpty ? "" : "— " + source, tags.clean.isEmpty ? "" : "**Tags**  " + tags.clean, thought.clean].filter { !$0.isEmpty }.joined(separator:"\n\n")
    }
    func matches(_ q: String) -> Bool {
        q.clean.isEmpty || [quote,book,author,page,tags,thought].contains { $0.range(of:q.clean,options:[.caseInsensitive,.diacriticInsensitive]) != nil }
    }
    static let sample = Passage(quote:"The woods are lovely, dark and deep,\nBut I have promises to keep.",book:"New Hampshire",author:"Robert Frost",page:"87",tags:"winter, resolve",thought:"The little pause before “But” feels like a whole evening spent among the trees.")
}
struct Library: Codable {
    var entries = [Passage]()
    var today: UUID?
    var day: Date?
    var draft: Passage?
    var version: Int? = 1
    var current: Passage? { entries.first { $0.id == today } }
    var markdown: String { "# Commonplace\n\n" + entries.map(\.markdown).joined(separator:"\n\n---\n\n") }
    static func read(_ data: Data) throws -> Library {
        let decoder = JSONDecoder()
        var book: Library
        if let old = try? decoder.decode([Passage].self,from:data) { book = Library(entries:old) }
        else { book = try decoder.decode(Self.self,from:data) }
        guard (book.version ?? 0) <= 1, Set(book.entries.map(\.id)).count == book.entries.count else { throw CocoaError(.fileReadCorruptFile) }
        return book
    }
    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 5_000_000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return data
    }
    @discardableResult mutating func choose(_ now: Date, another: Bool = false, calendar: Calendar = .current) -> Bool {
        guard !entries.isEmpty else { return false }
        if !another, current != nil, day == calendar.startOfDay(for:now) { return false }
        let choices = entries.indices.filter { entries.count == 1 || entries[$0].id != today }
        guard let i = choices.min(by:{ (entries[$0].seen ?? .distantPast) < (entries[$1].seen ?? .distantPast) }) else { return false }
        today = entries[i].id
        day = calendar.startOfDay(for:now)
        entries[i].seen = now
        return true
    }
    mutating func commit(_ now: Date) {
        guard var p = draft, p.valid else { return }
        p.quote = p.quote.clean
        if let i = entries.firstIndex(where:{$0.id == p.id}) {
            p.seen = entries[i].seen
            entries[i] = p
        } else { entries.append(p) }
        draft = nil
        choose(now)
    }
}
@MainActor final class Shelf: ObservableObject {
    static let shared = Shelf()
    @Published var book = Library()
    @Published var state = "Opening"
    @Published var issue = ""
    private var busy = false
    private var revision = 0
    private let file = "commonplace.json"
    private var listeners = Set<AnyCancellable>()
    init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main).sink { [weak self] _ in self?.advance() }.store(in:&listeners)
        }
    }
    func load() {
        if state.isEmpty { advance(); return }
        guard !busy else { return }
        busy = true
        state = "Opening"
        Task {
            do {
                if let data = try await DM.dataGet(file) { book = try Library.read(data) }
                state = ""
                busy = false
                advance()
            } catch { busy = false; state = "Retry" }
        }
    }
    func advance(_ another: Bool = false) {
        guard state.isEmpty else { return }
        var b = book
        if b.choose(Date(),another:another) { book = b; save() }
    }
    func save() {
        revision &+= 1
        guard !busy, state.isEmpty else { return }
        busy = true
        Task {
            while true {
                let r = revision
                do {
                    let data = try book.encoded()
                    try await DM.dataSet(file,data)
                    if !issue.isEmpty { issue = "" }
                } catch {
                    issue = (error as? CocoaError)?.code == .fileWriteOutOfSpace ? "Not saved · Over 5 MB" : "Changes not saved"
                }
                if r == revision { break }
            }
            busy = false
        }
    }
}
