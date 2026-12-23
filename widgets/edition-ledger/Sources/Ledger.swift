import Foundation
import DockMagicKit
import Combine

struct Problem: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    func whole(from low: Int = 1, to high: Int = 999_999_999) -> Int? {
        let s = trimmed
        guard !s.isEmpty, s.utf8.allSatisfy({ (48...57).contains($0) }),
              let n = Int(s), (low...high).contains(n) else { return nil }
        return n
    }
}

enum Amount {
    static let limit = 99_999_999_999_999
    static func cents(_ input: String, locale: Locale = .current) -> Int? {
        var s = input.trimmed
        let decimal = locale.decimalSeparator ?? "."
        let grouping = locale.groupingSeparator ?? ","
        if s.contains(grouping) {
            let pieces = s.components(separatedBy: decimal)
            let groups = (pieces.first ?? "").components(separatedBy: grouping)
            if groups.count > 1, (1...3).contains(groups.first?.count ?? 0),
               groups.dropFirst().allSatisfy({ $0.count == 3 && $0.whole(from: 0) != nil }),
               !(pieces.dropFirst().contains { $0.contains(grouping) }) {
                s = s.replacingOccurrences(of: grouping, with: "")
            }
        }
        let parts = s.replacingOccurrences(of: ",", with: ".").components(separatedBy: ".")
        guard let base = parts.first?.whole(from: 0, to: limit / 100), parts.count <= 2 else { return nil }
        if parts.count == 1 { return base * 100 }
        let fraction = parts[1]
        guard (1...2).contains(fraction.count), let n = fraction.whole(from: 0) else { return nil }
        return base * 100 + (fraction.count == 1 ? 10 : 1) * n
    }
    static func text(_ cents: Decimal, locale: Locale = .current, grouped: Bool = true) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        f.usesGroupingSeparator = grouped
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from: NSDecimalNumber(decimal: cents / 100)) ?? "—"
    }
}

struct Day: Codable, Equatable {
    var year: Int
    var month: Int
    var day: Int
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return cal
    }
    static func local(_ date: Date = Date(), zone: TimeZone = .current) -> Day {
        var cal = calendar
        cal.timeZone = zone
        let c = cal.dateComponents([.year,.month,.day], from: date)
        return Day(year: c.year ?? 2000, month: c.month ?? 1, day: c.day ?? 1)
    }
    var first: Date? {
        guard (1583...9999).contains(year), (1...12).contains(month) else { return nil }
        return Self.calendar.date(from: DateComponents(year: year, month: month, day: 1))
    }
    var length: Int {
        guard let first else { return 0 }
        return Self.calendar.range(of: .day, in: .month, for: first)?.count ?? 0
    }
    var valid: Bool { day >= 1 && day <= length }
    var offset: Int { first.map { Self.calendar.component(.weekday, from: $0) - 1 } ?? 0 }
    func shift(_ months: Int) -> Self {
        guard let first, (-120000...120000).contains(months),
              let next = Self.calendar.date(byAdding: .month, value: months, to: first) else { return self }
        var d = Day.local(next, zone: Self.calendar.timeZone)
        guard d.first != nil else { return self }
        d.day = min(day, d.length)
        return d
    }
    var monthName: String {
        let names = ["January","February","March","April","May","June","July","August","September","October","November","December"]
        return (1...12).contains(month) ? names[month - 1] : ""
    }
    var label: String { "\(day) \(monthName.prefix(3)) \(year)" }
}

enum Place: String, Codable, CaseIterable {
    case drawer = "In drawer", gallery = "At gallery", sold = "Sold", gifted = "Gifted", spoiled = "Spoiled"
    var available: Bool { self == .drawer || self == .gallery }
}

struct Slot: Codable, Hashable {
    var number: Int
    var proof = false
    func label(_ e: Edition) -> String { (proof ? "AP " : "") + "\(number)/\(proof ? e.proofs : e.size)" }
}

struct Entry: Codable, Equatable {
    var slot: Slot
    var place: Place
    var who: String
    var cents: Int?
    var date: Day
}

struct Edition: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var technique: String
    var paper: String
    var size: Int
    var proofs: Int
    var currency: String?
    var entries: [Entry] = []
    var unit: String { currency ?? "" }
    var taken: Decimal { entries.reduce(Decimal.zero) { $0 + Decimal($1.place == .sold ? ($1.cents ?? 0) : 0) } }
    var gallery: [Entry] { entries.filter { $0.place == .gallery } }
    func left(proofs ap: Bool = false) -> Int {
        (ap ? proofs : size) - entries.filter { $0.slot.proof == ap && !$0.place.available }.count
    }
    var drawer: Int { left() - gallery.filter { !$0.slot.proof }.count }
    func contains(_ s: Slot) -> Bool { s.number > 0 && s.number <= (s.proof ? proofs : size) }
    func record(_ s: Slot) -> Entry? { entries.first { $0.slot == s } }
    func validate() throws {
        guard !title.trimmed.isEmpty, !technique.trimmed.isEmpty, !paper.trimmed.isEmpty else {
            throw Problem("Enter a title, technique and paper.")
        }
        guard (1...999_999_999).contains(size), (0...999_999_999).contains(proofs) else {
            throw Problem("Use up to nine digits. Edition size starts at one.")
        }
        var used = Set<Slot>()
        for row in entries {
            guard contains(row.slot) else { throw Problem("A recorded number would fall outside this edition. Check both sizes.") }
            guard used.insert(row.slot).inserted else { throw Problem("This impression already has a record.") }
            guard row.date.valid, (0...Amount.limit).contains(row.cents ?? 0) else { throw Problem("Check the date and price.") }
        }
    }
    mutating func put(_ entry: Entry, replacing old: Slot? = nil) throws {
        guard contains(entry.slot) else { throw Problem("Choose a number within the selected run.") }
        var copy = self
        if let old {
            guard record(old) != nil else { throw Problem("Open this record again.") }
            copy.entries.removeAll { $0.slot == old }
        }
        guard copy.record(entry.slot) == nil else { throw Problem("Already recorded. Open that impression to edit it.") }
        if entry.place == .sold && entry.cents == nil { throw Problem("Enter the sale price.") }
        copy.entries.insert(entry, at: 0)
        try copy.validate()
        self = copy
    }
    func certificate(_ s: Slot) -> String? {
        guard contains(s), record(s)?.place != .spoiled else { return nil }
        let kind = s.proof ? "artist’s proof" : "numbered impression"
        let date = record(s).map { "\nRecord date: " + $0.date.label } ?? ""
        return """
        CERTIFICATE OF AUTHENTICITY

        \(title)
        \(technique) on \(paper)

        This certifies that \(s.label(self)) is an original \(kind) of this print.
        Edition size: \(size)
        Artist’s proofs: \(proofs)\(date)

        Artist signature _____________________
        """
    }
}

struct Draft: Codable, Equatable {
    enum Kind: String, Codable { case edition, impression }
    var kind: Kind = .edition
    var editing = false
    var title = "", technique = "", paper = "", size = "", proofs = "0"
    var currency = Locale.current.currency?.identifier ?? ""
    var original: Slot?
    var number = "", proof = false
    var place = Place.drawer
    var who = "", price = ""
    var date = Day.local()

    static func details(_ e: Edition) -> Draft {
        Draft(editing: true, title: e.title, technique: e.technique, paper: e.paper,
              size: String(e.size), proofs: String(e.proofs), currency: e.unit)
    }
    static func movement(_ e: Edition, _ slot: Slot?) -> Draft {
        let item = slot.flatMap { e.record($0) }
        return Draft(kind: .impression, editing: item != nil, original: item?.slot,
                     number: slot.map { String($0.number) } ?? "", proof: slot?.proof ?? false,
                     place: item?.place ?? .drawer, who: item?.who ?? "",
                     price: item?.cents.map { Amount.text(Decimal($0), grouped: false) } ?? "",
                     date: item?.date ?? Day.local())
    }
    func applied(to current: Edition?) throws -> Edition {
        if kind == .edition {
            guard let count = size.whole(), let ap = proofs.whole(from: 0) else {
                throw Problem("Use whole numbers up to nine digits. Edition size starts at one.")
            }
            var e = Edition(title: title.trimmed, technique: technique.trimmed, paper: paper.trimmed,
                            size: count, proofs: ap, currency: currency.trimmed.uppercased())
            if editing {
                guard let current else { throw Problem("Select the edition again.") }
                e.id = current.id
                e.entries = current.entries
            }
            try e.validate()
            return e
        }
        guard var e = current, let n = number.whole() else { throw Problem("Enter a positive impression number.") }
        let amount = Amount.cents(price)
        if !price.trimmed.isEmpty && amount == nil { throw Problem("Use a positive price with up to 12 digits and two decimal places.") }
        try e.put(Entry(slot: Slot(number: n, proof: proof), place: place, who: who.trimmed, cents: amount, date: date), replacing: original)
        return e
    }
}

struct Ledger: Codable, Equatable {
    var version: Int? = 2
    var editions: [Edition] = []
    var chosen: UUID?
    var draft: Draft?
    var selected: Edition? { editions.first { $0.id == chosen } ?? editions.first }
    mutating func commit() throws {
        guard let draft else { return }
        let e = try draft.applied(to: selected)
        if let i = editions.firstIndex(where: { $0.id == e.id }) { editions[i] = e }
        else { editions.insert(e, at: 0) }
        chosen = e.id
        self.draft = nil
    }
    mutating func deleteDraftTarget() {
        guard let draft, draft.editing, let e = selected else { return }
        if draft.kind == .edition {
            editions.removeAll { $0.id == e.id }
            chosen = editions.first?.id
        } else if let index = editions.firstIndex(where: { $0.id == e.id }), let slot = draft.original {
            editions[index].entries.removeAll { $0.slot == slot }
        }
        self.draft = nil
    }
}

struct Archive {
    private(set) var ready = false
    mutating func read(_ data: Data?) throws -> Ledger {
        ready = false
        var book = Ledger()
        if let data {
            book = try JSONDecoder().decode(Ledger.self, from: data)
            guard (1...2).contains(book.version ?? 1),
                  Set(book.editions.map(\.id)).count == book.editions.count,
                  book.draft?.date.valid != false else { throw Problem("Unrecognized book.") }
            for e in book.editions { try e.validate() }
            if let id = book.chosen, !book.editions.contains(where: { $0.id == id }) {
                throw Problem("Missing edition.")
            }
            book.version = 2
        }
        ready = true
        return book
    }
    func save(_ book: Ledger) throws -> Data {
        guard ready else { throw Problem("Read the book before saving changes.") }
        let data = try JSONEncoder().encode(book)
        guard data.count <= 5_000_000 else { throw Problem("Storage full. Shorten this entry or free space.") }
        return data
    }
}

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    enum Phase { case loading, ready, failed }
    @Published private(set) var phase = Phase.loading
    @Published private(set) var book = Ledger()
    @Published private(set) var warning = ""
    @Published private(set) var stroke = 0
    private var archive = Archive()
    private let file = "edition-book.json"
    private var lastStroke = Date.distantPast
    var event: Int { Date().timeIntervalSince(lastStroke) < 1 ? stroke : 0 }
    private var writing = false
    private var revision = 0
    private var started = false
    func load(retry: Bool = false) async {
        guard !started || (retry && phase == .failed) else { return }
        started = true
        phase = .loading
        do {
            book = try archive.read(try await DM.dataGet(file))
            phase = .ready
        } catch { phase = .failed }
    }
    func update(_ next: Ledger, moved: Bool = false) {
        guard phase == .ready, archive.ready else { return }
        book = next
        if moved { lastStroke = Date(); stroke &+= 1 } else if next.draft != nil { lastStroke = .distantPast }
        revision &+= 1
        flush()
    }
    func flush() {
        guard !writing, phase == .ready, archive.ready else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let target = revision
                do {
                    let data = try archive.save(book)
                    try await DM.dataSet(file, data)
                    warning = ""
                } catch {
                    if target == revision {
                        warning = (error as? Problem)?.message ?? "Changes have not been saved. Retry before closing."
                        return
                    }
                }
                if target == revision { return }
            }
        }
    }
}
