import SwiftUI
import DockMagicKit

struct Moment: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var minute = 900
}

struct Plan: Codable, Equatable {
    var wake = 420, stop = 1380, start = 540, finish = 1020, lunch = 750, resume = 810
    var moments = [Moment]()
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ string: String) -> Plan? {
        guard let p = try? JSONDecoder().decode(Self.self, from: Data(string.utf8)),
              ([p.wake,p.stop,p.start,p.finish,p.lunch,p.resume] + p.moments.map(\.minute)).allSatisfy({ (0..<1440).contains($0) }),
              Set(p.moments.map(\.id)).count == p.moments.count else { return nil }
        return p
    }
    static let sample = Plan(moments: [Moment(name:"Walk",minute:960), Moment(name:"Dinner",minute:1140)])
}

func clock(_ m: Int) -> String { String(format:"%02d:%02d",m/60,m%60) }
func duration(_ m: Int) -> String {
    if m < 60 { return "\(m)m" }
    return "\(m/60)h" + (m%60 == 0 ? "" : " \(m%60)m")
}

struct Day {
    var night = false
    var fraction = 0.0
    var left = 0, work = 0, free = 0, untilWake = 0
    var marks = [(String,Int,Double)]()
    var invalid = false

    init(_ p: Plan, now: Date, calendar cal: Calendar = .current) {
        // Resolve each wall time on its own calendar day, including DST changes.
        func date(_ m: Int, _ offset: Int) -> Date {
            let base = cal.date(byAdding:.day,value:offset,to:cal.startOfDay(for:now))!
            return cal.date(bySettingHour:m/60,minute:m%60,second:0,of:base) ?? base
        }
        let index = now < date(p.wake,0) ? -1 : 0
        func end(_ i: Int) -> Date { date(p.stop,i + (p.stop < p.wake ? 1 : 0)) }
        let previous = end(index)
        night = now >= previous
        let i = index + (night ? 1 : 0)
        let wake = date(p.wake,i), stop = end(i)
        guard p.wake != p.stop, stop > wake else { invalid = true; return }
        let begin = max(now,wake)
        untilWake = max(0,Int(ceil(wake.timeIntervalSince(now)/60)))
        fraction = night ? now.timeIntervalSince(previous)/max(1,wake.timeIntervalSince(previous)) : now.timeIntervalSince(wake)/stop.timeIntervalSince(wake)
        left = Int(ceil(stop.timeIntervalSince(begin)/60))
        func overlap(_ a: Date,_ b: Date) -> Double {
            max(0,min(stop,b).timeIntervalSince(max(begin,a)))
        }
        var seconds = 0.0
        if p.start != p.finish {
            for j in (i-1)...(i+1) {
                let a = date(p.start,j), b = date(p.finish,j + (p.finish < p.start ? 1 : 0))
                seconds += overlap(a,b)
                if p.lunch != p.resume {
                    for k in (j-1)...(j+1) {
                        let l = date(p.lunch,k), r = date(p.resume,k + (p.resume < p.lunch ? 1 : 0))
                        seconds -= overlap(max(a,l),min(b,r))
                    }
                }
            }
        }
        work = min(left,max(0,Int(ceil(seconds/60))))
        free = left-work
        var items = p.moments.map { ($0.name.trimmingCharacters(in:.whitespacesAndNewlines),$0.minute) }
        if p.lunch != p.resume { items.append(("Lunch",p.lunch)) }
        for (name,m) in items where !name.isEmpty {
            let t = date(m,i + (m < p.wake ? 1 : 0))
            if t >= wake && t < stop { marks.append((name,m,t.timeIntervalSince(wake)/stop.timeIntervalSince(wake))) }
        }
        marks.sort { $0.2 < $1.2 }
    }

    static func show(_ p: Plan,_ now: Date,_ preview: Bool,_ example: String?) -> Day {
        guard preview else { return Day(p,now:now) }
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = TimeZone(secondsFromGMT:0)!
        let m = ["Morning":485,"Evening":1325,"Night":120][example ?? ""] ?? 838
        return Day(p,now:Date(timeIntervalSince1970:Double(m*60)),calendar:cal)
    }
}

@MainActor final class SunStore: ObservableObject {
    static let shared = SunStore()
    @Published var plan = Plan() { didSet { save() } }
    @Published var ready = false
    @Published var error = ""
    private var pending: Task<Void,Never>?
    private let key = "waking-sun.plan"
    private init() { load() }
    func load() {
        Task {
            do {
                if let raw = try await DM.storageGet(key) {
                    guard let p = Plan.read(raw) else { error = "Saved schedule is unreadable."; return }
                    plan = p
                }
                error = ""
                ready = true
            } catch { self.error = "Could not load schedule." }
        }
    }
    func save() {
        guard ready else { return }
        let snapshot = plan, last = pending
        pending = Task {
            await last?.value
            do {
                let value = try snapshot.encoded()
                try await DM.storageSet(key,value)
                error = ""
            }
            catch { self.error = "Changes are not saved." }
        }
    }
}
