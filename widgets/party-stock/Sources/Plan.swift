import Foundation
import Combine
import DockMagicKit

struct PartyDay: Codable, Equatable, Comparable {
    var year: Int
    var month: Int
    var day: Int
    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
    static let months = ["January","February","March","April","May","June","July","August","September","October","November","December"]
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
    static func local(_ date: Date = Date(), in calendar: Calendar = calendar) -> Self {
        let c = calendar.dateComponents([.year,.month,.day], from: date)
        return Self(year: c.year ?? 2000, month: c.month ?? 1, day: c.day ?? 1)
    }
    var date: Date? {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
        return Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }
    var valid: Bool { date.map { Self.local($0) == self } ?? false }
    var monthName: String { (1...12).contains(month) ? Self.months[month-1] : "" }
    var short: String { "\(monthName.prefix(3)) \(day)" }
    var long: String { "\(short), \(year)" }
    var first: Self { PartyDay(year: year, month: month, day: 1) }
    var offset: Int { first.date.map { (Self.calendar.component(.weekday, from: $0) + 5) % 7 } ?? 0 }
    var days: Int { first.date.flatMap { Self.calendar.range(of: .day, in: .month, for: $0)?.count } ?? 0 }
    func shifted(_ months: Int) -> Self {
        guard let d = first.date, (-120000...120000).contains(months),
              let new = Self.calendar.date(byAdding: .month, value: months, to: d),
              Self.calendar.component(.era, from: new) == 1 else { return self }
        var result = Self.local(new)
        guard (1...9999).contains(result.year) else { return self }
        result.day = min(result.days,day)
        return result
    }
}

enum Field: String, CaseIterable {
    case adults, children, hours, soft, wine, beer, first, next, coolIce, hotIce, glasses, softBottle, bag, bites, mealHours
    var initial: String {
        switch self {
        case .adults,.children: return "0"
        case .hours: return "3"
        case .soft: return "40"
        case .wine,.beer: return "30"
        case .first,.bag: return "2"
        case .coolIce: return "0.5"
        case .glasses,.bites: return "5"
        case .softBottle: return "6"
        default: return "1"
        }
    }
    var title: String {
        switch self {
        case .adults: return "Adults"
        case .children: return "Children"
        case .hours: return "Hours"
        case .soft: return "Soft drinks"
        case .wine: return "Wine"
        case .beer: return "Beer"
        case .first: return "Drinks 1st hour"
        case .next: return "Drinks/later hour"
        case .coolIce: return "Ice/guest (kg)"
        case .hotIce: return "Ice/guest hot (kg)"
        case .glasses: return "Glasses/wine bottle"
        case .softBottle: return "Servings/soft bottle"
        case .bag: return "Ice/bag (kg)"
        case .bites: return "Bites/guest/hour"
        case .mealHours: return "Appetiser hours"
        }
    }
    var kg: Bool { self == .coolIce || self == .hotIce || self == .bag }
    var limits: ClosedRange<Int> {
        switch self {
        case .adults,.children: return 0...99999
        case .hours: return 1...168
        case .mealHours: return 0...168
        case .soft,.wine,.beer: return 0...100
        case .first,.next,.bites: return 0...99
        case .coolIce,.hotIce: return 0...999
        case .bag: return 1...999
        default: return 1...999
        }
    }
    func parse(_ input: String) -> Int? {
        guard input.utf8.count <= 32 else { return nil }
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        var digits = s
        if kg {
            let parts = s.replacingOccurrences(of: ",", with: ".").components(separatedBy: ".")
            guard parts.count <= 2, s != ".", s != "," else { return nil }
            let tail = parts.count == 2 ? parts[1] : ""
            guard tail.count <= 1 else { return nil }
            digits = parts[0] + (tail.isEmpty ? "0" : tail)
        } else if self == .adults || self == .children {
            let sep = Locale.current.groupingSeparator ?? ","
            if !sep.isEmpty && s.contains(sep) {
                let parts = s.components(separatedBy: sep)
                guard parts.count == 2, (1...2).contains(parts[0].count), parts[1].count == 3 else { return nil }
                digits = parts.joined()
            }
        }
        guard digits.utf8.allSatisfy({ (48...57).contains($0) }),
              let n = Int(digits), limits.contains(n) else { return nil }
        return n
    }
    func format(_ n: Int) -> String { kg ? weight(n) : String(n) }
    var hint: String { "\(format(limits.lowerBound))–\(format(limits.upperBound))" + (kg ? " kg, up to one decimal" : " (whole numbers)") }
}

func weight(_ tenths: Int) -> String {
    tenths % 10 == 0 ? "\(tenths/10)" : "\(tenths/10).\(tenths%10)"
}
func roundUp(_ n: Int, _ size: Int) -> Int { size > 0 && n > 0 ? 1 + (n-1)/size : 0 }

enum Supply: String, CaseIterable {
    case soft = "Soft drinks", wine = "Wine", beer = "Beer", ice = "Ice", food = "Appetisers"
    var unit: String { self == .ice ? "bag" : self == .food ? "piece" : "bottle" }
}
struct Buy: Equatable {
    let item: Supply
    let count: Int
    let detail: String
    let purchased: Int
    var remaining: Int { max(0,count - max(0,purchased)) }
    var done: Bool { remaining == 0 }
    var quantity: String {
        let qty = done ? count : remaining
        let extra = !done && purchased > 0 ? " more" : ""
        return "\(qty.formatted())\(extra) \(item.unit)" + (qty == 1 ? "" : "s")
    }
    var breakdown: String {
        if !done && purchased > 0 {
            return "\(purchased.formatted()) bought · \(count.formatted()) needed in total"
        }
        return detail
    }
}

struct Party: Codable, Equatable, Identifiable {
    var id = UUID()
    var day = PartyDay.local()
    var inputs: [String:String] = [:]
    var hot = false
    var meal = false
    var bought: [String:Int] = [:]
    var notes = ""
    var previousPartyID: UUID?
    var finished: Bool? = false
    var archived: Bool { finished == true }
    subscript(_ field: Field) -> String {
        get { inputs[field.rawValue] ?? field.initial }
        set { inputs[field.rawValue] = newValue }
    }
    func value(_ key: Field) -> Int { key.parse(self[key]) ?? 0 }
    var guests: Int { value(.adults) + value(.children) }
    var mix: Int { value(.soft) + value(.wine) + value(.beer) }
    var invalid: Field? { Field.allCases.first { $0.parse(self[$0]) == nil } }
    var issue: String? {
        if let bad = invalid { return "\(bad.title) needs \(bad.hint)." }
        if guests == 0 { return "Add guests to calculate your list." }
        if value(.adults) > 0 && mix != 100 { return "Adult shares total \(mix)%. Adjust them to 100%." }
        return nil
    }
    var rows: [Buy] {
        guard issue == nil else { return [] }
        let h = value(.hours)
        let rate = value(.first) + (h - 1) * value(.next)
        let adult = rate * value(.adults)
        var list = [Buy]()
        func add(_ item: Supply, _ n: Int, _ detail: String) {
            if n > 0 { list.append(Buy(item: item, count: n, detail: detail, purchased: bought[item.rawValue] ?? 0)) }
        }
        let soft = roundUp(adult * value(.soft), 100) + rate * value(.children)
        let wine = roundUp(adult * value(.wine), 100)
        let beer = roundUp(adult * value(.beer), 100)
        let ice = guests * value(hot ? .hotIce : .coolIce)
        let duration = meal ? min(h,value(.mealHours)) : h
        add(.soft,roundUp(soft,value(.softBottle)),"\(soft.formatted()) \(soft == 1 ? "serving" : "servings") · \(value(.softBottle)) per bottle")
        add(.wine,roundUp(wine,value(.glasses)),"\(wine.formatted()) \(wine == 1 ? "glass" : "glasses") · \(value(.glasses)) per bottle")
        add(.beer,beer,"One serving per bottle")
        add(.ice,roundUp(ice,value(.bag)),"\(weight(ice)) kg · \(weight(value(.bag))) kg per bag")
        add(.food,guests * duration * value(.bites),"\(value(.bites)) per guest × \(duration) \(duration == 1 ? "hour" : "hours")")
        return list
    }
    var left: Int { rows.filter { !$0.done }.count }
    mutating func tick(_ row: Buy) {
        bought[row.item.rawValue] = row.done ? nil : row.count
    }
    func repeatPlan(today: PartyDay) -> Party {
        var next = Party(day: today)
        next.previousPartyID = id
        next.inputs = inputs
        next.hot = hot
        next.meal = meal
        return next
    }
}

enum StorageProblem: Error { case incompatible, full }
struct PartyBook: Codable, Equatable {
    var version: Int? = 2
    var parties: [Party] = []
    var active: Party? { parties.first { !$0.archived } }
    // New plans are inserted at the front. Reusing a plan points to
    // that specific party so edits in history stay in sync.
    func lastNote(for plan: Party) -> String? {
        guard !plan.archived else { return nil }
        let previous = parties.first { party in
            party.archived && (plan.previousPartyID == nil || plan.previousPartyID == party.id)
        }
        guard let note = previous?.notes.trimmingCharacters(in:.whitespacesAndNewlines),
              !note.isEmpty else { return nil }
        return note
    }
    static func read(_ string: String?) throws -> Self {
        guard let string else { return Self() }
        let data = Data(string.utf8)
        let decoder = JSONDecoder()
        var book: Self
        if string.trimmingCharacters(in: .whitespacesAndNewlines).first == "[" {
            book = Self(parties: try decoder.decode([Party].self, from: data))
        } else {
            book = try decoder.decode(Self.self, from: data)
        }
        guard (1...2).contains(book.version ?? 1), book.parties.allSatisfy({ $0.day.valid }),
              Set(book.parties.map(\.id)).count == book.parties.count,
              book.parties.filter({ !$0.archived }).count <= 1 else { throw StorageProblem.incompatible }
        book.version = 2
        return book
    }
    func saved() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 500000 else { throw StorageProblem.full }
        return String(decoding: data, as: UTF8.self)
    }
}

@MainActor
final class PartyStore: ObservableObject {
    static let shared = PartyStore()
    enum Phase { case reading, ready, failed }
    @Published private(set) var phase = Phase.reading
    @Published private(set) var book = PartyBook()
    @Published var today = PartyDay.local()
    @Published var errorText: String?
    private var reading = false
    private var saving = false
    private var pending: String?
    var unsaved: Bool { pending != nil && errorText != nil }
    private var bag = Set<AnyCancellable>()
    private let read: () async throws -> String?
    private let write: (String) async throws -> Void

    init(read: @escaping () async throws -> String? = { try await DM.storageGet("party.book") },
         write: @escaping (String) async throws -> Void = { try await DM.storageSet("party.book",$0) }) {
        self.read = read
        self.write = write
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main).sink { [weak self] _ in
                self?.today = PartyDay.local()
            }.store(in: &bag)
        }
    }
    func load() async {
        today = PartyDay.local()
        guard !reading, phase != .ready else { return }
        reading = true
        phase = .reading
        defer { reading = false }
        do {
            book = try PartyBook.read(try await read())
            phase = .ready
        } catch { phase = .failed }
    }
    func change(_ update: (inout PartyBook) -> Void) {
        guard phase == .ready else { return }
        var copy = book
        update(&copy)
        guard copy != book else { return }
        do {
            pending = try copy.saved()
            book = copy
            Task { await flush() }
        } catch { errorText = "Storage full. Change skipped. Shorten notes or delete an old party." }
    }
    func flush() async {
        guard phase == .ready, !saving else { return }
        saving = true
        defer { saving = false }
        while let snapshot = pending {
            do {
                try await write(snapshot)
                if pending == snapshot { pending = nil }
                errorText = nil
            } catch {
                if pending != snapshot { continue }
                errorText = "Changes are in memory only. Couldn’t save to this Mac."
                return
            }
        }
    }
}
