import SwiftUI
import DockMagicKit
import Combine

enum School {
    static var cal: Calendar { Calendar(identifier: .gregorian) }
    static func target(_ now: Date) -> Date {
        let c = cal
        var day = c.startOfDay(for: now)
        if c.component(.hour, from: now) >= 15 {
            day = c.date(byAdding: .day, value: 1, to: day) ?? day
        }
        for _ in 0..<2 where [1,7].contains(c.component(.weekday, from: day)) {
            day = c.date(byAdding: .day, value: 1, to: day) ?? day
        }
        return day
    }
    static func key(_ date: Date) -> String {
        let c = cal
        return "\(c.component(.year, from: date))-\(c.component(.month, from: date))-\(c.component(.day, from: date))"
    }
    static func valid(_ s: String) -> Bool {
        !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && s.utf8.count <= 512
    }
    static func time(_ n: Int) -> String {
        let m = min(1439,max(900,n))
        return String(format:"%d:%02d pm",m/60-12,m%60)
    }
}
struct Gear: Identifiable, Codable {
    var id = UUID()
    var name = ""
    var days = Set(2...6)
    var once: String?
    var tick: String?
    func due(_ date: Date) -> Bool {
        if let once { return once == School.key(date) }
        return days.contains(School.cal.component(.weekday,from:date))
    }
}
struct Bag: Identifiable, Codable {
    var id = UUID()
    var name: String
    var items = [Gear]()
    func due(_ d: Date) -> [Gear] { items.filter { $0.due(d) } }
    func left(_ d: Date) -> Int { due(d).filter { $0.tick != School.key(d) }.count }
}
struct Draft: Codable {
    var child: UUID?
    var name = ""
    var item = Gear()
    var dated = false
    var date = School.target(Date())
    var valid: Bool {
        School.valid(name) && School.valid(item.name) && (dated ?
            (2...6).contains(School.cal.component(.weekday,from:date)) : !item.days.isEmpty)
    }
}
struct Plan: Codable {
    var bags = [Bag]()
    var draft: Draft?
    var reminder: Int?
    var version: Int? = 1
    func left(_ d: Date) -> Int { bags.reduce(0){ $0 + $1.left(d) } }
    mutating func commit() {
        guard let x = draft, x.valid else { return }
        var item = x.item
        item.once = x.dated ? School.key(x.date) : nil
        if let child = x.child {
            guard let i = bags.firstIndex(where: {$0.id == child}) else { return }
            bags[i].name = x.name
            if let j = bags[i].items.firstIndex(where: {$0.id == item.id}) {
                bags[i].items[j] = item
            } else { bags[i].items.append(item) }
        } else { bags.append(Bag(name:x.name,items:[item])) }
        draft = nil
    }
    enum Issue: Error { case invalid }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 450000 else { throw Issue.invalid }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw: String) throws -> Plan {
        var p = try JSONDecoder().decode(Plan.self,from:Data(raw.utf8))
        guard (p.version ?? 1) == 1, Set(p.bags.map(\.id)).count == p.bags.count,
              p.bags.allSatisfy({ Set($0.items.map(\.id)).count == $0.items.count }),
              (900...1439).contains(p.reminder ?? 900),
              abs(p.draft?.date.timeIntervalSince1970 ?? 0) < 253402300800 else { throw Issue.invalid }
        p.version = 1
        return p
    }
    static func example(_ d: Date, packed: Bool) -> Plan {
        let tick = packed ? School.key(d) : nil
        return Plan(bags:[
            Bag(name:"Rowan",items:[Gear(name:"PE kit",tick:tick),Gear(name:"Water bottle",tick:School.key(d)),Gear(name:"Trip form",once:School.key(d),tick:tick)]),
            Bag(name:"Pip",items:[Gear(name:"Library book",tick:School.key(d)),Gear(name:"Lunch box",tick:School.key(d))])])
    }
}

final class Store: ObservableObject {
    static let shared = Store()
    @Published var plan = Plan()
    @Published var phase = "Loading"
    @Published var warning = ""
    @Published var busy = false
    private var writing = false
    private var pending: String?
    private var reading = false
    @MainActor func load() async {
        guard !reading, !phase.isEmpty else { return }
        reading = true
        defer { reading = false }
        do {
            if let raw = try await DM.storageGet("bags") { plan = try Plan.read(raw) }
            phase = ""
        } catch { phase = "Retry" }
    }
    @MainActor func change(_ edit: (inout Plan)->Void) {
        var p = plan
        edit(&p)
        guard let raw = try? p.encoded() else { warning = "Storage full. Shorten the entry or remove an item."; return }
        plan = p
        pending = raw
        warning = ""
        if !writing { writing = true; Task { await flush() } }
    }
    @MainActor private func flush() async {
        while let raw = pending {
            pending = nil
            do { try await DM.storageSet("bags",raw); warning = "" }
            catch { if pending == nil { warning = "Changes unsaved. Click to retry." } }
        }
        writing = false
    }
    @MainActor func remind(_ minute: Int?) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if let m = minute {
                guard (900...1439).contains(m) else { return }
                try await DM.scheduleDailyNotification(id:"bag-evening",title:"Bag Check",body:"Check the bags for the next school day.",hour:m/60,minute:m%60)
            } else { try await DM.cancelNotification(id:"bag-evening") }
            change { $0.reminder = minute }
        } catch { warning = "Reminder unchanged. Check notification access." }
    }
}
