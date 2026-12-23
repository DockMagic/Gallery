import Foundation
import SwiftUI
import Combine
import DockMagicKit

func units(_ number: Int, _ unit: String) -> String {
    "\(number) \(unit)" + (number == 1 ? "" : "s")
}
func clean(_ value: String) -> String {
    value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
}
func keyFor(_ value: String) -> String { clean(value).lowercased() }

struct Day: Equatable, Codable, Comparable {
    var year: Int
    var month: Int
    var day: Int
    init(_ y: Int, _ m: Int, _ d: Int) { year = y; month = m; day = d }
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return c
    }
    static func from(_ date: Date, in zone: TimeZone = .current) -> Day {
        var cal = calendar
        cal.timeZone = zone
        let parts = cal.dateComponents([.year, .month, .day], from: date)
        return Day(parts.year ?? 2000, parts.month ?? 1, parts.day ?? 1)
    }
    static var today: Day { from(Date()) }
    static func < (a: Day, b: Day) -> Bool { (a.year,a.month,a.day) < (b.year,b.month,b.day) }
    var date: Date? {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
        return Self.calendar.date(from: DateComponents(year: year, month: month, day: day))
    }
    var valid: Bool {
        guard let date else { return false }
        return Self.from(date, in: Self.calendar.timeZone) == self
    }
    var first: Day { Day(year, month, 1) }
    func adding(_ n: Int, _ component: Calendar.Component = .day) -> Day {
        guard let date, let next = Self.calendar.date(byAdding: component, value: n, to: date) else { return self }
        return Self.from(next, in: Self.calendar.timeZone)
    }
    func age(_ today: Day) -> Int {
        guard let a = date, let b = today.date else { return 0 }
        return Self.calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }
    func relative(_ today: Day) -> String {
        let n = age(today)
        if n == 0 { return "Today" }
        if n == -1 { return "Tomorrow" }
        return n < 0 ? "In " + units(-n, "day") : units(n, "day") + " ago"
    }
    var monthName: String {
        let names = ["January","February","March","April","May","June","July","August","September","October","November","December"]
        return (1...12).contains(month) ? names[month-1] : ""
    }
    var label: String { "\(monthName.prefix(3)) \(day), \(year)" }
}

struct Drawer: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
}
struct Category: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var days: Int?
}
struct Frozen: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var portions: Int
    var frozen: Day
    var drawer: UUID
    var category: UUID
}
struct EntryForm: Codable, Equatable {
    enum Kind: String, Codable { case item, drawer, category }
    var kind: Kind
    var editing: UUID?
    var name = ""
    var quantity = "1"
    var frozen = Day.today
    var drawer: UUID?
    var category: UUID?
    var basket = false
    var position: Int?
    var limit = ""
    init(_ kind: Kind) { self.kind = kind }
    init(_ food: Frozen) {
        kind = .item
        editing = food.id
        name = food.name
        quantity = String(food.portions)
        frozen = food.frozen
        drawer = food.drawer
        category = food.category
    }
    init(_ bin: Drawer) { kind = .drawer; editing = bin.id; name = bin.name }
    init(_ group: Category) {
        kind = .category; editing = group.id; name = group.name
        limit = group.days.map(String.init) ?? ""
    }
}
struct ShoppingItem: Identifiable, Equatable {
    var name: String
    var count: Int
    var id: String { keyFor(name) }
    var detail: String { count == 0 ? "Out of stock" : units(count,"portion") + " left" }
}

struct TakenPortion: Identifiable {
    let id = UUID()
    let item: Frozen
    let index: Int
    let expires: ContinuousClock.Instant
    var message: String { "Took one \(item.name)" }
}

struct Inventory: Codable, Equatable {
    var version = 2
    var drawers: [Drawer] = []
    var categories = ["Other","Meat","Seafood","Vegetables","Fruit","Meals","Bakery"].map { Category(name: $0) }
    var items: [Frozen] = []
    var finished: [String]? = []
    var draft: EntryForm?
    var basketMode: Bool?
    var bin: String { basketMode == true ? "Basket" : "Drawer" }
    var oldest: Frozen? { items.min { $0.frozen < $1.frozen } }
    func drawerName(_ id: UUID?) -> String { drawers.first { $0.id == id }?.name ?? "Choose \(bin.lowercased())" }
    func categoryName(_ id: UUID?) -> String { categories.first { $0.id == id }?.name ?? "Choose category" }
    func flagged(_ item: Frozen, today: Day) -> Bool {
        guard let limit = categories.first(where: { $0.id == item.category })?.days else { return false }
        return item.frozen.age(today) > limit
    }
    func matching(_ search: String = "", drawer: UUID? = nil, oldestFirst: Bool = true) -> [Frozen] {
        let query = clean(search)
        return items.filter { food in
            (drawer == nil || food.drawer == drawer) &&
            (query.isEmpty || [food.name,drawerName(food.drawer),categoryName(food.category)].contains { $0.localizedCaseInsensitiveContains(query) })
        }.sorted { oldestFirst ? $0.frozen < $1.frozen : $0.frozen > $1.frozen }
    }
    var shopping: [ShoppingItem] {
        var totals: [String:ShoppingItem] = [:]
        for name in finished ?? [] { totals[keyFor(name)] = ShoppingItem(name: name, count: 0) }
        for food in items {
            totals[keyFor(food.name),default: ShoppingItem(name: food.name,count: 0)].count += food.portions
        }
        return totals.values.filter { $0.count <= 1 }.sorted { $0.id < $1.id }
    }
    var copyText: String { shopping.map { "\($0.name) — \($0.detail)" }.joined(separator: "\n") }

    static func number(_ text: String, max: Int) -> Int? {
        let s = clean(text)
        guard s.allSatisfy({ $0.isNumber }), let n = Int(s), (1...max).contains(n) else { return nil }
        return n
    }
    static func goodName(_ s: String) -> Bool { !clean(s).isEmpty && s.count <= 120 && s.utf8.count <= 1024 }

    mutating func save(_ form: EntryForm, today: Day) -> String? {
        let title = clean(form.name)
        guard Self.goodName(title) else { return "Enter a name between 1 and 120 characters." }
        let id = form.editing ?? UUID()
        switch form.kind {
        case .drawer:
            guard !drawers.contains(where: { keyFor($0.name) == keyFor(title) && $0.id != id }) else { return "That name is already on the map." }
            basketMode = form.basket
            if let i = drawers.firstIndex(where: { $0.id == id }) { drawers[i].name = title }
            else { drawers.append(Drawer(id: id,name: title)) }
            if let position = form.position, let old = drawers.firstIndex(where:{ $0.id == id }) {
                let moved = drawers.remove(at:old)
                drawers.insert(moved,at:max(0,min(position,drawers.count)))
            }
        case .category:
            guard !categories.contains(where: { keyFor($0.name) == keyFor(title) && $0.id != id }) else { return "That category already exists." }
            let days = Self.number(form.limit,max: 36500)
            guard days != nil || clean(form.limit).isEmpty else { return "Use 1 to 36500 whole days, or leave it blank." }
            let group = Category(id: id,name: title,days: days)
            if let i = categories.firstIndex(where: { $0.id == id }) { categories[i] = group }
            else { categories.append(group) }
        case .item:
            guard let n = Self.number(form.quantity,max: 99999) else { return "Enter 1 to 99999 whole portions." }
            guard form.frozen.valid, form.frozen <= today else { return "Choose today or an earlier date." }
            guard let d = form.drawer, drawers.contains(where: { $0.id == d }) else { return "Choose a \(bin.lowercased()) on the map." }
            guard let c = form.category, categories.contains(where: { $0.id == c }) else { return "Choose a category." }
            let food = Frozen(id: id,name: title,portions: n,frozen: form.frozen,drawer: d,category: c)
            if let i = items.firstIndex(where: { $0.id == id }) { items[i] = food }
            else { items.append(food) }
            finished?.removeAll { keyFor($0) == keyFor(title) }
        }
        draft = nil
        return nil
    }
    @discardableResult
    mutating func take(_ id: UUID, now: ContinuousClock.Instant = .now) -> TakenPortion? {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return nil }
        let taken = TakenPortion(item:items[i],index:i,expires:now.advanced(by:.seconds(10)))
        if items[i].portions > 1 { items[i].portions -= 1; return taken }
        let name = items.remove(at: i).name
        if !items.contains(where: { keyFor($0.name) == keyFor(name) }) {
            finished = (finished ?? []) + [name]
        }
        return taken
    }
    mutating func undo(_ taken: TakenPortion, now: ContinuousClock.Instant = .now) -> Bool {
        guard now < taken.expires else { return false }
        let item = taken.item
        if item.portions == 1 {
            guard !items.contains(where: { $0.id == item.id }),
                  drawers.contains(where: { $0.id == item.drawer }),
                  categories.contains(where: { $0.id == item.category }) else { return false }
            items.insert(item,at:min(taken.index,items.count))
            finished?.removeAll { keyFor($0) == keyFor(item.name) }
        } else {
            guard let i = items.firstIndex(where: { $0.id == item.id }),
                  items[i].portions == item.portions-1 else { return false }
            items[i].portions += 1
        }
        return true
    }
    mutating func delete(_ form: EntryForm) -> String? {
        guard let id = form.editing else { return "Select a saved entry." }
        switch form.kind {
        case .item: items.removeAll { $0.id == id }
        case .drawer:
            guard !items.contains(where: { $0.drawer == id }) else { return "Move the items out before deleting this \(bin.lowercased())." }
            drawers.removeAll { $0.id == id }
        case .category:
            guard categories.count > 1 else { return "Keep at least one category." }
            guard !items.contains(where: { $0.category == id }) else { return "Change the category on these items first." }
            categories.removeAll { $0.id == id }
        }
        draft = nil
        return nil
    }
    enum Problem: Error { case invalid, full }
    static func read(_ value: String?) throws -> Inventory {
        guard let value else { return Inventory() }
        var s = try JSONDecoder().decode(Inventory.self,from: Data(value.utf8))
        let bins = Set(s.drawers.map(\.id)), groups = Set(s.categories.map(\.id))
        guard (1...2).contains(s.version), !groups.isEmpty,
            bins.count == s.drawers.count, groups.count == s.categories.count,
            Set(s.items.map(\.id)).count == s.items.count,
            s.drawers.allSatisfy({goodName($0.name)}),
            s.categories.allSatisfy({goodName($0.name) && (1...36500).contains($0.days ?? 1)}),
            s.items.allSatisfy({goodName($0.name) && $0.frozen.valid && $0.portions > 0 && $0.portions <= 99999 && bins.contains($0.drawer) && groups.contains($0.category)}),
            (s.finished ?? []).allSatisfy({goodName($0)}), s.draft?.frozen.valid != false
        else { throw Problem.invalid }
        s.version = 2
        if s.finished == nil { s.finished = [] }
        return s
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 510000 else { throw Problem.full }
        return String(decoding: data,as: UTF8.self)
    }
}

@MainActor final class ColdStore: ObservableObject {
    static let shared = ColdStore()
    enum Phase { case initial, loading, ready, failed }
    @Published private(set) var state = Inventory()
    @Published private(set) var phase = Phase.initial
    @Published var today = Day.today
    @Published var warning: String?
    private var writing = false
    private var pending: String?
    private let get: () async throws -> String?
    private let put: (String) async throws -> Void
    private var observers = Set<AnyCancellable>()
    init(get: @escaping () async throws -> String? = { try await DM.storageGet("freezer.map") },
         put: @escaping (String) async throws -> Void = { try await DM.storageSet("freezer.map",$0) }) {
        self.get = get
        self.put = put
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.updateDay() }.store(in: &observers)
        }
    }
    func updateDay() { if today != .today { today = .today } }
    func load() async {
        updateDay()
        guard phase == .initial || phase == .failed else { return }
        phase = .loading
        do {
            state = try Inventory.read(try await get())
            phase = .ready
        } catch { phase = .failed }
    }
    @discardableResult func commit(_ next: Inventory) -> Bool {
        guard phase == .ready else { return false }
        do { pending = try next.encoded() }
        catch { warning = "Storage full. Shorten this entry or remove an unused one."; return false }
        state = next
        warning = nil
        flush()
        return true
    }
    func flush() {
        guard phase == .ready, !writing, pending != nil else { return }
        writing = true
        Task {
            defer { writing = false }
            while let value = pending {
                pending = nil
                do { try await put(value); warning = nil }
                catch {
                    if pending == nil { pending = value }
                    warning = "Changes aren’t saved yet. Retry before closing the app."
                    return
                }
            }
        }
    }
    var busy: Bool { writing }
    var canRetry: Bool { pending != nil }
}

