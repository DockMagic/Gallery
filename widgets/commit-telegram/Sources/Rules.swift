import Foundation
import DockMagicKit
import Combine

struct Letter: Codable, Equatable {
    static let types = ["feat","fix","refactor","docs","test","chore"]
    var kind = "feat", scope = "", summary = "", body = "", breaking = ""
    static func single(_ s: String) -> String {
        s.split(whereSeparator: \.isNewline).joined(separator:" ").trimmingCharacters(in:.whitespaces)
    }
    var title: String { Self.single(summary) }
    var area: String { Self.single(scope) }
    var note: String { breaking.trimmingCharacters(in:.whitespacesAndNewlines) }
    var header: String {
        kind + (area.isEmpty ? "" : "(\(area))") + (note.isEmpty ? "" : "!") + ": " + title
    }
    var level: Int { Self.level(header.count) }
    static func level(_ n:Int) -> Int { n > 72 ? 2 : n > 50 ? 1 : 0 }
    var problem: String? {
        if !Self.types.contains(kind) { return "Choose a type" }
        if area.contains("(") || area.contains(")") { return "Remove scope parentheses" }
        return title.isEmpty ? "Add a summary" : nil
    }
    var hint: String {
        let first = title.lowercased().prefix(while: \.isLetter)
        var hints = [String]()
        if first == "fixed" || first == "added" { hints.append(first == "fixed" ? "Try “fix”" : "Try “add”") }
        if title.hasSuffix(".") { hints.append("Skip the final period") }
        return hints.joined(separator:" · ")
    }
    static func wrap(_ text:String) -> String {
        var out = [String]()
        for line in text.split(omittingEmptySubsequences:false, whereSeparator: \.isNewline) {
            var rest = line
            while rest.countUnder73 > 72 {
                let chunk = rest.prefix(72)
                if rest.dropFirst(72).first?.isWhitespace == true {
                    out.append(String(chunk))
                    rest = rest.dropFirst(73)
                } else if let i = chunk.lastIndex(where: \.isWhitespace), i != chunk.startIndex {
                    out.append(String(rest[..<i]))
                    rest = rest[rest.index(after:i)...]
                } else {
                    out.append(String(chunk))
                    rest = rest.dropFirst(72)
                }
            }
            out.append(String(rest))
        }
        return out.joined(separator:"\n")
    }
    var message: String {
        let paragraph = body.trimmingCharacters(in:.whitespacesAndNewlines)
        return [header, paragraph.isEmpty ? "" : Self.wrap(paragraph), note.isEmpty ? "" : Self.wrap("BREAKING CHANGE: " + note)].filter{ !$0.isEmpty }.joined(separator:"\n\n")
    }
}
private extension Substring {
    var countUnder73: Int { prefix(73).count }
}
struct Receipt: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var letter: Letter
}
struct Ledger: Codable, Equatable {
    var draft = Letter()
    var records = [Receipt]()
    var editing: UUID?
    var parked: Letter?
    var version = 1
    func week(_ now: Date, calendar: Calendar = .current) -> Int {
        guard let span = calendar.dateInterval(of:.weekOfYear, for:now) else { return 0 }
        return records.filter{ $0.date >= span.start && $0.date < span.end && $0.date <= now }.count
    }
    mutating func edit(_ receipt:Receipt) {
        guard editing == nil else { return }
        parked = draft
        editing = receipt.id
        draft = receipt.letter
    }
    mutating func clear() {
        draft = parked ?? Letter()
        parked = nil
        editing = nil
    }
    mutating func finish(_ date:Date) {
        guard draft.problem == nil else { return }
        if let editing, let i = records.firstIndex(where: { $0.id == editing }) {
            records[i].letter = draft
        } else { records.insert(Receipt(date:date, letter:draft),at:0) }
        clear()
    }
    enum Issue: Error { case incompatible }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String?) throws -> Ledger {
        guard let raw else { return Ledger() }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        if let book = try? decoder.decode(Ledger.self,from:data), book.version == 1,
           Set(book.records.map(\.id)).count == book.records.count { return book }
        struct Legacy: Decodable { let draft:Letter; let records:[Receipt]; let version:Int? }
        if let old = try? decoder.decode(Legacy.self,from:data), (old.version ?? 0) == 0 {
            return Ledger(draft:old.draft,records:old.records)
        }
        throw Issue.incompatible
    }
}

final class Office: ObservableObject {
    static let shared = Office()
    enum Status { case loading, ready, failed, unsaved }
    @Published var status = Status.loading
    @Published var book = Ledger() { didSet { save() } }
    @Published var now = Date()
    @Published var tears = 0
    private var changes = Set<AnyCancellable>()
    private var writing = false
    private init() {
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink { [weak self] _ in self?.now = Date() }.store(in:&changes)
        }
        load()
    }
    func load() {
        status = .loading
        Task { @MainActor in
            do {
                book = try Ledger.read(try await DM.storageGet("telegrams"))
                status = .ready
            } catch { status = .failed }
        }
    }
    func save() {
        guard !writing, status == .ready || status == .unsaved else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            repeat {
                let snap = book
                do {
                    try await DM.storageSet("telegrams",try snap.encode())
                    if status != .ready { status = .ready }
                } catch { status = .unsaved }
                if book == snap { break }
            } while true
        }
    }
}
