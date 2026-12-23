import Foundation
import Combine
import DockMagicKit

enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return c
    }
    static func index(_ date: Date, zone: TimeZone = .current) -> Int {
        Int(floor((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))) / 86400))
    }
    static var today: Int { index(Date()) }
    static func date(_ n: Int) -> Date { Date(timeIntervalSince1970: Double(n) * 86400) }
    static func label(_ n: Int, month: Bool = false) -> String {
        guard (-719162...2932896).contains(n) else { return "Beyond year 9999" }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = month ? "MMMM yyyy" : "MMM d, yyyy"
        return f.string(from: date(n))
    }
    static func morning(_ n: Int) -> Date? {
        var local = calendar
        local.timeZone = .current
        var parts = calendar.dateComponents([.year,.month,.day], from: date(n))
        parts.hour = 9
        return local.date(from: parts)
    }
}

func amount(_ raw: String, locale: Locale = .current) -> Double? {
    var s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
    guard !s.isEmpty, s.count <= 32 else { return nil }
    let group = locale.groupingSeparator ?? ","
    let decimal = locale.decimalSeparator ?? "."
    if s.contains(group) {
        let parts = s.components(separatedBy: decimal)
        let blocks = parts[0].components(separatedBy: group)
        if blocks.count > 1, (1...3).contains(blocks[0].count), blocks.dropFirst().allSatisfy({ $0.count == 3 }), !parts.dropFirst().contains(where:{$0.contains(group)}) {
            s = s.replacingOccurrences(of:group,with:"")
        } else if s.contains(decimal) { return nil }
    }
    s = s.replacingOccurrences(of:",",with:".")
    guard s.allSatisfy({ "0123456789.".contains($0) }), let v = Double(s), v <= 1e12, v == 0 || v >= 0.001 else { return nil }
    return v
}
func number(_ v: Double, money: Bool = false) -> String {
    v.formatted(.number.precision(.fractionLength(money ? 2...2 : 0...3)))
}
struct Pet: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var grams = ""
}
struct Reading: Codable, Identifiable {
    var id = UUID()
    var day = Day.today
    var kg = ""
}
struct Sack: Codable, Identifiable {
    var id = UUID()
    var opened = Day.today
    var kg = ""
    var price = ""
    var pets = [Pet()]
    var readings: [Reading]? = []
    var weight: Double { amount(kg) ?? 0 }
    var planned: Double { pets.reduce(0){ $0 + (amount($1.grams) ?? 0) } }
    var cost: Double? { weight > 0 ? amount(price).map { $0 / weight } : nil }
    func problem(_ now: Int) -> String? {
        if weight <= 0 || weight > 1e6 { return "Enter a bag weight from 0.001 to 1,000,000 kg." }
        if opened > now || opened < -25567 { return "Choose an opening date from 1900 through today." }
        if !price.isEmpty {
            guard let total = amount(price), abs(total*100 - (total*100).rounded()) < 0.001 else {
                return "Enter a price with up to two decimals and no currency sign."
            }
        }
        if pets.isEmpty || pets.contains(where: { (amount($0.grams) ?? 0) <= 0 }) { return "Add a daily portion in grams for each animal." }
        var days = Set<Int>()
        for r in readings ?? [] {
            if !(opened...now).contains(r.day) { return "Weigh-ins must fall between opening and today." }
            if !days.insert(r.day).inserted { return "Edit the existing weigh-in for that day." }
            if (amount(r.kg) ?? .infinity) > weight { return "Enter remaining kg between zero and the bag weight." }
        }
        return nil
    }
    func forecast(_ today: Int, lead: Int) -> Forecast {
        let records = (readings ?? []).filter{$0.day <= today}.sorted{$0.day < $1.day}
        let last = records.last
        let start = last?.day ?? opened
        let stock = (last.flatMap{amount($0.kg)} ?? weight) * 1000
        let prev = records.dropLast().last
        let elapsed = Double(start) - Double(prev?.day ?? opened)
        let used = (prev.flatMap{amount($0.kg)} ?? weight) * 1000 - stock
        let measured = elapsed > 0 && used > 0
        let rate = measured ? used / elapsed : planned
        let left = max(0, stock - max(0,Double(today)-Double(start)) * rate)
        let duration = rate > 0 ? stock / rate : 0
        let full = Int(min(1e13, floor(duration + 1e-9)))
        let empty = start + full
        return Forecast(grams:left, rate:rate, measured:measured, days:max(0,empty-today), order:empty-lead, level:min(1,left/max(1,weight*1000)))
    }
}
struct Forecast {
    let grams, rate: Double
    let measured: Bool
    let days, order: Int
    let level: Double
    enum Urgency { case normal, soon, due }
    func urgency(on day:Int) -> Urgency {
        if day >= order { return .due }
        return order - day <= 3 ? .soon : .normal
    }
    var caption: String {
        if grams <= 0 { return "Empty" }
        if days == 0 { return "<1 day" }
        if days > 999 { return "999+ days" }
        return days == 1 ? "1 day" : "\(days) days"
    }
}
struct Pantry: Codable {
    var current: Sack?
    var past = [Sack]()
    var delivery = "3"
    var remind = true
    var draft: Sack?
    var draftLead: String?
    var sent: String?
    var version: Int? = 1
    static func restore(_ raw: String) throws -> Pantry {
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        let p: Pantry
        if let saved = try? decoder.decode(Pantry.self,from:data) {
            p = saved
        } else {
            p = Pantry(current:try decoder.decode(Sack.self,from:data))
        }
        let bags = p.past + [p.current].compactMap{$0}
        guard (p.version ?? 0) <= 1, validLead(p.delivery) != nil,
              Set(bags.map(\.id)).count == bags.count,
              bags.allSatisfy({$0.problem(2932896) == nil}),
              (bags + [p.draft].compactMap{$0}).allSatisfy({ bag in
                  let readings = bag.readings ?? []
                  return (-25567...2932896).contains(bag.opened) &&
                      readings.allSatisfy{(-25567...2932896).contains($0.day)} &&
                      Set(readings.map(\.id)).count == readings.count &&
                      Set(bag.pets.map(\.id)).count == bag.pets.count
              })
        else { throw CocoaError(.coderReadCorrupt) }
        return p
    }
    static func validLead(_ s:String) -> Int? {
        guard let n = Int(s), (0...3650).contains(n) else { return nil }
        return n
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    mutating func commit(_ bag:Sack) {
        if let i = past.firstIndex(where:{$0.id == bag.id}) { past[i] = bag }
        else {
            if let old = current, old.id != bag.id { past.insert(old,at:0) }
            current = bag
        }
        draft = nil
        delivery = String(Int(draftLead ?? delivery) ?? 3)
        draftLead = nil
    }
    static func sample(_ day:Int) -> Pantry {
        var b = Sack(opened:day-12,kg:"12",price:"54",pets:[Pet(name:"Scout",grams:"260"),Pet(name:"Fern",grams:"210")],readings:[Reading(day:day-2,kg:"7")])
        let active = b
        b.id = UUID()
        b.opened -= 21
        b.price = "60"
        b.readings = []
        return Pantry(current:active,past:[b])
    }
}

// A persisted token means DockMagic already accepted this reminder.
// Reopening the widget must not cancel and reissue it.
enum ReminderPlan: Equatable {
    case idle(String)
    case cancel(String)
    case schedule(String, Date)
    case notify(String)
}

extension Pantry {
    func reminderPlan(today: Int, now: Date) -> ReminderPlan {
        func inactive(_ message: String) -> ReminderPlan {
            sent == nil ? .idle(message) : .cancel(message)
        }
        guard remind, let bag = current else { return inactive("Off") }
        guard let lead = Self.validLead(delivery) else { return inactive("Check delivery days") }
        let order = bag.forecast(today, lead:lead).order
        let token = "\(bag.id)-\(order)"
        let waiting = "Waiting for 30-day window"
        guard order <= today + 30 else { return inactive(waiting) }
        guard let due = Day.morning(order) else { return inactive("Check date") }
        let seconds = due.timeIntervalSince(now)
        if sent == token { return .idle(seconds <= 0 ? "Reminder sent" : "Scheduled · 9 AM") }
        if seconds > 30 * 86400 { return inactive(waiting) }
        return seconds <= 1 ? .notify(token) : .schedule(token,due)
    }
}

@MainActor final class Store: ObservableObject {
    static let shared = Store()
    @Published var book = Pantry()
    @Published var today = Day.today
    @Published var state = "Loading"
    @Published var warning = ""
    @Published var reminder = ""
    @Published var dip = 0
    private var busy = false
    private var dirty = false
    private var reconcile = false
    private var loading = false
    struct Services {
        var read: () async throws -> String? = { try await DM.storageGet("kibble-runway") }
        var write: (String) async throws -> Void = { try await DM.storageSet("kibble-runway",$0) }
        var cancel: () async throws -> Void = { try await DM.cancelNotification(id:"kibble-order") }
        var notify: (String) async throws -> Void = { try await DM.notify(title:"Kibble Runway",body:$0,sound:true) }
        var schedule: (String,Date) async throws -> Void = { try await DM.scheduleNotification(id:"kibble-order",title:"Kibble Runway",body:$0,at:$1) }
    }
    private let services: Services
    private(set) var pending: Task<Void,Never>?
    private var listener: AnyCancellable?
    init(services:Services = Services()) {
        self.services = services
        listener = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink { [weak self] _ in self?.roll() }
    }
    func roll() {
        guard today != Day.today else { return }
        today = Day.today
        if state.isEmpty { refreshReminder() }
    }
    func load() async {
        guard !loading, !state.isEmpty else { roll(); return }
        loading = true
        defer { loading = false }
        do {
            let raw = try await services.read()
            if let raw {
                let restored = try await Task.detached(priority:.utility) {
                    try Pantry.restore(raw)
                }.value
                book = restored
            }
            today = Day.today
            state = ""
            refreshReminder()
        } catch { state = "Retry" }
    }

    // Startup and midnight are reads. Only edits and changed receipts need writes.
    private func refreshReminder() {
        reconcile = true
        drain()
    }

    func save(_ schedule:Bool = false) {
        dirty = true
        reconcile = reconcile || schedule
        drain()
    }

    private func drain() {
        guard !busy else { return }
        busy = true
        pending = Task {
            defer { busy = false; pending = nil }
            while dirty || reconcile {
                if dirty {
                    dirty = false
                    let snapshot = book
                    do {
                        let encoded = try await Task.detached(priority:.utility) {
                            try snapshot.encode()
                        }.value
                        try await services.write(encoded)
                        warning = ""
                    } catch {
                        warning = "Changes unsaved. Check storage and retry."
                        if dirty { continue }
                        reconcile = false
                        return
                    }
                    continue
                }
                reconcile = false
                await update(book)
            }
        }
    }

    private func update(_ snapshot:Pantry) async {
        let plan = snapshot.reminderPlan(today:today,now:Date())
        if case .idle(let message) = plan {
            if reminder != message { reminder = message }
            return
        }
        do {
            if snapshot.sent != nil {
                try await services.cancel()
                book.sent = nil
                dirty = true
                if reconcile { return }
            }
            let body = "Order the next bag today. Allow \(snapshot.delivery) delivery days."
            switch plan {
            case .idle(let message), .cancel(let message):
                reminder = message
            case .notify(let token):
                try await services.notify(body)
                book.sent = token
                dirty = true
                reminder = "Reminder sent"
            case .schedule(let token,let date):
                try await services.schedule(body,date)
                book.sent = token
                dirty = true
                reminder = "Scheduled · 9 AM"
            }
        } catch { reminder = "Off · check notifications" }
    }
}
