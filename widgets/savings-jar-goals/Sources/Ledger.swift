import Foundation
import Combine
import DockMagicKit

enum UnitOfMoney: String, CaseIterable, Codable {
    case USD, EUR, GBP, CAD, AUD, INR, JPY, VND
    var scale: Int { self == .JPY || self == .VND ? 1 : 100 }
    var symbol: String {
        switch self {
        case .USD: return "$"
        case .EUR: return "€"
        case .GBP: return "£"
        case .CAD: return "CA$"
        case .AUD: return "A$"
        case .INR: return "₹"
        case .JPY: return "¥"
        case .VND: return "₫"
        }
    }
    static let limit = 999_999_999_999
    func parse(_ input: String) -> Int? {
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.count <= 32, s.allSatisfy({ "0123456789.,".contains($0) }) else { return nil }
        let separators = s.filter { $0 == "." || $0 == "," }
        var whole = s, fraction = ""
        if let last = separators.last, let pos = s.lastIndex(of: last) {
            let tail = String(s[s.index(after: pos)...])
            if tail.count != 3 {
                guard scale == 100, (1...2).contains(tail.count), separators.filter({ $0 == last }).count == 1 else { return nil }
                fraction = tail
                whole = String(s[..<pos])
            }
        }
        if let group = whole.first(where: { !$0.isNumber }) {
            let chunks = whole.components(separatedBy: String(group))
            guard (1...3).contains(chunks[0].count), chunks[0].first != "0",
                  chunks.dropFirst().allSatisfy({ $0.count == 3 && $0.allSatisfy(\.isNumber) }) else { return nil }
            whole = chunks.joined()
        }
        guard let value = Int(whole.isEmpty ? "0" : whole), value <= Self.limit / scale else { return nil }
        let total = value * scale + (Int(fraction.padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0)
        return (1...Self.limit).contains(total) ? total : nil
    }

    func digits(_ n: Int, grouped: Bool = true) -> String {
        let amount = n / scale
        let main = grouped ? amount.formatted(.number.locale(Locale(identifier: "en_US"))) : String(amount)
        return main + (n % scale == 0 ? "" : String(format: ".%02d", n % scale))
    }
    func show(_ n: Int) -> String { symbol + digits(n) }
}

// Deadlines are civil dates, so travel and daylight saving do not move a goal.
struct Day: Codable, Equatable {
    let year, month, day: Int
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .autoupdatingCurrent
        return cal
    }
    init(_ date: Date, _ cal: Calendar = calendar) {
        year = cal.component(.year, from: date)
        month = cal.component(.month, from: date)
        day = cal.component(.day, from: date)
    }
    func date(_ cal: Calendar = calendar) -> Date {
        cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }
    func distance(from now: Date, _ cal: Calendar = calendar) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date(cal))).day ?? 0
    }
    var label: String { date().formatted(.dateTime.locale(Locale(identifier: "en_US")).month(.abbreviated).day().year()) }
}

struct Entry: Codable, Identifiable {
    var id = UUID()
    var amount: Int
    var time = Date()
}

struct Jar: Codable, Identifiable {
    var id = UUID()
    var label: String
    var target: Int
    var unit: UnitOfMoney = .USD
    var due: Day?
    var entries: [Entry] = []
    var saved: Int { entries.reduce(0) { $0 + $1.amount } }
    var left: Int { max(0, target - saved) }
    var fill: Double { min(1, Double(saved) / Double(target)) }
    var percent: String {
        let n = saved * 100 / target
        return n == 0 && saved > 0 ? "<1%" : "\(min(n, 100))%"
    }
    func weekly(days: Int) -> Int {
        let remaining = left
        return days <= 7 ? remaining : (remaining * 7 + days - 1) / days
    }
    func pace(at now: Date) -> String {
        if left == 0 { return "Goal reached" }
        guard let due else { return unit.show(left) + " to go" }
        let days = due.distance(from: now)
        let amount = unit.show(weekly(days: days))
        if days < 0 { return amount + " overdue" }
        if days == 0 { return amount + " today" }
        return amount + (days < 7 ? " this week" : " per week")
    }
    mutating func record(_ delta: Int, at time: Date = Date()) -> Bool {
        let balance = saved
        guard delta != 0, delta >= -balance, delta <= UnitOfMoney.limit - balance else { return false }
        entries.append(Entry(amount: delta, time: time))
        return true
    }
}

enum Page: String, Codable { case list, new, edit, deposit, withdraw, history, remove }

struct Draft: Codable {
    var page: Page = .list
    var label = ""
    var number = ""
    var unit: UnitOfMoney = .USD
    var dated = false
    var due = Day(Day.calendar.date(byAdding: .month, value: 3, to: Date()) ?? Date())
}

struct Ledger: Codable {
    var jars: [Jar] = []
    var selected: UUID?
    var draft = Draft()
    var focus: Jar? { jars.first { $0.id == selected } ?? jars.first }
    var history: [(Jar,Entry)] {
        jars.flatMap { jar in jar.entries.map { (jar,$0) } }.sorted { $0.1.time > $1.1.time }
    }
    mutating func open(_ page: Page) {
        draft = Draft(page: page)
        if page == .edit, let jar = focus {
            draft.label = jar.label
            draft.unit = jar.unit
            draft.number = jar.unit.digits(jar.target, grouped: false)
            draft.dated = jar.due != nil
            if let day = jar.due { draft.due = day }
        } else if let unit = focus?.unit { draft.unit = unit }
    }
    var error: String? {
        let creating = draft.page == .new || draft.page == .edit || jars.isEmpty
        if creating {
            let name = draft.label.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty { return "Give your jar a name." }
            if jars.contains(where: { $0.label.lowercased() == name.lowercased() && !(draft.page == .edit && $0.id == selected) }) {
                return "That name is already in use."
            }
        }
        guard let n = draft.unit.parse(draft.number) else {
            return "Enter a positive amount up to " + draft.unit.show(UnitOfMoney.limit) + "."
        }
        if let jar = focus {
            if draft.page == .withdraw && n > jar.saved { return "Only " + jar.unit.show(jar.saved) + " is available." }
            if draft.page == .deposit && n > UnitOfMoney.limit - jar.saved { return "This would exceed the balance limit." }
        }
        return nil
    }
    @discardableResult mutating func apply() -> Bool {
        guard error == nil, let n = draft.unit.parse(draft.number) else { return false }
        let name = draft.label.trimmingCharacters(in: .whitespacesAndNewlines)
        let due = draft.dated ? draft.due : nil
        if jars.isEmpty || draft.page == .new {
            let jar = Jar(label: name, target: n, unit: draft.unit, due: due)
            selected = jar.id
            jars.insert(jar, at: 0)
        } else if let i = jars.firstIndex(where: { $0.id == selected }) {
            switch draft.page {
            case .edit:
                jars[i].label = name
                jars[i].target = n
                jars[i].due = due
                if jars[i].entries.isEmpty { jars[i].unit = draft.unit }
            case .withdraw, .deposit:
                guard jars[i].unit == draft.unit, jars[i].record(draft.page == .withdraw ? -n : n) else { return false }
            default: return false
            }
        } else { return false }
        open(.list)
        return true
    }
    mutating func remove() {
        guard draft.page == .remove else { return }
        jars.removeAll { $0.id == selected }
        selected = jars.first?.id
        open(.list)
    }
    func encoded() throws -> Data { try JSONEncoder().encode(self) }
    static func read(_ data: Data) throws -> Ledger {
        let book = try JSONDecoder().decode(Self.self, from: data)
        guard Set(book.jars.map(\.id)).count == book.jars.count, book.focus?.id == book.selected else { throw CocoaError(.fileReadCorruptFile) }
        for jar in book.jars {
            guard (1...UnitOfMoney.limit).contains(jar.target) else { throw CocoaError(.fileReadCorruptFile) }
            var balance = 0
            for entry in jar.entries {
                guard entry.amount >= -balance, entry.amount <= UnitOfMoney.limit - balance else { throw CocoaError(.fileReadCorruptFile) }
                balance += entry.amount
            }
        }
        return book
    }
}
