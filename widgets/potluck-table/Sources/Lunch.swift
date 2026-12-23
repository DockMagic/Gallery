import Foundation
import Combine
import DockMagicKit
import SwiftUI

enum Course: String, Codable, CaseIterable, Identifiable {
    case starter, main, side, dessert, drinks, supplies
    var id: Self { self }
    var title: String {
        switch self {
        case .starter: "Starters"
        case .main: "Mains"
        case .side: "Sides"
        case .dessert: "Dessert"
        case .drinks: "Drinks"
        case .supplies: "Supplies"
        }
    }
    var suggested: Int { self == .starter ? 50 : self == .dessert ? 75 : 100 }
    var minimum: Int { self == .main || self == .side ? 100 : 0 }
    static let priority: [Course] = [.main, .side, .supplies, .drinks, .starter, .dessert]
}

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    func whole(_ range: ClosedRange<Int>) -> Int? {
        let stripped = clean
        guard !stripped.isEmpty, stripped.utf8.count <= 18,
              stripped.allSatisfy({ $0.isASCII && $0.isNumber }),
              let n = Int(stripped), range.contains(n) else { return nil }
        return n
    }
}
func quantity(_ n: Int, _ noun: String) -> String {
    "\(n) " + noun + (n == 1 ? "" : noun == "dish" ? "es" : "s")
}

enum TagResult: Int {
    case matched, unknown, other
}

struct Dish: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var who: String
    var course: Course
    var portions: Int
    var allergens: String? = nil
    var tags: String { (allergens ?? "").clean }

    // Keep the original word too, so stripping an ending can't lose a match.
    private static func terms(in text: String) -> Set<String> {
        var words = Set<String>()
        for word in text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            words.insert(String(word))
            guard word.count > 1, word.hasSuffix("s") else { continue }
            words.insert(String(word.dropLast()))
            if word.count > 3 && word.hasSuffix("ies") {
                words.insert(String(word.dropLast(3)) + "y")
            } else if ["ches", "shes", "sses", "xes", "zes", "oes"].contains(where: word.hasSuffix) {
                words.insert(String(word.dropLast(2)))
            }
        }
        return words
    }

    private static let nutNames: Set<String> = [
        "walnut", "almond", "hazelnut", "cashew", "pecan", "pistachio", "macadamia", "brazil", "peanut"
    ]

    func result(for search: String) -> TagResult {
        if tags.isEmpty { return .unknown }
        let query = Self.terms(in: search)
        guard !query.isEmpty else { return .other }
        var tagged = Self.terms(in: tags)
        // “Tree nuts” also yields “nut”. Only bridge a general term and a named nut.
        if (tagged.contains("nut") && !query.isDisjoint(with: Self.nutNames)) ||
           (query.contains("nut") && !tagged.isDisjoint(with: Self.nutNames)) {
            return .matched
        }
        // Include related tags in results without changing what the cook wrote.
        for pair in [["milk", "dairy"], ["gluten", "wheat"]] where !tagged.isDisjoint(with: pair) {
            tagged.formUnion(pair)
        }
        let found = query.contains { term in
            tagged.contains { $0.contains(term) }
        }
        return found ? .matched : .other
    }
}

struct Count {
    var course: Course
    var target: Int
    var dishes: [Dish]
    var total: Int { dishes.reduce(0) { $0 + $1.portions } }
    var gap: Int { max(0, target - total) }
    var status: String {
        if gap > 0 { return "\(gap) short" }
        if target == 0 && total == 0 { return "Optional" }
        return total == target ? "Covered" : "\(total - target) extra"
    }
}

struct Lunch: Codable, Equatable {
    var guests = 0
    var shares: [String: Int] = [:]
    var dishes: [Dish] = []
    var updated: Date? = nil

    func share(_ c: Course) -> Int { shares[c.rawValue] ?? c.suggested }
    func count(_ c: Course) -> Count {
        Count(course: c, target: (guests * share(c) + 99) / 100, dishes: dishes.filter { $0.course == c })
    }
    var shortage: Count? {
        Course.priority.map(count).filter { $0.gap > 0 }.max { $0.gap < $1.gap }
    }
    var message: String {
        let needs = Course.allCases.map(count).filter { $0.gap > 0 }.map {
            $0.course.title + " — " + ($0.course == .supplies ? "enough for " + quantity($0.gap, "guest") : quantity($0.gap, "portion"))
        }
        let heading = "Street lunch for " + quantity(guests, "guest")
        if needs.isEmpty { return heading + " — all our targets are covered. Thank you!" }
        return heading + " — we still need\n" + needs.joined(separator: "\n") + "\nCan you bring something? Thank you!"
    }
    func age(at now: Date, calendar: Calendar = .current) -> String {
        guard let updated else { return "Saved" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: updated), to: calendar.startOfDay(for: now)).day ?? 0
        return days <= 0 ? "Today" : days == 1 ? "Yesterday" : "\(days) days ago"
    }
    var valid: Bool {
        (1...9999).contains(guests) || (guests == 0 && dishes.isEmpty)
    }
    mutating func place(_ d: Dish) {
        dishes.removeAll { $0.id == d.id }
        dishes.insert(d, at: 0)
    }
}

struct Ticket: Codable, Equatable {
    var editing: UUID?
    var name = ""
    var who = ""
    var course = Course.main
    var portions = ""
    var allergens = ""
    init(_ d: Dish? = nil, course: Course = .main) {
        self.course = course
        if let d {
            editing = d.id
            name = d.name
            who = d.who
            self.course = d.course
            portions = String(d.portions)
            allergens = d.tags
        }
    }
    var problem: String? {
        if name.clean.isEmpty { return "Enter the dish or supply." }
        if who.clean.isEmpty { return "Enter who is bringing it." }
        if portions.whole(1...9999) == nil { return "Enter a whole number from 1 to 9999 for portions." }
        if name.count > 160 || who.count > 160 { return "Keep each name within 160 characters." }
        if allergens.count > 500 { return "Keep the allergen notes within 500 characters." }
        return nil
    }
    var dish: Dish? {
        guard problem == nil, let n = portions.whole(1...9999) else { return nil }
        return Dish(id: editing ?? UUID(), name: name.clean, who: who.clean, course: course, portions: n, allergens: allergens.clean)
    }
}

struct Targets: Codable, Equatable {
    var guests: String
    var shares: [String: String]
    init(_ p: Lunch) {
        guests = p.guests == 0 ? "" : String(p.guests)
        shares = Dictionary(uniqueKeysWithValues: Course.allCases.map { ($0.rawValue, String(p.share($0))) })
    }
    func percent(_ c: Course) -> Int? {
        var value = shares[c.rawValue]?.clean ?? ""
        if value.hasSuffix("%") { value.removeLast() }
        return value.whole(c.minimum...500)
    }
    var problem: String? {
        if guests.whole(1...9999) == nil { return "Set a whole guest count from 1 to 9999." }
        for c in Course.allCases where percent(c) == nil {
            return "For \(c.title.lowercased()), enter a whole percentage from \(c.minimum) to 500."
        }
        return nil
    }
    func apply(to p: inout Lunch) {
        guard problem == nil, let n = guests.whole(1...9999) else { return }
        p.guests = n
        for c in Course.allCases { p.shares[c.rawValue] = percent(c) }
    }
}

struct Book: Codable, Equatable {
    var version = 2
    var lunch = Lunch()
    var ticket: Ticket?
    var settings: Targets?
}

// Earlier tables stored Lunch directly, with no editor or version.
struct Archive {
    enum Issue: Error { case unread, damaged, full }
    private(set) var readable = false
    mutating func read(_ raw: String?) throws -> Book {
        readable = false
        var book = Book()
        if let raw {
            let data = Data(raw.utf8)
            let decoder = JSONDecoder()
            if let b = try? decoder.decode(Book.self, from: data) {
                guard (1...2).contains(b.version) else { throw Issue.damaged }
                book = b
                book.version = 2
            } else {
                book.lunch = try decoder.decode(Lunch.self, from: data)
            }
            let p = book.lunch
            guard p.valid, Set(p.dishes.map(\.id)).count == p.dishes.count,
                  p.dishes.allSatisfy({ (1...9999).contains($0.portions) }),
                  Course.allCases.allSatisfy({ ($0.minimum...500).contains(p.share($0)) }),
                  !(book.settings != nil && book.ticket != nil) else { throw Issue.damaged }
        }
        readable = true
        return book
    }
    func encode(_ book: Book) throws -> String {
        guard readable else { throw Issue.unread }
        let bytes = try JSONEncoder().encode(book)
        guard bytes.count < 500_000 else { throw Issue.full }
        return String(decoding: bytes, as: UTF8.self)
    }
}

enum Phase { case loading, failed, ready }
struct Landing: Equatable {
    let id: UUID
    let dish: Dish
    let start: Date
    init(_ d: Dish) { dish = d; id = UUID(); start = Date() }
}

@MainActor final class TableModel: ObservableObject {
    static let shared = TableModel()
    @Published private(set) var today = Date()
    private init() {
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged)
            .receive(on:RunLoop.main)
            .map { _ in Date() }
            .assign(to:&$today)
    }
    @Published private(set) var phase = Phase.loading
    @Published private(set) var book = Book()
    @Published var saveError: String?
    @Published var landing: Landing?
    private var archive = Archive()
    private var writing = false
    private var pending = false
    private var reading = false
    private let key = "potluck"
    func load() async {
        guard phase != .ready, !reading else { return }
        phase = .loading
        reading = true
        defer { reading = false }
        do {
            let raw = try await DM.storageGet(key)
            book = try archive.read(raw)
            phase = .ready
        } catch { phase = .failed }
    }
    func change(_ edit: (inout Book) -> Void) {
        guard phase == .ready, archive.readable else { return }
        var next = book
        edit(&next)
        if next.lunch != book.lunch { next.lunch.updated = .now }
        book = next
        retry()
    }
    func retry() {
        guard phase == .ready, archive.readable else { return }
        pending = true
        guard !writing else { return }
        writing = true
        Task {
            while pending {
                pending = false
                do {
                    let raw = try archive.encode(book)
                    try await DM.storageSet(key, raw)
                    saveError = nil
                } catch Archive.Issue.full {
                    saveError = "Storage full. Shorten notes to save changes."
                } catch { saveError = "Changes are in memory only." }
            }
            writing = false
        }
    }
    func place(_ d: Dish, animate: Bool) {
        guard phase == .ready else { return }
        change { $0.lunch.place(d); $0.ticket = nil }
        if animate {
            let cue = Landing(d)
            landing = cue
            Task {
                try? await Task.sleep(for: .milliseconds(550))
                if landing?.id == cue.id { landing = nil }
            }
        }
    }
}
