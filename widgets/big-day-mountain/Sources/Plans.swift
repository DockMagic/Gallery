import DockMagicKit
import SwiftUI
import Combine

var local: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    return cal
}
struct Day: Codable, Equatable, Comparable {
    var year, month, day: Int
    init(_ date: Date = Date()) {
        let parts = local.dateComponents([.year,.month,.day], from: date)
        year = parts.year!
        month = parts.month!
        day = parts.day!
    }
    func at(_ hour: Int) -> Date {
        local.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }
    func plus(_ n: Int) -> Day { Day(local.date(byAdding: .day,value:n,to:at(12))!) }
    func until(_ end: Day) -> Int { local.dateComponents([.day],from:at(12),to:end.at(12)).day ?? 0 }
    static func <(a: Day,b: Day) -> Bool { (a.year,a.month,a.day) < (b.year,b.month,b.day) }
    var label: String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:at(12))
    }
}
func clean(_ s:String) -> String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
struct Camp: Codable, Identifiable {
    var id = UUID()
    var text:String
    var done = false
}
struct Peak: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var start = Day()
    var end = Day().plus(30)
    var hue = 0
    var camps:[Camp] = []
    var draft = ""
    func height(_ today:Day) -> Double {
        if today >= end { return 1 }
        return min(1,max(0,Double(start.until(today))/Double(max(1,start.until(end)))))
    }
    func status(_ today:Day) -> String {
        let n = today.until(end)
        if n == 0 { return "Today" }
        return "\(abs(n)) \(abs(n)==1 ? "day":"days") \(n<0 ? "ago":"left")"
    }
    mutating func addCamp() {
        guard !clean(draft).isEmpty, camps.count < 8 else { return }
        camps.append(Camp(text:clean(draft)))
        draft = ""
    }
}
struct Alert: Codable, Equatable {
    var date:Date
    var title:String
    var body:String
}
struct Plans: Codable {
    var peaks:[Peak] = []
    var editor:Peak?
    var reminders = true
    var scheduled:[String:Alert] = [:]
    func range(_ today:Day) -> [Peak] {
        peaks.filter{$0.end >= today}.sorted{$0.end < $1.end} + peaks.filter{$0.end < today}.sorted{$0.end > $1.end}
    }
    func alerts(_ now:Date) -> [String:Alert] {
        var result:[String:Alert] = [:]
        if reminders {
            for p in peaks {
                for n in [7,1] {
                    let date = p.end.plus(-n).at(9)
                    if date > now && date.timeIntervalSince(now) < 30*86400 {
                        result["summit-\(p.id)-\(n)"] = Alert(date:date,title:p.name,body:n==7 ? "One week to go. Check your prep list." : "Tomorrow is the big day!")
                    }
                }
            }
        }
        return result
    }
    static func sample(_ state:PreviewState, _ example:String?) -> Plans {
        if state == .empty || state == .loading { return Plans() }
        let day = Day()
        var plan = Plans(peaks:[
            Peak(name:"Trail race",start:day.plus(-22),end:day.plus(example=="Summit" ? 0:8),hue:0,camps:[Camp(text:"Collect race number",done:true),Camp(text:"Pack water bottle"),Camp(text:"Charge watch")]),
            Peak(name:"Coast trip",start:day.plus(-15),end:day.plus(23),hue:1),
            Peak(name:"Opening night",start:day.plus(-9),end:day.plus(42),hue:2)])
        if example=="Editor" { plan.editor = Peak() }
        return plan
    }
}
@MainActor final class Store:ObservableObject {
    static let shared = Store()
    @Published var plan = Plans() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var error = ""
    @Published var warning = ""
    private var loading = false
    private var saving = false
    private var dirty = false
    private var syncing = false
    private var again = false
    private let key = "summit.plans.v1"
    func load() async {
        guard !ready,!loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) {
                plan = try JSONDecoder().decode(Plans.self,from:Data(raw.utf8))
            }
            ready = true
            error = ""
            sync()
        } catch { self.error = "Could not load events." }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(plan)
                    try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                    error = ""
                } catch { self.error = "Changes haven’t been saved." }
            }
        }
    }
    func sync() {
        guard ready else { return }
        again = true
        guard !syncing else { return }
        syncing = true
        Task {
            defer { syncing = false }
            while again {
                again = false
                warning = ""
                let now = Date()
                let wanted = plan.alerts(now)
                do {
                    for (id,a) in plan.scheduled where wanted[id] != a {
                        if a.date > now { try await DM.cancelNotification(id:id) }
                        plan.scheduled[id] = nil
                    }
                    for (id,a) in wanted.sorted(by:{$0.value.date < $1.value.date}) where plan.scheduled[id] != a {
                        try await DM.scheduleNotification(id:id,title:a.title,body:a.body,at:a.date)
                        plan.scheduled[id] = a
                    }
                } catch DMError.permissionDenied { warning = "Reminders off. Allow notifications." }
                catch { warning = "Some reminder changes failed." }
            }
        }
    }
}
