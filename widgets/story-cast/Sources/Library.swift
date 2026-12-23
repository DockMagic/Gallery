import SwiftUI
import DockMagicKit
import Combine

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var number: Int? {
        let raw = clean
        guard !raw.isEmpty, raw.allSatisfy({ $0.isASCII && $0.isNumber }),
              let value = Int(raw), value > 0 else { return nil }
        return value
    }
    func includes(_ query: String) -> Bool {
        query.clean.isEmpty || range(of: query.clean, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}

struct Fact: Codable, Identifiable, Equatable {
    var id = UUID()
    var alias: Bool
    var text: String
    var chapter: Int
}
struct Person: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var chapter: Int
    var face: Int
    var x: Double
    var y: Double
    var facts: [Fact] = []
    var point: CGPoint { CGPoint(x: x, y: y) }
    func matches(_ query: String) -> Bool {
        name.includes(query) || facts.contains { $0.alias && $0.text.includes(query) }
    }
    static func bound(_ point: CGPoint, height: CGFloat) -> CGPoint {
        CGPoint(x: min(649, max(71, point.x)), y: min(height - 85, max(85, point.y)))
    }
}
struct ThreadLink: Codable, Identifiable, Equatable {
    var id = UUID()
    var from: UUID
    var to: UUID
    var label: String
    var chapter: Int
    func touches(_ id: UUID) -> Bool { from == id || to == id }
}
struct Volume: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var chapter = 1
    var people: [Person] = []
    var links: [ThreadLink] = []

    func person(_ id: UUID?) -> Person? { people.first { $0.id == id } }
    // Resolve collisions only among known portraits. A future entry cannot
    // displace a portrait or leave a conspicuous gap on an earlier map.
    func occupied(_ point: CGPoint) -> Bool {
        people.contains { abs($0.x-point.x) < 118 && abs($0.y-point.y) < 150 }
    }
    var revealed: Volume {
        var copy = self
        copy.people = []
        for var p in people where p.chapter <= chapter {
            p.facts.removeAll { $0.chapter > chapter }
            if copy.occupied(p.point) {
                let spot = copy.nextPlace()
                p.x = spot.x
                p.y = spot.y
            }
            copy.people.append(p)
        }
        let ids = Set(copy.people.map(\.id))
        copy.links = links.filter { $0.chapter <= chapter && ids.contains($0.from) && ids.contains($0.to) }
        return copy
    }
    var wallHeight: CGFloat { max(472, (people.map(\.y).max() ?? 0) + 88) }
    func nextPlace() -> CGPoint {
        for i in 0...people.count {
            let row = i / 3, column = i % 3
            let point = CGPoint(x: 120 + column * 240, y: 104 + row * 211 + (column == 1 ? 43 : 0))
            if !occupied(point) { return point }
        }
        return CGPoint(x: 360, y: wallHeight + 90)
    }
    mutating func removePerson(_ id: UUID) {
        people.removeAll { $0.id == id }
        links.removeAll { $0.touches(id) }
    }
    mutating func move(_ id: UUID, to point: CGPoint) {
        guard let i = people.firstIndex(where: { $0.id == id }), point.x.isFinite, point.y.isFinite else { return }
        let shown = revealed
        let target = Person.bound(point, height: shown.wallHeight)
        if let hit = shown.people.first(where: { $0.id != id && abs($0.x-target.x)<118 && abs($0.y-target.y)<150 }),
           let other = people.firstIndex(where: { $0.id == hit.id }), let start = shown.person(id) {
            people[other].x = start.x
            people[other].y = start.y
            people[i].x = hit.x
            people[i].y = hit.y
            return
        }
        people[i].x = target.x
        people[i].y = target.y
    }
}
enum Entry: String, Codable { case book, person, nickname, note, link, chapter }
struct Draft: Codable, Equatable {
    var type: Entry
    var editing: UUID?
    var owner: UUID?
    var other: UUID?
    var text = ""
    var chapter = "1"
    var face = 0
    var validation: String? { 
        if type == .person && !(0...5).contains(face) { return "Choose a portrait." }
        if type != .chapter && text.clean.isEmpty { return "Enter \(type == .book ? "a book title" : "some text") to continue." }
        if type != .book && chapter.number == nil { return "Use a whole chapter from 1 to \(Int.max)." }
        if type == .link && (owner == nil || other == nil || owner == other) { return "Choose two different characters." }
        return nil
    }
}
struct Library: Codable, Equatable {
    var books: [Volume] = []
    var selected: UUID?
    var draft: Draft?
    var index: Int? { books.firstIndex { $0.id == selected } ?? books.indices.first }
    var current: Volume? { index.map { books[$0].revealed } }
    mutating func delete(_ d: Draft) {
        guard let id = d.editing, let i = index else { return }
        switch d.type {
        case .book:
            books.removeAll { $0.id == id }
            selected = books.first?.id
        case .person: books[i].removePerson(id)
        case .link: books[i].links.removeAll { $0.id == id }
        case .note, .nickname:
            if let j = books[i].people.firstIndex(where: { $0.id == d.owner }) {
                books[i].people[j].facts.removeAll { $0.id == id }
            }
        case .chapter: break
        }
        draft = nil
    }
    @discardableResult mutating func commit() -> UUID? {
        guard let d = draft, d.validation == nil else { return nil }
        let text = d.text.clean, chapter = d.chapter.number ?? 1, id = d.editing ?? UUID()
        if d.type == .book && d.editing == nil {
            books.append(Volume(id: id, title: text))
            selected = id
            draft = nil
            return id
        }
        guard let i = index, let visible = current else { return nil }
        switch d.type {
        case .book: books[i].title = text
        case .chapter: books[i].chapter = chapter
        case .person:
            if let j = books[i].people.firstIndex(where: { $0.id == id }) {
                books[i].people[j].name = text
                books[i].people[j].chapter = chapter
                books[i].people[j].face = d.face
            } else {
                let spot = visible.nextPlace()
                books[i].people.append(Person(id: id, name: text, chapter: chapter, face: d.face, x: spot.x, y: spot.y))
            }
        case .nickname, .note:
            guard let j = books[i].people.firstIndex(where: { $0.id == d.owner }) else { return nil }
            let fact = Fact(id: id, alias: d.type == .nickname, text: text, chapter: chapter)
            if let k = books[i].people[j].facts.firstIndex(where: { $0.id == id }) {
                books[i].people[j].facts[k] = fact
            } else { books[i].people[j].facts.append(fact) }
        case .link:
            guard let a = d.owner, let b = d.other, visible.person(a) != nil, visible.person(b) != nil else { return nil }
            let link = ThreadLink(id: id, from: a, to: b, label: text, chapter: chapter)
            books[i].links.removeAll { $0.id == id }
            books[i].links.append(link)
        }
        draft = nil
        return id
    }
    func encoded() throws -> Data { try JSONEncoder().encode(self) }
    static func read(_ data: Data) throws -> Library {
        let decoder = JSONDecoder()
        var value: Library
        if let old = try? decoder.decode([Volume].self, from: data) {
            value = Library(books: old, selected: old.first?.id)
        } else { value = try decoder.decode(Library.self, from: data) }
        var ids = Set<UUID>()
        for book in value.books {
            guard ids.insert(book.id).inserted, book.chapter > 0 else { throw Problem.invalid }
            let cast = Set(book.people.map(\.id))
            for p in book.people {
                guard ids.insert(p.id).inserted, (71...649).contains(p.x), (85...10_000_000).contains(p.y),
                      p.chapter > 0 else { throw Problem.invalid }
                for f in p.facts where !ids.insert(f.id).inserted || f.chapter < 1 { throw Problem.invalid }
            }
            for t in book.links {
                guard ids.insert(t.id).inserted, t.chapter > 0, cast.contains(t.from), cast.contains(t.to), t.from != t.to else { throw Problem.invalid }
            }
        }
        return value
    }
    enum Problem: Error { case invalid }
}

@MainActor final class Archive: ObservableObject {
    static let shared = Archive()
    private var event: UUID?
    private var start = Date.distantPast
    var motion: UUID? { Date().timeIntervalSince(start) < 1 ? event : nil }
    var movingPin: UUID?
    var movingLink: UUID?
    func signal(pin: UUID?, link: UUID? = nil) {
        movingPin = pin
        movingLink = link
        start = Date()
        event = UUID()
    }
    @Published private(set) var library = Library()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private let key = "cast-list.json"
    private var reading = false
    private var writing = false
    private var dirty = false
    func load() async {
        guard !reading && !ready else { return }
        reading = true
        failed = false
        defer { reading = false }
        do {
            if let data = try await DM.dataGet(key) { library = try Library.read(data) }
            ready = true
        } catch { failed = true }
    }
    func change(_ body: (inout Library) -> Void) {
        guard ready else { return }
        var next = library
        body(&next)
        library = next
        save()
    }
    func save() {
        guard ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    let bytes = try library.encoded()
                    try await DM.dataSet(key, bytes)
                    unsaved = false
                } catch { unsaved = true }
            }
        }
    }
}
