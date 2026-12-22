import SwiftUI
import Combine
import DockMagicKit

enum Drawing: String, CaseIterable, Codable {
    case tomato, pizza, noodles, taco, fish, egg, greens, burger
}

func clean(_ text: String) -> String {
    text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
}

struct Dish: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var name = ""
    var ingredients = ""
    var drawing = Drawing.tomato

    var items: [String] {
        var seen = Set<String>()
        return ingredients.split(whereSeparator: { $0 == "," || $0.isNewline })
            .map { clean(String($0)) }.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }
    var valid: Bool { !clean(name).isEmpty && !items.isEmpty }
}

struct Grocery: Identifiable, Equatable {
    let name: String
    var uses = 1
    var id: String { name.lowercased() }
    var label: String { uses == 1 ? name : "\(name) ×\(uses)" }
}

struct MenuWeek: Codable, Equatable {
    var slots = [String?](repeating: nil, count: 14)
    var checked = Set<String>()
}

struct Dates {
    let key: String
    let days: [Date]
    let today: Int?
    let calendar: Calendar

    init(_ date: Date, offset: Int = 0, zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        calendar = cal
        let index = (cal.component(.weekday, from: date) + 5) % 7
        today = offset == 0 ? index : nil
        let start = cal.startOfDay(for: date)
        days = (0..<7).map { cal.date(byAdding: .day, value: offset * 7 - index + $0, to: start)! }
        let parts = cal.dateComponents([.year,.month,.day], from: days[0])
        key = "\(parts.year!)-\(parts.month!)-\(parts.day!)"
    }
    func number(_ i: Int) -> Int { calendar.component(.day, from: days[i]) }
    var title: String {
        let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
        let a = months[calendar.component(.month, from: days[0])-1]
        let b = months[calendar.component(.month, from: days[6])-1]
        let end = a == b ? "" : b + " "
        return "\(a) \(number(0)) – \(end)\(number(6)), \(calendar.component(.year, from: days[6]))"
    }
}

struct Planner: Codable, Equatable {
    var dishes: [Dish] = []
    var weeks: [String: MenuWeek] = [:]
    var draft: Dish?

    func dish(_ id: String?) -> Dish? { dishes.first { $0.id == id } }
    func dinner(_ date: Date, zone: TimeZone = .current) -> Dish? {
        let dates = Dates(date, zone: zone)
        return dish(weeks[dates.key]?.slots[dates.today! * 2 + 1])
    }
    func groceries(_ key: String) -> [Grocery] {
        var result: [Grocery] = []
        var positions: [String: Int] = [:]
        for id in weeks[key]?.slots ?? [] {
            guard let id, let dish = dish(id) else { continue }
            for item in dish.items {
                let token = item.lowercased()
                if let i = positions[token] { result[i].uses += 1 }
                else {
                    positions[token] = result.count
                    result.append(Grocery(name: item))
                }
            }
        }
        return result
    }
    func listText(_ key: String) -> String {
        let checks = weeks[key]?.checked ?? []
        return groceries(key).map { (checks.contains($0.id) ? "☑ " : "☐ ") + $0.label }.joined(separator: "\n")
    }
    mutating func reconcile(_ key: String) {
        let ids = groceries(key).map(\.id)
        weeks[key]?.checked.formIntersection(ids)
        if weeks[key]?.slots.allSatisfy({ $0 == nil }) == true { weeks.removeValue(forKey: key) }
    }
    mutating func place(_ id: String?, in key: String, at index: Int, from old: Int? = nil) {
        guard (0..<14).contains(index), id == nil || dish(id) != nil else { return }
        var week = weeks[key] ?? MenuWeek()
        if let old {
            guard (0..<14).contains(old), week.slots[old] == id, id != nil else { return }
            week.slots.swapAt(index, old)
        } else { week.slots[index] = id }
        weeks[key] = week
        reconcile(key)
    }
    mutating func toggle(_ item: String, in key: String) {
        guard groceries(key).contains(where: { $0.id == item }) else { return }
        if weeks[key]?.checked.remove(item) == nil { weeks[key]?.checked.insert(item) }
    }
    mutating func commit() {
        guard var dish = draft, dish.valid else { return }
        dish.name = clean(dish.name)
        dish.ingredients = dish.items.joined(separator: ", ")
        if let i = dishes.firstIndex(where: { $0.id == dish.id }) {
            dishes[i] = dish
            for key in Array(weeks.keys) { reconcile(key) }
        } else { dishes.insert(dish, at: 0) }
        draft = nil
    }
    mutating func delete(_ id: String) {
        dishes.removeAll { $0.id == id }
        if draft?.id == id { draft = nil }
        for (key, week) in weeks where week.slots.contains(id) {
            weeks[key]?.slots = week.slots.map { $0 == id ? nil : $0 }
            reconcile(key)
        }
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ text: String?) throws -> Planner {
        guard let text else { return Planner() }
        let plan = try JSONDecoder().decode(Planner.self, from: Data(text.utf8))
        guard plan.weeks.values.allSatisfy({ $0.slots.count == 14 }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return plan
    }

    static func sample(_ dates: Dates) -> Planner {
        var plan = Planner()
        plan.dishes = [
            Dish(name:"Margherita", ingredients:"Pizza dough, Basil, Mozzarella", drawing:.pizza),
            Dish(name:"Miso ramen", ingredients:"Noodles, Miso, Eggs", drawing:.noodles),
            Dish(name:"Fish tacos", ingredients:"Tortillas, Cod, Lime", drawing:.taco),
            Dish(name:"Garden salad", ingredients:"Lettuce, Tomatoes, Basil", drawing:.greens),
            Dish(name:"Baked salmon", ingredients:"Salmon, Lime", drawing:.fish),
            Dish(name:"Egg toast", ingredients:"Eggs, Bread", drawing:.egg),
            Dish(name:"Bean burger", ingredients:"Beans, Buns, Lettuce", drawing:.burger)
        ]
        let layout: [Int?] = [3,0,5,4,2,1,nil,6,3,nil,nil,2,nil,nil]
        for (i, d) in layout.enumerated() {
            if let d { plan.place(plan.dishes[d].id, in: dates.key, at: i) }
        }
        plan.toggle("lettuce", in: dates.key)
        plan.toggle("pizza dough", in: dates.key)
        return plan
    }
}

enum Phase { case loading, ready, failed }

final class Kitchen: ObservableObject {
    static let shared = Kitchen()
    @Published private(set) var phase: Phase = .loading
    @Published var plan = Planner() { didSet { save() } }
    @Published var saveFailed = false
    private var pending: Planner?
    private var writing = false
    private let key = "meal-plan-v1"
    private init() { Task { await load() } }

    @MainActor func load() async {
        phase = .loading
        do {
            plan = try Planner.read(try await DM.storageGet(key))
            phase = .ready
        } catch { phase = .failed }
    }

    // Serialize writes and keep the newest draft even when the popup has closed.
    func save() {
        guard phase == .ready else { return }
        pending = plan
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while let next = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, next.encoded())
                    saveFailed = false
                } catch { saveFailed = true }
            }
            writing = false
        }
    }
}
