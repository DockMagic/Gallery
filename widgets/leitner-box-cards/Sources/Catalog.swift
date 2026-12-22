import SwiftUI
import Foundation
import Combine
import DockMagicKit

// Use a civil day number so that a card due on Friday stays due on Friday when travelling.
enum Day {
    static var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }
    static func number(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        var local = utc
        local.timeZone = zone
        let parts = local.dateComponents([.year,.month,.day], from: date)
        return Int(utc.date(from: parts)!.timeIntervalSince1970 / 86400)
    }
    static func monday(_ n: Int) -> Int { n - ((n + 3) % 7 + 7) % 7 }
    static func label(_ n: Int, format: String = "MMM d") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = utc.timeZone
        f.dateFormat = format
        return f.string(from: Date(timeIntervalSince1970: Double(n) * 86400))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct Card: Codable, Identifiable, Equatable {
    var id = UUID()
    var front: String
    var back: String
    var due: Int
    var box = 1
    static let days = [1, 2, 4, 8, 16]
    func rated(_ remembered: Bool, on day: Int) -> Card {
        var next = self
        next.box = remembered ? min(5, box + 1) : 1
        next.due = day + Self.days[next.box-1]
        return next
    }
}

struct Week: Codable, Equatable {
    var start: Int
    var counts: [Int]
    var promotions = 0
}

struct Deck: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var cards = [Card]()
    var history = [Week]()
    var counts: [Int] {
        cards.reduce(into: [0,0,0,0,0]) { $0[$1.box-1] += 1 }
    }
    func due(_ day: Int) -> [Card] {
        cards.filter { $0.due <= day }.sorted { $0.due < $1.due }
    }
    mutating func record(_ day: Int, promoted: Bool = false) {
        let start = Day.monday(day)
        if let i = history.firstIndex(where: { $0.start == start }) {
            history[i].counts = counts
            if promoted { history[i].promotions += 1 }
        } else {
            history.append(Week(start: start, counts: counts, promotions: promoted ? 1 : 0))
            history.sort { $0.start < $1.start }
        }
    }
    mutating func rate(_ id: UUID, _ remembered: Bool, on day: Int) {
        guard let i = cards.firstIndex(where: { $0.id == id && $0.due <= day }) else { return }
        let before = cards[i]
        cards[i] = before.rated(remembered, on: day)
        record(day, promoted: before.box < cards[i].box)
    }
    func weeks(_ day: Int) -> [Week] {
        (0..<8).map { i in
            let start = Day.monday(day) - (7-i)*7
            let last = history.last { $0.start <= start }
            return Week(start: start, counts: last?.counts ?? [0,0,0,0,0],
                        promotions: last?.start == start ? last!.promotions : 0)
        }
    }
    var csv: String {
        func field(_ s: String) -> String {
            let safe = s.trimmed.first.map { "=+-@".contains($0) } == true ? "'" + s : s
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return "Front,Back,Box,Due\r\n" + cards.map {
            "\(field($0.front)),\(field($0.back)),\($0.box),\(Day.label($0.due, format: "yyyy-MM-dd"))\r\n"
        }.joined()
    }
    var filename: String {
        let safe = name.components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters)).joined(separator: "-")
        return String(safe.prefix(48)) + ".csv"
    }
}

struct Batch {
    var pairs: [(String,String)] = []
    var errors: [Int] = []
    init(_ input: String) {
        for (i, line) in input.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline }).enumerated() {
            if line.allSatisfy({ $0.isWhitespace }) { continue }
            guard let split = line.firstIndex(of: "\t") ?? line.firstIndex(of: "|") else {
                errors.append(i+1)
                continue
            }
            let front = String(line[..<split]).trimmed
            let back = String(line[line.index(after: split)...]).trimmed
            if front.isEmpty || back.isEmpty { errors.append(i+1) }
            else { pairs.append((front,back)) }
        }
    }
}

enum Editor: String, Codable { case deck, single, batch }
struct Catalog: Codable, Equatable {
    var decks = [Deck]()
    var index = 0
    var editor: Editor?
    var title = ""
    var front = ""
    var back = ""
    var paste = ""
    var editing: UUID?

    var deck: Deck? { decks.indices.contains(index) ? decks[index] : nil }
    func total(_ day: Int) -> Int {
        decks.reduce(0) { $0 + $1.cards.filter { $0.due <= day }.count }
    }
    var validName: Bool {
        !title.trimmed.isEmpty && !decks.contains { $0.name.lowercased() == title.trimmed.lowercased() }
    }
    mutating func create() {
        guard validName else { return }
        index = decks.count
        decks.append(Deck(name: title.trimmed))
        title = ""
        editor = .single
    }
    mutating func add(on day: Int) -> Int {
        guard deck != nil else { return 0 }
        var pairs = [(front.trimmed,back.trimmed)]
        if editor == .batch {
            let batch = Batch(paste)
            guard batch.errors.isEmpty else { return 0 }
            pairs = batch.pairs
        }
        guard !pairs.isEmpty, !pairs[0].0.isEmpty, !pairs[0].1.isEmpty else { return 0 }
        if let editing {
            guard let i = decks[index].cards.firstIndex(where: { $0.id == editing }) else { return 0 }
            decks[index].cards[i].front = pairs[0].0
            decks[index].cards[i].back = pairs[0].1
        } else {
            decks[index].cards += pairs.map { Card(front: $0.0, back: $0.1, due: day) }
            decks[index].record(day)
        }
        if editor == .batch { paste = "" }
        else { front = ""; back = "" }
        editing = nil
        return pairs.count
    }
    mutating func closeEditor() {
        editor = nil
        editing = nil
        title = ""
        front = ""
        back = ""
        paste = ""
    }
    static func decode(_ data: Data) throws -> Catalog {
        let value = try JSONDecoder().decode(Catalog.self, from: data)
        guard (value.decks.isEmpty || value.deck != nil),
              value.decks.allSatisfy({ d in
                  d.cards.allSatisfy { (1...5).contains($0.box) } && d.history.allSatisfy { $0.counts.count == 5 }
              }) else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }
}

final class Library: ObservableObject {
    static let shared = Library()
    @Published var catalog = Catalog() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var loadError = false
    @Published var saveError = false
    @Published var day = Day.number()
    @Published var message = ""
    private var saving = false
    private var revision = 0
    private let file = "catalog.json"
    private var events = Set<AnyCancellable>()
    private init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.day = Day.number() }.store(in: &events)
        }
        Task { await load() }
    }
    @MainActor func load() async {
        loadError = false
        do {
            if let bytes = try await DM.dataGet(file) { catalog = try Catalog.decode(bytes) }
            ready = true
        } catch { loadError = true }
    }
    // Coalesce edits and serialize writes, including changes while a write is in flight.
    func save() {
        revision += 1
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while true {
                let version = revision
                let snapshot = catalog
                do {
                    let data = try await Task.detached { try JSONEncoder().encode(snapshot) }.value
                    try await DM.dataSet(file, data)
                    saveError = false
                } catch { saveError = true }
                if version == revision { break }
            }
        }
    }
    @MainActor func export(_ deck: Deck) async {
        message = ""
        do {
            try await DM.saveFile(name: deck.filename, data: Data(deck.csv.utf8))
            message = "CSV saved"
        } catch DMError.cancelled { }
          catch DMError.permissionDenied { message = "Allow file saving to export." }
          catch { message = "Couldn’t save CSV. Try again." }
    }
}
