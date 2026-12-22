import SwiftUI
import DockMagicKit
import Combine

struct Thing: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var packed = false
}
var local: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    return cal
}
struct Trip: Codable, Identifiable, Equatable {
    static let templates = [
        ("Weekend","bed.double.fill","Wallet,Phone charger,Toothbrush,Underwear,Socks,Shirts,Sleepwear"),
        ("Work trip","briefcase.fill","ID,Wallet,Laptop,Laptop charger,Headphones,Phone charger,Work clothes,Shoes,Toiletries"),
        ("Beach","sun.max.fill","Sunscreen,Swimsuit,Towel,Sunglasses,Hat,Sandals,Water bottle,Change of clothes"),
        ("Blank list","pencil","")]
    var id = UUID()
    var title: String
    var items: [Thing]
    var draft = ""
    var day: DateComponents?
    var remind = true
    init(_ index: Int) {
        let t = Self.templates[index]
        title = t.0
        items = t.2.split(separator:",").map { Thing(name:String($0)) }
    }
    var left: Int { items.filter { !$0.packed }.count }
    var done: Bool { !items.isEmpty && left == 0 }
    var clean: String { draft.trimmingCharacters(in:.whitespacesAndNewlines) }
    mutating func add() {
        guard !clean.isEmpty else { return }
        items.append(Thing(name:clean))
        draft = ""
    }
    mutating func depart(_ date: Date, _ cal: Calendar = local) {
        day = cal.dateComponents([.year,.month,.day], from:date)
    }
    func date(_ cal: Calendar = local) -> Date? { day.flatMap { cal.date(from:$0) } }
    func countdown(_ now: Date, _ cal: Calendar = local) -> String {
        guard let d = date(cal) else { return "Set date" }
        let n = cal.dateComponents([.day], from:cal.startOfDay(for:now), to:d).day ?? 0
        if n < 0 { return "Past" }
        if n == 0 { return "Today" }
        return n == 1 ? "1 day" : "\(n) days"
    }
    func alarm(_ cal: Calendar = local) -> Date? {
        guard remind, let d = date(cal), let eve = cal.date(byAdding:.day,value:-1,to:d) else { return nil }
        return cal.date(bySettingHour:19,minute:0,second:0,of:eve)
    }
    func status(_ now: Date) -> String {
        guard let a = alarm() else { return "Reminder off" }
        if a <= now { return "Reminder time passed" }
        if a.timeIntervalSince(now) > 30*86400 { return "Pending · within 30 days" }
        return "7 PM the night before"
    }
}

@MainActor final class Trips: ObservableObject {
    static let shared = Trips()
    @Published var list = [Trip]() { didSet { save() } }
    @Published var ready = false
    @Published var issue = ""
    @Published var failures = Set<UUID>()
    private var queue: Task<Void,Never>?
    private var alarms = [UUID:Task<Void,Never>]()
    init() { load() }
    func load() {
        issue = ""
        Task {
            do {
                if let raw = try await DM.storageGet("trips") {
                    list = try JSONDecoder().decode([Trip].self,from:Data(raw.utf8))
                }
                ready = true
                refresh()
            } catch { issue = "Could not load lists" }
        }
    }
    func save() {
        guard ready else { return }
        let snapshot = list
        let last = queue
        queue = Task {
            await last?.value
            do {
                let data = try JSONEncoder().encode(snapshot)
                try await DM.storageSet("trips",String(decoding:data,as:UTF8.self))
                issue = ""
            } catch { issue = "Changes not saved" }
        }
    }
    private var scheduled = [UUID:Date]()
    func refreshPending() {
        for trip in list {
            if let a = trip.alarm(), a > Date(), a.timeIntervalSinceNow <= 30*86400, scheduled[trip.id] != a { schedule(trip) }
        }
    }
    func refresh() { for t in list where t.alarm() != nil { schedule(t) } }
    func schedule(_ trip: Trip, cancel: Bool = false) {
        let key = trip.id
        let last = alarms[key]
        alarms[key] = Task {
            last?.cancel()
            await last?.value
            try? await Task.sleep(for:.milliseconds(450))
            guard !Task.isCancelled else { return }
            let id = key.uuidString
            do {
                if !cancel, let a = trip.alarm(), a > Date(), a.timeIntervalSinceNow <= 30*86400 {
                    try await DM.scheduleNotification(id:id,title:"Pack List",body:"You leave tomorrow. Check your packing list tonight.",at:a)
                    scheduled[key] = a
                } else {
                    try await DM.cancelNotification(id:id)
                    scheduled[key] = nil
                }
                failures.remove(key)
            } catch { failures.insert(key) }
        }
    }
}

func sampleTrips(_ state: PreviewState?, _ example: String?) -> [Trip] {
    if state == .empty || state == .loading { return [] }
    var t = Trip(example == "Blank" ? 3 : 0)
    t.depart(local.date(byAdding:.day,value:3,to:Date())!)
    for i in t.items.indices { t.items[i].packed = i < 3 || example == "Packed" }
    return [t]
}
