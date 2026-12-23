import SwiftUI
import DockMagicKit
import Combine

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
struct Letter: Identifiable, Codable {
    var id = UUID()
    var name, gift, occasion: String
    var created = Date()
    var draft: String?
    var method: String?
    func due(_ now: Date, _ cal: Calendar = .current) -> Bool {
        method == nil && (cal.dateComponents([.day], from: cal.startOfDay(for: created), to: cal.startOfDay(for: now)).day ?? 0) > 21
    }
}
struct Book: Codable {
    var version: Int? = 1
    var notes = [Letter]()
    var event: String?
    var lines: String?
    var pending: [Letter] { notes.filter { $0.method == nil } }
    var oldest: Letter? { pending.min { $0.created < $1.created } }
    enum Problem: String, Error {
        case event = "Enter an occasion of up to 80 characters."
        case name = "Each line needs a name of up to 100 characters."
        case gift = "Keep each gift under 501 characters."
        case empty = "Enter at least one name."
        case full = "This book holds up to 999 entries."
        case invalid = "Cannot read this edition."
        case size = "Too much text. Shorten the entry."
    }
    mutating func add(now: Date = Date()) throws {
        let occasion = (event ?? "").clean
        guard (1...80).contains(occasion.count) else { throw Problem.event }
        var batch = [Letter]()
        let input = lines ?? ""
        guard input.utf8.count <= 100000 else { throw Problem.size }
        for line in input.split(whereSeparator: { $0.isNewline }) {
            if String(line).clean.isEmpty { continue }
            guard notes.count + batch.count < 999 else { throw Problem.full }
            let parts = line.split(maxSplits: 1, omittingEmptySubsequences: false) { $0 == "," || $0 == "\t" }
            let name = String(parts.first ?? "").clean
            let gift = String(parts.dropFirst().first ?? "").clean
            guard (1...100).contains(name.count) else { throw Problem.name }
            guard gift.count <= 500 else { throw Problem.gift }
            batch.append(Letter(name:name,gift:gift,occasion:occasion,created:now))
        }
        guard !batch.isEmpty else { throw Problem.empty }
        notes += batch
        lines = nil
    }
    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 4400000 else { throw Problem.size }
        return data
    }
    static func read(_ data: Data) throws -> Book {
        let decoder = JSONDecoder()
        let value: Book
        if data.first == 91 { value = Book(notes:try decoder.decode([Letter].self,from:data)) }
        else { value = try decoder.decode(Book.self,from:data) }
        guard (0...1).contains(value.version ?? 0), Set(value.notes.map(\.id)).count == value.notes.count,
              value.notes.allSatisfy({ abs($0.created.timeIntervalSince1970) < 253402300800 && !$0.name.clean.isEmpty }) else { throw Problem.invalid }
        return value
    }
}

@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var book = Book()
    @Published var status = "Loading"
    @Published var warning = ""
    private var busy = false
    private var next: Data?
    private let key = "thank-notes.json"
    func load() {
        guard !busy, status == "Loading" || status == "Retry" else { return }
        busy = true
        status = "Loading"
        Task {
            defer { busy = false }
            do {
                if let bytes = try await DM.dataGet(key) { book = try Book.read(bytes) }
                status = ""
            } catch { status = "Retry" }
        }
    }
    @discardableResult func update(_ change: (inout Book) throws -> Void) -> Bool {
        guard status.isEmpty else { return false }
        var copy = book
        do {
            try change(&copy)
            next = try copy.encoded()
            book = copy
            warning = ""
            save()
            return true
        } catch let p as Book.Problem { warning = p.rawValue }
        catch { warning = "Cannot store this edit." }
        return false
    }
    func save() {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while let bytes = next {
                next = nil
                do { try await DM.dataSet(key, bytes); status = "" }
                catch { if next == nil { next = bytes }; status = "Unsaved"; break }
            }
        }
    }
    static func sample(_ state: PreviewState?, _ example: String?) -> Ledger {
        let m = Ledger()
        m.status = state == .loading ? "Loading" : state == .failed ? "Retry" : ""
        if state != .empty && m.status.isEmpty {
            m.book.notes = [
                Letter(name:"Iris",gift:"Hand-painted tea cups",occasion:"Wedding",created:Date().addingTimeInterval(-2300000),draft:"Dear Iris,\n\nWe’ve used your beautiful cups every morning since the wedding. Thank you for making our tea time special!"),
                Letter(name:"June",gift:"Garden flowers",occasion:"Wedding",method:"Card"),
                Letter(name:"Leo",gift:"Help with the music",occasion:"Wedding"),
                Letter(name:"May",gift:"Lemon cake",occasion:"Birthday"),
                Letter(name:"Kit",gift:"A book",occasion:"Birthday",method:"Text")]
            if example == "Finished" { for i in m.book.notes.indices { m.book.notes[i].method = "Card" } }
        }
        return m
    }
}
