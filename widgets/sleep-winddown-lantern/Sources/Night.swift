import SwiftUI
import DockMagicKit

struct Night: Codable {
    var bed = 1380
    var steps = ["Close laptop","Brush teeth","Read"]
    var alert = true
    var day = ""
    var done = Set<Int>()
    var wins = Set<String>()
    var reminder: Int { (bed + 1380) % 1440 }
    static func clock(_ m: Int) -> String {
        String(format:"%d:%02d %@", (m/60+11)%12+1,m%60,m<720 ? "AM":"PM")
    }
    static func key(_ date: Date, _ cal: Calendar) -> String {
        let p = cal.dateComponents([.year,.month,.day], from:date)
        return String(format:"%04d-%02d-%02d",p.year!,p.month!,p.day!)
    }
    func target(_ now: Date, _ cal: Calendar = .current) -> Date {
        let start = now.addingTimeInterval(-10800)
        return cal.nextDate(after:start,matching:DateComponents(hour:bed/60,minute:bed%60,second:0),matchingPolicy:.nextTimePreservingSmallerComponents) ?? now
    }
    func week(_ date: Date, _ cal: Calendar = .current) -> [String] {
        let first = cal.date(byAdding:.day,value: -((cal.component(.weekday,from:date)+5)%7),to:date)!
        return (0..<7).map { Self.key(cal.date(byAdding:.day,value:$0,to:first)!,cal) }
    }
    var active: [Int] { steps.indices.filter { !steps[$0].trimmingCharacters(in:.whitespacesAndNewlines).isEmpty } }
    mutating func toggle(_ i:Int, at now:Date, cal:Calendar = .current) {
        let deadline = target(now,cal)
        let k = Self.key(deadline,cal)
        guard active.contains(i) else { return }
        if day != k { day = k; done = [] }
        if !done.insert(i).inserted { done.remove(i); wins.remove(k) }
        else if active.allSatisfy(done.contains) && now < deadline.addingTimeInterval(60) {
            wins.insert(k)
            wins = Set(wins.sorted().suffix(365))
        }
    }
    static func decode(_ s:String) throws -> Night {
        let n = try JSONDecoder().decode(Night.self,from:Data(s.utf8))
        guard (0..<1440).contains(n.bed), n.steps.count <= 5 else { throw CocoaError(.coderReadCorrupt) }
        return n
    }
}

@MainActor final class Journal: ObservableObject {
    static let shared = Journal()
    @Published var night = Night()
    @Published var ready = false
    @Published var error = ""
    @Published var alertError = ""
    private var loading = false
    private var pending: Task<Void,Never>?
    func load() async {
        guard !loading && !ready else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("windDown") { night = try Night.decode(raw) }
            ready = true
            error = ""
            save(schedule:true)
        } catch { self.error = "Couldn’t load your routine" }
    }
    func save(schedule:Bool = false) {
        let before = pending
        pending = Task {
            await before?.value
            do {
                let data = try JSONEncoder().encode(night)
                try await DM.storageSet("windDown",String(decoding:data,as:UTF8.self))
                error = ""
            } catch { self.error = "Changes aren’t saved" }
            guard schedule else { return }
            do {
                if night.alert {
                    let m = night.reminder
                    try await DM.scheduleDailyNotification(id:"wind-down-hour",title:"Wind Down",body:"An hour until bed. Take a quiet moment to start your routine.",hour:m/60,minute:m%60)
                } else { try await DM.cancelNotification(id:"wind-down-hour") }
                alertError = ""
            } catch { alertError = night.alert ? "Reminders off · Check notifications" : "Couldn’t confirm cancellation." }
        }
    }
}
