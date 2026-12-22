import Foundation
import Combine
import DockMagicKit

struct Mark: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var minute: Int
}
struct Hours: Codable {
    var wake: Int
    var bed: Int
}
struct Plan: Codable {
    var weekdays = Hours(wake:420,bed:1380)
    var weekend = Hours(wake:540,bed:1410)
    var marks = [Mark]()
    static func read(_ string:String?) throws -> Plan {
        guard let string else { return Plan() }
        let p = try JSONDecoder().decode(Plan.self,from:Data(string.utf8))
        let times = [p.weekdays.wake,p.weekdays.bed,p.weekend.wake,p.weekend.bed] + p.marks.map(\.minute)
        guard times.allSatisfy({ (0..<1440).contains($0) }), p.marks.count <= 4,
              Set(p.marks.map(\.id)).count == p.marks.count else { throw CocoaError(.coderReadCorrupt) }
        return p
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func sample(_ empty:Bool,_ full:Bool) -> Plan {
        empty ? Plan() : Plan(marks:[Mark(name:"Lunch",minute:750),Mark(name:"School run",minute:930),Mark(name:"Dinner",minute:1140)] + (full ? [Mark(name:"Read before bed",minute:1310)] : []))
    }
}

struct Burn {
    let now, start, end:Date
    let hours:Hours
    let cal:Calendar
    let weekend:Bool
    var lit:Bool { now >= start && now < end }
    var left:Double { lit ? end.timeIntervalSince(now)/end.timeIntervalSince(start) : 0 }
    var percent:String { "\(Int(ceil(left*100)))%" }
    static func time(_ m:Int,on date:Date,_ cal:Calendar) -> Date {
        cal.date(bySettingHour:m/60,minute:m%60,second:0,of:date) ?? date
    }
    init(_ plan:Plan,_ date:Date,_ cal:Calendar = .current) {
        self.cal = cal
        now = date
        func window(_ offset:Int) -> (Date,Date,Hours,Bool) {
            let day = cal.date(byAdding:.day,value:offset,to:cal.startOfDay(for:date))!
            let weekend = [1,7].contains(cal.component(.weekday,from:day))
            let h = weekend ? plan.weekend : plan.weekdays
            let start = Self.time(h.wake,on:day,cal)
            let next = cal.date(byAdding:.day,value:1,to:day)!
            let bed = Self.time(h.bed,on:h.bed <= h.wake ? next : day,cal)
            return (start,bed,h,weekend)
        }
        let today = window(0)
        let previous = window(-1)
        let current = date >= today.0 ? today : previous
        let upcoming = date >= today.0 ? window(1) : today
        (start,end,hours,weekend) = date < current.1 ? current : upcoming
    }
    func mark(_ m:Int) -> Date? {
        let day = m < hours.wake ? cal.date(byAdding:.day,value:1,to:start)! : start
        let d = Self.time(m,on:day,cal)
        return d >= start && d < end ? d : nil
    }
    func remaining(_ d:Date) -> String {
        let minutes = Int(ceil(d.timeIntervalSince(now)/60))
        if minutes <= 0 { return minutes == 0 ? "Now" : "Passed" }
        return minutes < 60 ? "\(minutes) min" : "\(minutes/60) hr \(minutes%60) min"
    }
    static func preview(_ night:Bool) -> Date {
        time(night ? 60 : 675,on:Date(timeIntervalSince1970:1797984000),.current)
    }
}

final class Store:ObservableObject {
    static let shared = Store()
    @Published var ready = false
    @Published var failed = false
    @Published var plan = Plan() { didSet { if ready { save() } } }
    private var pending:Task<Void,Never>?
    init() { Task { await load() } }
    @MainActor func load() async {
        do {
            plan = try Plan.read(try await DM.storageGet("day-plan"))
            ready = true
            failed = false
        } catch { failed = true }
    }
    func save() {
        let prior = pending, snapshot = plan
        pending = Task { @MainActor in
            await prior?.value
            do { try await DM.storageSet("day-plan",snapshot.encoded()); failed = false }
            catch { failed = true }
        }
    }
}
