import Foundation

enum Tincture: String, Codable, CaseIterable {
    case gules, azure, vert, sable, purpure, or, argent
    var name: String { rawValue.capitalized }
    var metal: Bool { self == .or || self == .argent }
    var kind: String { metal ? "metal" : "colour" }
    var opposite: Self { metal ? .azure : .or }
}

enum Division: String, Codable, CaseIterable {
    case plain = "Plain", pale = "Per pale", fess = "Per fess", quarterly = "Quarterly"
}
enum Ordinary: String, Codable, CaseIterable {
    case none, fess, bend, chevron
}
enum Charge: String, Codable, CaseIterable {
    case none, star, crescent, tower
    var heraldic: String { self == .star ? "mullet" : rawValue }
}

struct Arms: Codable, Equatable {
    var field: Tincture
    var division: Division = .plain
    var second: Tincture = .gules
    var ordinary: Ordinary = .none
    var band: Tincture = .or
    var charge: Charge = .none
    var pigment: Tincture = .sable
    var count = 1

    static func start(_ field: Tincture) -> Arms {
        Arms(field: field, second: field == .gules ? .azure : .gules,
             band: field.opposite, pigment: field.opposite)
    }

    var divided: Bool { division != .plain }
    var valid: Bool { (1...3).contains(count) && (!divided || second != field) }
    var ground: String { divided ? "\(division.rawValue) \(field.name) and \(second.name)" : field.name }

    mutating func paintField(_ tint: Tincture, other: Bool) {
        if other {
            if tint == field { field = second }
            second = tint
        } else {
            if tint == second { second = field }
            field = tint
        }
    }

    var suggested: Tincture {
        if divided && second == field.opposite { return field.metal ? .gules : .argent }
        return field.opposite
    }
    mutating func choose(_ shape: Ordinary) {
        if ordinary == .none { band = suggested }
        ordinary = shape
    }
    mutating func add(_ shape: Charge) {
        if charge == .none { pigment = ordinary == .none ? suggested : band.opposite }
        charge = shape
    }

    var subject: String {
        if charge != .none { return count == 1 ? charge.rawValue.capitalized : "\(count) \(charge.rawValue)s" }
        if ordinary != .none { return ordinary.rawValue.capitalized }
        return divided ? division.rawValue : field.name
    }
    var tileSubtitle: String {
        if ordinary != .none && charge != .none { return "\(band.name) \(ordinary.rawValue)" }
        guard divided else { return "\(field.name) field" }
        // With no figures, the title already names the division.
        if ordinary == .none && charge == .none { return "\(field.name) and \(second.name)" }
        return division.rawValue
    }
    var blazon: String {
        var description = ground
        if ordinary != .none {
            description += charge == .none ? ", a " : ", on a "
            description += ordinary.rawValue + " " + band.name
        }
        if charge != .none {
            description += ordinary == .none ? ", " : " "
            let number = count == 3 ? "three" : count == 2 ? "two" : "a"
            description += number + " " + charge.heraldic + (count == 1 ? "" : "s")
            if count == 2 && ordinary == .none { description += " in fess" }
            description += " " + pigment.name
        }
        return description + "."
    }

    // Adjacent halves do not overlay one another. On a mixed ground
    // either class works, provided the figure remains distinguishable.
    var cautions: [String] {
        var notes = [String]()
        func check(_ tint: Tincture, on ground: Tincture, label: String) {
            if tint.metal == ground.metal {
                notes.append("\(label) puts \(tint.kind) on \(ground.kind).")
            }
        }
        let hasBand = ordinary != .none
        if hasBand || charge != .none {
            let tint = hasBand ? band : pigment
            let label = hasBand ? ordinary.rawValue.capitalized : "Charge"
            if divided && field.metal != second.metal {
                let separate = !hasBand && (count == 3 || (division == .pale && count == 2))
                if separate {
                    // At least one whole charge sits on each paint.
                    check(tint, on: field.metal == tint.metal ? field : second, label:label)
                } else if tint == field || tint == second { notes.append("\(label) blends into \(tint.name).") }
            } else {
                check(tint, on: field, label: label)
            }
        }
        if hasBand && charge != .none { check(pigment, on: band, label: "Charge") }
        return notes
    }
}

struct SavedArms: Codable, Identifiable, Equatable {
    var id = UUID()
    var arms: Arms
    var saved: Date?

    var stamp: String {
        guard let saved else { return "Saved shield" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: saved)
    }
}

struct BenchBook: Codable, Equatable {
    var version = 2
    var current: Arms?
    var editing: UUID?
    var shields = [SavedArms]()

    var changed: Bool {
        guard let current else { return false }
        return current != shields.first(where: { $0.id == editing })?.arms
    }
    mutating func save(at date: Date = Date(), copy: Bool = false) {
        guard let current, current.valid else { return }
        let item = SavedArms(id: (copy ? nil : editing) ?? UUID(), arms: current, saved: date)
        shields.removeAll { $0.id == item.id }
        shields.insert(item, at: 0)
        editing = item.id
    }
    mutating func open(_ id: UUID?) {
        let item = shields.first { $0.id == id }
        current = item?.arms
        editing = item?.id
    }
    mutating func delete(_ id: UUID) {
        if editing == id {
            // Compare with the saved version while it is still on the shelf.
            if !changed { current = nil }
            editing = nil
        }
        shields.removeAll { $0.id == id }
    }
    var shelfTitle: String {
        switch shields.count {
        case 0: "No saved shields"
        case 1: "1 saved shield"
        default: "\(shields.count) saved shields"
        }
    }
    enum Problem: Error { case invalid, full, unread }
    static func read(_ string: String?) throws -> Self {
        guard let string else { return Self() }
        var book = try JSONDecoder().decode(Self.self, from: Data(string.utf8))
        guard (1...2).contains(book.version), book.current?.valid != false,
              book.shields.allSatisfy({ $0.arms.valid }),
              Set(book.shields.map(\.id)).count == book.shields.count,
              book.editing == nil || (book.current != nil && book.shields.contains { $0.id == book.editing })
        else { throw Problem.invalid }
        book.version = 2
        return book
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 510_000 else { throw Problem.full }
        return String(decoding: data, as: UTF8.self)
    }
}

// A failed read never enables writes, even if an empty book is being displayed.
struct BenchJournal {
    private(set) var writable = false
    mutating func restore(_ text: String?) throws -> BenchBook {
        writable = false
        let book = try BenchBook.read(text)
        writable = true
        return book
    }
    func record(_ book: BenchBook) throws -> String {
        guard writable else { throw BenchBook.Problem.unread }
        return try book.encoded()
    }
}
