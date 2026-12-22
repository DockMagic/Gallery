import Foundation
import Combine
import DockMagicKit

struct Hours: Codable {
    var names: [String] = []
    var selected = 0
    var draft = ""
    var goal = 20
    var days: [String:[String:Int]] = [:]
    var since: Date?
    var elapsed = 0
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }
    static func monday(_ d: Date) -> Date { cal.dateInterval(of: .weekOfYear, for:d)!.start }
    static func day(_ d: Date, _ n: Int) -> Date { cal.date(byAdding:.day,value:n,to:d)! }
    static func key(_ d: Date) -> String {
        let p = cal.dateComponents([.year,.month,.day],from:d)
        return String(format:"%04d-%02d-%02d",p.year!,p.month!,p.day!)
    }
    mutating func add() {
        let s = draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !s.isEmpty, since == nil else { return }
        if let i = names.firstIndex(where: { $0.caseInsensitiveCompare(s) == .orderedSame }) { selected = i }
        else { selected = names.count; names.append(s) }
        draft = ""
    }
    mutating func tick(_ now: Date) {
        guard var start = since else { return }
        let gap = now.timeIntervalSince(start)
        guard gap >= 0 && gap <= 45 else { since = nil; return }
        let end = start.addingTimeInterval(floor(gap))
        while start < end {
            let next = min(end, Self.day(Self.cal.startOfDay(for:start),1))
            let seconds = Int(next.timeIntervalSince(start).rounded())
            days[Self.key(start),default:[:]][String(selected),default:0] += seconds
            elapsed += seconds
            start = next
        }
        since = end
    }
    mutating func toggle(_ now: Date) {
        if since != nil { tick(now); since = nil }
        else if names.indices.contains(selected) {
            since = Date(timeIntervalSince1970:floor(now.timeIntervalSince1970))
            elapsed = 0
        }
    }
    func totals(_ date: Date, count: Int = 7) -> [Int] {
        var result = names.map { _ in 0 }
        for n in 0..<count {
            for (k,v) in days[Self.key(Self.day(date,n))] ?? [:] {
                if let i = Int(k), result.indices.contains(i) { result[i] += v }
            }
        }
        return result
    }
    func csv(_ week: Date) -> String {
        var out = "Week starting,Project,Seconds,Hours,Floors\r\n"
        let values = totals(week)
        for i in names.indices {
            var name = names[i].replacingOccurrences(of:"\"",with:"\"\"")
            if let ch = name.first, "=+-@".contains(ch) { name = "'" + name }
            let v = values[i]
            out += "\(Self.key(week)),\"\(name)\",\(v),\(String(format:"%.4f",Double(v)/3600)),\(v/1800)\r\n"
        }
        return out
    }
    static func sample(_ empty:Bool, _ running:Bool) -> Hours {
        if empty { return Hours() }
        var h = Hours(names:["Studio","Research","Writing","Sketchbook","Learning"],selected:1)
        h.days[key(.now)] = ["0":4800,"1":3300]
        let other = cal.component(.weekday,from:.now) == 2 ? 1 : -1
        h.days[key(day(.now,other))] = ["0":11700,"1":7500,"2":20100,"3":7200,"4":12900]
        if running { h.since = .now; h.elapsed = 1500 }
        return h
    }
}

@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var h = Hours()
    @Published var ready = false
    @Published var problem = ""
    private var action: AnyCancellable?
    private var writing = false
    private var pending = false
    private var checkpoint: Task<Void,Never>?
    private let key = "skyline-v1"
    init() {
        action = DM.tileActions.filter { $0.widget == "focus-skyline" && $0.action == "toggle" }
            .receive(on:RunLoop.main).sink { [weak self] _ in self?.toggle() }
        Task { await load() }
    }
    func load() async {
        do {
            if let raw = try await DM.storageGet(key) {
                h = try JSONDecoder().decode(Hours.self,from:Data(raw.utf8))
                
            }
            ready = true
            problem = ""
            if h.since != nil { h.tick(.now); save(); monitor() }
        } catch { problem = "Could not load history" }
    }
    func save() {
        pending = true
        guard ready, !writing else { return }
        writing = true
        Task {
            while pending {
                pending = false
                do {
                    let raw = String(decoding:try JSONEncoder().encode(h),as:UTF8.self)
                    try await DM.storageSet(key,raw)
                    problem = ""
                } catch { problem = "Changes not saved" }
            }
            writing = false
        }
    }
    func toggle() {
        guard ready else { return }
        if h.names.isEmpty { DM.openPopup("focus-skyline"); return }
        h.toggle(.now)
        save()
        monitor()
    }
    func monitor() {
        checkpoint?.cancel()
        guard h.since != nil else { return }
        checkpoint = Task {
            while h.since != nil {
                do { try await Task.sleep(for:.seconds(15)) } catch { return }
                h.tick(.now)
                save()
            }
        }
    }
}
