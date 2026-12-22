import DockMagicKit
import SwiftUI
import Combine
import NaturalLanguage

struct Poem: Codable, Equatable {
    let title, author: String
    let lines: [String]
    var copy: String { title + "\n" + author + "\n\n" + lines.joined(separator: "\n") }
    var opening: String {
        let words = lines.joined(separator:" ").split(whereSeparator: \.isWhitespace)
        let pair = words.prefix(2).joined(separator:" ")
        return pair.count <= 7 ? pair : String(words.first ?? "")
    }
    static let shelf = [
        Poem(title:"The Sick Rose", author:"William Blake", lines:[
            "O Rose thou art sick.", "The invisible worm,", "That flies in the night", "In the howling storm:", "",
            "Has found out thy bed", "Of crimson joy:", "And his dark secret love", "Does thy life destroy."]),
        Poem(title:"A Birthday", author:"Christina Rossetti", lines:[
            "My heart is like a singing bird", "Whose nest is in a water’d shoot;",
            "My heart is like an apple-tree", "Whose boughs are bent with thickset fruit;",
            "My heart is like a rainbow shell", "That paddles in a halcyon sea;",
            "My heart is gladder than all these", "Because my love is come to me.", "",
            "Raise me a dais of silk and down;", "Hang it with vair and purple dyes;",
            "Carve it in doves and pomegranates,", "And peacocks with a hundred eyes;",
            "Work it in gold and silver grapes,", "In leaves and silver fleurs-de-lys;",
            "Because the birthday of my life", "Is come, my love is come to me."]),
        Poem(title:"The Eagle", author:"Alfred, Lord Tennyson", lines:[
            "He clasps the crag with crooked hands;", "Close to the sun in lonely lands,",
            "Ring’d with the azure world, he stands.", "", "The wrinkled sea beneath him crawls;",
            "He watches from his mountain walls,", "And like a thunderbolt he falls."])
    ]
    static func parse(_ data: Data) -> [Poem] {
        struct Row: Decodable { let title, author: String?; let lines: [String]? }
        guard let rows = try? JSONDecoder().decode([Row].self, from:data) else { return [] }
        var result = [Poem]()
        for row in rows {
            guard let t = row.title?.trimmingCharacters(in:.whitespacesAndNewlines), !t.isEmpty,
                  let a = row.author?.trimmingCharacters(in:.whitespacesAndNewlines), !a.isEmpty,
                  let raw = row.lines else { continue }
            var lines = raw.flatMap { $0.components(separatedBy:"\n") }.map {
                $0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "" : $0.trimmingCharacters(in:.newlines)
            }
            while lines.first == "" { lines.removeFirst() }
            while lines.last == "" { lines.removeLast() }
            let p = Poem(title:t, author:a, lines:lines)
            guard (1...19).contains(lines.filter{ !$0.isEmpty }.count), lines.count <= 38,
                  p.copy.utf8.count < 8000, p.opening.count <= 8,
                  NLLanguageRecognizer.dominantLanguage(for:lines.joined(separator:" ")) == .english,
                  !result.contains(p) else { continue }
            result.append(p)
        }
        return result
    }
}

struct Book: Codable {
    var attempt = "", fetched = ""
    var poems = [Poem]()
    var favourites = [Poem]()
    var index = 0
    var choices: [Poem] { poems.count >= 2 ? poems : poems + Poem.shelf.filter { !poems.contains($0) } }
    func due(_ day: String) -> Bool { attempt != day }
    var current: Poem { choices.indices.contains(index) ? choices[index] : choices[0] }
    mutating func next() { index = (index + 1) % choices.count }
    mutating func toggle(_ p: Poem) {
        if favourites.contains(p) { favourites.removeAll { $0 == p } }
        else { favourites.insert(p, at:0) }
    }
    static func day(_ date: Date = Date(), zone: TimeZone = .current) -> String {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let d = cal.dateComponents([.year,.month,.day], from:date)
        return String(format:"%04d-%02d-%02d", d.year!, d.month!, d.day!)
    }
}

@MainActor final class Library: ObservableObject {
    static let shared = Library()
    @Published var book = Book()
    @Published var busy = false
    @Published var error = ""
    private var loaded = false
    private let key = "verse-book.json"
    func save(_ b: Book) async throws {
        try await DM.dataSet(key, JSONEncoder().encode(b))
        book = b
    }
    func change(_ edit: (inout Book)->Void) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        var b = book
        edit(&b)
        do { try await save(b); error = "" }
        catch { self.error = "Couldn’t save changes" }
    }
    func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let day = Book.day()
        do {
            if !loaded {
                if let data = try await DM.dataGet(key) { book = try JSONDecoder().decode(Book.self, from:data) }
                loaded = true
            }
            guard book.due(day) else { return }
            var b = book
            b.attempt = day
            try await save(b)
            guard let response = try? await DM.http("https://poetrydb.org/random/50"), response.status == 200,
                  !response.truncated else { return }
            let poems = Poem.parse(response.body)
            guard !poems.isEmpty else { return }
            b.poems = poems
            b.index = 0
            b.fetched = day
            try await save(b)
            error = ""
        } catch { self.error = "Library unavailable" }
    }
}
