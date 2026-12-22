import Foundation
import DockMagicKit
import Combine

enum Tender: String, Codable, CaseIterable {
    case usd = "USD", eur = "EUR", gbp = "GBP", vnd = "VND", jpy = "JPY", inr = "INR", cad = "CAD", aud = "AUD"
    var symbol: String {
        switch self {
        case .eur: return "€"
        case .gbp: return "£"
        case .vnd: return "₫"
        case .jpy: return "¥"
        case .inr: return "₹"
        default: return "$"
        }
    }
    var places: Int { self == .vnd || self == .jpy ? 0 : 2 }
    static var local: Tender { Tender(rawValue: Locale.current.currency?.identifier ?? "") ?? .usd }
    func digits(_ units: Int) -> String {
        guard places > 0 else { return String(units) }
        return "\(units / 100)." + String(format: "%02d", units % 100)
    }
    func money(_ units: Int) -> String {
        let parts = digits(units).split(separator: ".")
        var whole = ""
        for (i, c) in parts[0].reversed().enumerated() {
            if i > 0 && i % 3 == 0 { whole = "," + whole }
            whole = String(c) + whole
        }
        return symbol + whole + (places > 0 ? "." + parts[1] : "")
    }
}

// A single separator followed by three digits is a thousands separator.
// Accept either decimal mark, but reject malformed grouping and excess precision.
func readNumber(_ input: String, places: Int = 2, limit: Int = 999_999_999) -> Int? {
    let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !s.isEmpty, s.allSatisfy({ "0123456789.,".contains($0) }) else { return nil }
    var whole = s, fraction = ""
    if let i = s.lastIndex(where: { $0 == "." || $0 == "," }) {
        let tail = s[s.index(after: i)...]
        if tail.count != 3 {
            guard !tail.isEmpty, tail.count <= places, !s[..<i].contains(s[i]) else { return nil }
            whole = String(s[..<i])
            fraction = String(tail)
        }
    }
    if let mark = whole.first(where: { $0 == "." || $0 == "," }) {
        let groups = whole.components(separatedBy: String(mark))
        guard (1...3).contains(groups[0].count), groups[0].first != "0",
              groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
        whole = groups.joined()
    }
    guard let result = Int(whole + fraction + String(repeating: "0", count: places - fraction.count)),
          result <= limit else { return nil }
    return result
}

struct Guest: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
}
struct Dish: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var price: Int
    var seats = Set<UUID>()
}
struct Dinner: Codable, Equatable {
    var currency = Tender.local
    var guests = [Guest]()
    var dishes = [Dish]()
    var tax = "0", tip = "0"
    var guestDraft = "", dishDraft = "", priceDraft = ""
    var editingGuest: UUID?
    var editingDish: UUID?
    var subtotal: Int { dishes.reduce(0) { $0 + $1.price } }
    static let maxGuests = 16
    static let maxSubtotal = 999_999_999
    static func rate(_ s: String) -> Int? { s.isEmpty ? 0 : readNumber(s, limit: 10_000) }
    var guestName: String { guestDraft.trimmingCharacters(in: .whitespacesAndNewlines) }
    var dishName: String { dishDraft.trimmingCharacters(in: .whitespacesAndNewlines) }
    var duplicate: Bool { guests.contains { $0.id != editingGuest && $0.name.lowercased() == guestName.lowercased() } }
    var price: Int? {
        let replaced = dishes.first { $0.id == editingDish }?.price ?? 0
        return readNumber(priceDraft, places: currency.places, limit: Self.maxSubtotal - subtotal + replaced)
    }
    mutating func saveGuest() -> UUID? {
        guard !guestName.isEmpty, !duplicate else { return nil }
        let guest = Guest(id: editingGuest ?? UUID(), name: guestName)
        if let i = guests.firstIndex(where: { $0.id == guest.id }) { guests[i] = guest }
        else if guests.count < Self.maxGuests { guests.append(guest) }
        else { return nil }
        editingGuest = nil
        guestDraft = ""
        return guest.id
    }
    mutating func removeGuest(_ id: UUID) {
        guests.removeAll { $0.id == id }
        for i in dishes.indices { dishes[i].seats.remove(id) }
        editingGuest = nil
        guestDraft = ""
    }
    mutating func saveDish() -> UUID? {
        guard !dishName.isEmpty, let price, price > 0 else { return nil }
        var dish = Dish(id: editingDish ?? UUID(), name: dishName, price: price)
        if let i = dishes.firstIndex(where: { $0.id == dish.id }) {
            dish.seats = dishes[i].seats
            dishes[i] = dish
        } else if dishes.count < 200 { dishes.append(dish) }
        else { return nil }
        editingDish = nil
        dishDraft = ""
        priceDraft = ""
        return dish.id
    }
    mutating func assign(_ dish: UUID, to guest: UUID, toggle: Bool) {
        guard let i = dishes.firstIndex(where: { $0.id == dish }), guests.contains(where: { $0.id == guest }) else { return }
        if toggle && dishes[i].seats.contains(guest) { dishes[i].seats.remove(guest) }
        else { dishes[i].seats.insert(guest) }
    }
    func names(_ dish: Dish) -> String {
        guests.filter { dish.seats.contains($0.id) }.map(\.name).joined(separator: ", ")
    }
    static var sample: Dinner {
        let people = ["Alex", "Sam", "Jamie", "Riley"].map { Guest(name: $0) }
        func item(_ title: String, _ price: Int, _ seats: [Int]) -> Dish {
            Dish(name: title, price: price, seats: Set(seats.map { people[$0].id }))
        }
        return Dinner(currency: .usd, guests: people, dishes: [
            item("Margherita", 2400, [0,1,2,3]), item("Caesar salad", 1250, [0,2]),
            item("Rigatoni", 1800, [1]), item("Lemonade", 900, [0,3]),
            item("Tiramisu", 1100, [2,3])
        ], tax: "8.5", tip: "18")
    }
}

struct Split {
    let tax: Int, tip: Int, total: Int, average: Int
    let validRates: Bool, missing: Int
    var owed = [UUID: Int]()
    var complete: Bool { validRates && total > 0 && missing == 0 }
    init(_ dinner: Dinner) {
        let base = dinner.subtotal
        let t = Dinner.rate(dinner.tax), p = Dinner.rate(dinner.tip)
        validRates = t != nil && p != nil
        tax = (base * (t ?? 0) + 5000) / 10000
        tip = (base * (p ?? 0) + 5000) / 10000
        total = base + tax + tip
        let count = dinner.guests.count
        average = count == 0 ? 0 : (total + count / 2) / count
        missing = dinner.dishes.filter { $0.seats.isEmpty }.count
        guard base > 0, count > 0, validRates else { return }

        // LCM(1...16) keeps even a third of a cent exact. Allocate the final
        // total by food weights, largest remainder first, tied by seat order.
        let scale = 720720
        var weights = [UUID: Int]()
        for dish in dinner.dishes where !dish.seats.isEmpty {
            let share = dish.price * (scale / dish.seats.count)
            for id in dish.seats { weights[id, default: 0] += share }
        }
        let denominator = base * scale
        var fractions = [(seat: Int, remainder: Int)]()
        var left = total
        for (i, guest) in dinner.guests.enumerated() {
            let weight = weights[guest.id, default: 0]
            let product = weight.multipliedFullWidth(by: total)
            let part = denominator.dividingFullWidth(product)
            owed[guest.id] = part.quotient
            left -= part.quotient
            fractions.append((i, part.remainder))
        }
        if missing == 0 {
            fractions.sort { $0.remainder == $1.remainder ? $0.seat < $1.seat : $0.remainder > $1.remainder }
            for entry in fractions.prefix(left) { owed[dinner.guests[entry.seat].id, default: 0] += 1 }
        }
    }

    func summary(_ dinner: Dinner) -> String? {
        guard complete else { return nil }
        let money = dinner.currency.money
        var lines = ["Dinner • \(dinner.currency.rawValue)"]
        lines += dinner.guests.map { "\($0.name) — \(money(owed[$0.id, default: 0]))" }
        lines += ["", "Subtotal \(money(dinner.subtotal))", "Tax (\(dinner.tax.isEmpty ? "0" : dinner.tax)%) \(money(tax))",
                  "Tip (\(dinner.tip.isEmpty ? "0" : dinner.tip)%) \(money(tip))", "Total \(money(total))", ""]
        lines += dinner.dishes.map { "\($0.name) \(money($0.price)) — \(dinner.names($0))" }
        return lines.joined(separator: "\n")
    }
}

final class DinnerBook: ObservableObject {
    static let shared = DinnerBook()
    @Published var dinner = Dinner() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var failed = false
    @Published var saveFailed = false
    private let key = "bill-splitter.dinner.v1"
    private var writing = false
    private var dirty = false
    private init() { Task { await load() } }
    @MainActor func load() async {
        failed = false
        do {
            if let value = try await DM.storageGet(key) {
                dinner = try JSONDecoder().decode(Dinner.self, from: Data(value.utf8))
            }
            ready = true
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(dinner)
                    try await DM.storageSet(key, String(decoding: data, as: UTF8.self))
                    saveFailed = false
                } catch { saveFailed = true }
            }
            writing = false
        }
    }
}
