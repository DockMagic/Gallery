import Foundation
import Combine
import DockMagicKit

func clock(_ d: Date) -> String {
    let parts = Calendar.current.dateComponents([.hour,.minute], from:d)
    return String(format:"%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
}
func clean(_ raw:String) -> String {
    String(raw.unicodeScalars.prefix(60).filter { !CharacterSet.controlCharacters.contains($0) }.map(String.init).joined().split(whereSeparator: { $0.isWhitespace }).joined(separator:" ").prefix(14))
}
struct Serving: Codable {
    var pet:String
    var start:Date
    var who:String?
    var at:Date?
    var treats:Int = 0
}
struct Kitchen: Codable {
    var pets:[String] = []
    var people:[String] = []
    var times:[Int] = []
    var log:[Serving] = []
    var selected:String?
    var petDraft:String?
    var personDraft:String?
    var reminders:Bool?
    var alerted:Date?
    var trackedFrom:Date?
    var version:Int?
    var timeDraft:Int?
    var feeder:String? { people.first { $0 == selected } ?? people.first }
    static func decode(_ string:String) throws -> Kitchen {
        var k = try JSONDecoder().decode(Kitchen.self,from:Data(string.utf8))
        guard (k.version ?? 0) <= 1, k.times.allSatisfy({ (0..<1440).contains($0) }),
              Set(k.times).count == k.times.count,
              [k.pets,k.people].allSatisfy({ a in Set(a).count == a.count && a.allSatisfy { !$0.isEmpty && clean($0) == $0 } }),
              k.log.allSatisfy({ abs($0.start.timeIntervalSince1970)<1e11 && abs($0.at?.timeIntervalSince1970 ?? 0)<1e11 && ($0.at == nil) == ($0.who == nil) })
        else { throw CocoaError(.coderReadCorrupt) }
        k.times.sort()
        for i in k.log.indices { k.log[i].treats = min(999,max(0,k.log[i].treats)) }
        return k
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    mutating func add(_ raw:String, pet:Bool, now:Date) -> Bool {
        let name = clean(raw)
        let list = pet ? pets : people
        guard !name.isEmpty, list.count < 12, !list.contains(where:{$0.lowercased()==name.lowercased()}) else { return false }
        if pet {
            pets.append(name)
            petDraft = nil
        } else { people.append(name); personDraft = nil }
        return true
    }
    mutating func schedule(_ minute:Int) -> Bool {
        guard (0..<1440).contains(minute), !times.contains(minute), times.count < 6 else { return false }
        times.append(minute)
        times.sort()
        return true
    }
    func slots(_ day:Date) -> [Date] {
        let cal = Calendar.current
        return times.compactMap { cal.date(bySettingHour:$0/60,minute:$0%60,second:0,of:day) }
    }
    func start(_ now:Date) -> Date? {
        if let today = slots(now).last(where:{$0 <= now}) { return today }
        return Calendar.current.date(byAdding:.day,value:-1,to:now).flatMap { slots($0).last }
    }
    func nextWake(_ now:Date) -> Date? {
        let cal = Calendar.current
        guard let midnight = cal.dateInterval(of:.day,for:now)?.end else { return nil }
        let next = slots(now).filter { $0 > now }.min() ?? midnight
        guard reminders == true, let current = start(now),
              pets.contains(where:{ serving($0,current).at == nil }) else { return next }
        let deadline = current.addingTimeInterval(1800)
        return deadline > now ? min(deadline,next) : next
    }
    func serving(_ pet:String,_ slot:Date) -> Serving {
        log.last { $0.pet == pet && $0.start == slot } ?? Serving(pet:pet,start:slot)
    }
    mutating func change(_ pet:String,_ slot:Date,delta:Int? = nil,undo:Bool = false,now:Date) {
        var item = serving(pet,slot)
        if let delta {
            item.treats = min(999,max(0,item.treats + min(1,max(-1,delta))))
        } else if undo { item.at = nil; item.who = nil }
        else {
            guard let feeder, item.at == nil, pets.contains(pet), start(now) == slot else { return }
            item.at = now
            item.who = feeder
        }
        log.removeAll { $0.pet == pet && $0.start == slot }
        if item.at != nil || item.treats > 0 || slot < (start(now) ?? now) { log.append(item) }
    }
    func late(_ date:Date) -> Bool {
        guard reminders == true, let slot = start(date), date.timeIntervalSince(slot) >= 1800 else { return false }
        return pets.contains { serving($0,slot).at == nil }
    }
    static let exampleDate = Calendar.current.date(from:DateComponents(year:2026,month:5,day:29,hour:8,minute:12)) ?? Date(timeIntervalSince1970:1780000000)
    static var sample:Kitchen {
        let now = exampleDate
        let h = Calendar.current.component(.hour,from:now)
        var k = Kitchen(pets:["Maple","Pip"],people:["Sam","Alex"],times:[h*60,(h+12)%24*60].sorted())
        let days = k.weekDays(now)
        k.trackedFrom = days.first
        for (i,day) in days.dropLast().enumerated() {
            for (j,time) in k.slots(day).enumerated() {
                for pet in k.pets {
                    if pet == "Pip" && i == 2 && j == 1 { continue }
                    let fed = time.addingTimeInterval(Double(240+i*60))
                    k.selected = j == 0 ? "Sam" : "Alex"
                    k.change(pet,time,now:fed)
                    if i % 2 == j && pet == "Pip" { k.change(pet,time,delta:1,now:fed) }
                }
            }
        }
        k.selected = "Sam"
        if let slot = k.start(now) {
            k.change("Maple",slot,now:now)
            k.change("Maple",slot,delta:1,now:now)
        }
        return k
    }
}

@MainActor final class Pantry: ObservableObject {
    static let shared = Pantry()
    @Published var data = Kitchen()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var denied = false
    private var writing = false
    private var dirty = false
    private let key = "fed-kitchen"
    init() { Task { await load() } }
    func load() async {
        failed = false
        do {
            if let raw = try await DM.storageGet(key) { data = try Kitchen.decode(raw) }
            ready = true
            if data.trackedFrom == nil && !data.times.isEmpty { edit { $0.beginTracking(Date()) } }
        } catch { failed = true }
    }
    func edit(_ update:(inout Kitchen)->Void) {
        guard ready else { return }
        var next = data
        update(&next)
        if next.times != data.times || next.pets != data.pets || next.people.isEmpty != data.people.isEmpty {
            var previous = data
            previous.archive(Date())
            next.log = previous.log
            next.beginTracking(Date())
        }
        data = next
        data.version = 1
        if let cutoff = Calendar.current.date(byAdding:.day,value:-8,to:Date()) {
            data.log.removeAll { $0.start < cutoff }
        }
        save()
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do { try await DM.storageSet(key,data.encoded()); unsaved = false }
                catch { unsaved = true }
            }
        }
    }
    func check() {
        let now = Date()
        guard ready, data.late(now), let slot = data.start(now), data.alerted != slot else { return }
        edit { $0.alerted = slot }
        Task {
            do {
                try await DM.notify(title:"Fed Already",body:"The \(clock(slot)) meal still has an empty bowl.",sound:true)
                denied = false
            } catch { denied = true }
        }
    }
}
