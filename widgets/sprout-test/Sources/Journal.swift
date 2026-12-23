import Foundation
import Combine
import DockMagicKit

func whole(_ input:String, _ range:ClosedRange<Int>) -> Int? {
    let s = input.trimmingCharacters(in:.whitespacesAndNewlines)
    guard s.allSatisfy({$0.isASCII && $0.isNumber}), let n = Int(s), range.contains(n) else { return nil }
    return n
}
func decimal(_ n:Double) -> String {
    var s = String(format:"%.2f",n)
    while s.last == "0" { s.removeLast() }
    if s.last == "." { s.removeLast() }
    return s
}
struct Trial: Codable, Identifiable {
    var id = UUID()
    var name:String
    var tested:Int
    var due:Date
    var sprouts:Int?
    var finished:Date?
    static func make(_ name:String,_ count:String,_ days:String,now:Date = Date(),calendar:Calendar = .current) -> Trial? {
        let label = name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !label.isEmpty, label.utf8.count <= 512, let n = whole(count,1...999999999),
              let d = whole(days,1...36500), let date = calendar.date(byAdding:.day,value:d,to:calendar.startOfDay(for:now)) else {return nil}
        return Trial(name:label,tested:n,due:date)
    }
    func left(_ now:Date, _ cal:Calendar = .current) -> Int {
        max(0,cal.dateComponents([.day],from:cal.startOfDay(for:now),to:cal.startOfDay(for:due)).day ?? 0)
    }
    func status(_ now:Date) -> String {
        let n = left(now)
        return n == 0 ? "Ready" : "\(n) " + (n == 1 ? "day" : "days")
    }
    var result:String {
        guard let n = sprouts, tested > 0 else {return "Waiting"}
        guard n > 0 else {return "0% · No sprouts"}
        let rate = Double(n)*100/Double(tested)
        let percent = rate < 0.005 ? "<0.01" : rate > 99.995 && n < tested ? ">99.99" : decimal(rate)
        return percent + "% · " + (n == tested ? "Sow 1× (usual spacing)" : "Sow " + (Double(tested)/Double(n) < 1.005 ? "<1.01" : decimal(Double(tested)/Double(n))) + "× thicker")
    }
}
struct Journal:Codable {
    var trials:[Trial] = []
    var name = "", count = "", days = ""
    var drafts:[String:String]? = [:]
    var alerts:Bool? = true
    var active:[Trial] { trials.filter{$0.sprouts == nil}.sorted{$0.due < $1.due} }
    var latest:Trial? {
        trials.filter{$0.sprouts != nil}.max{($0.finished ?? $0.due) < ($1.finished ?? $1.due)}
    }
    func readyCount(_ now:Date)->Int {
        trials.filter{$0.sprouts == nil && $0.left(now) == 0}.count
    }
    var history:[String:[Trial]] {
        Dictionary(grouping: trials.filter{$0.sprouts != nil}.sorted{($0.finished ?? $0.due) > ($1.finished ?? $1.due)}, by:{$0.name.lowercased()})
    }
    mutating func finish(_ id:UUID,_ input:String,now:Date = Date()) -> Bool {
        guard let i = trials.firstIndex(where:{$0.id == id}), trials[i].sprouts == nil,
              trials[i].left(now) == 0, let n = whole(input,0...trials[i].tested) else {return false}
        trials[i].sprouts = n
        trials[i].finished = now
        drafts?[id.uuidString] = nil
        return true
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 500000 else {throw Failure.full}
        return String(decoding:data,as:UTF8.self)
    }
    enum Failure:Error { case full, damaged }
    static func read(_ s:String) throws -> Journal {
        let data = Data(s.utf8)
        var j = Journal()
        let decoder = JSONDecoder()
        if let old = try? decoder.decode([Trial].self,from:data) {j.trials = old}
        else {j = try decoder.decode(Journal.self,from:data)}
        guard Set(j.trials.map(\.id)).count == j.trials.count,
              j.trials.allSatisfy({$0.tested > 0 && (0...$0.tested).contains($0.sprouts ?? 0) && abs($0.due.timeIntervalSince1970)<253402300800 && !$0.name.isEmpty}) else {throw Failure.damaged}
        j.drafts = j.drafts ?? [:]
        return j
    }
    static func example(_ history:Bool) -> Journal {
        var j = Journal()
        for (label,d,n) in [("French breakfast radish",2,nil as Int?),("Basil · Genovese",0,nil),("Sugar snap pea",-7,16),("Sugar snap pea",-62,18),("Butterhead lettuce",-14,12)] where !history || n != nil {
            j.trials.append(Trial(name:label,tested:20,due:Calendar.current.date(byAdding:.day,value:d,to:Date()) ?? Date(),sprouts:n))
        }
        return j
    }
}
@MainActor final class Book:ObservableObject {
    static let shared = Book()
    @Published var journal = Journal() { didSet { if loaded { save() } } }
    @Published var loaded = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var warning = ""
    @Published var growth:CGFloat = 1
    @Published var today = Date()
    private var observer:AnyCancellable?
    private var reading = false
    private var writing = false, dirty = false
    private let key = "sproutJournal"
    private var scheduled = Set<String>()
    private var updating = false, pending = false
    init(){
        observer = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).sink { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }
    func tick() {
        today = Date()
        if loaded { remind() }
    }
    func load() async {
        guard !loaded && !reading else {return}
        reading = true
        defer {reading = false}
        failed = false
        do {
            let raw = try await DM.storageGet(key)
            guard !loaded else {return}
            if let raw { journal = try Journal.read(raw) }
            if let ids = try await DM.storageGet("sproutAlerts") {scheduled = Set(ids.components(separatedBy:",").filter{!$0.isEmpty})}
            loaded = true
            tick()
        } catch {failed = true}
    }
    func save(){
        dirty = true
        guard !writing else {return}
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key,try journal.encoded())
                    unsaved = false
                    if !dirty {remind()}
                } catch {unsaved = true}
            }
            writing = false
        }
    }
    func remind(){
        pending = true
        guard !updating else {return}
        updating = true
        Task {
            while pending {
                pending = false
                let active = journal.alerts == false ? [] : journal.active
                let now = Date()
                let dates = active.compactMap { trial -> (String,Date)? in
                    guard let date = Calendar.current.date(bySettingHour:9,minute:0,second:0,of:trial.due), date > now else {return nil}
                    return (trial.id.uuidString,date)
                }
                let targets = dates.filter{$0.1.timeIntervalSince(now) < 30*86400}.prefix(40)
                var message = targets.count < dates.count ? "Later alerts queue when open within 30 days, up to 40." : ""
                do {
                    for id in scheduled.subtracting(targets.map{$0.0}) {
                        try await DM.cancelNotification(id:id)
                        scheduled.remove(id)
                    }
                    for (id,date) in targets where !scheduled.contains(id) {
                        try await DM.scheduleNotification(id:id,title:"Sprout Test",body:"A packet is ready. Count the sprouts.",at:date)
                        scheduled.insert(id)
                    }
                } catch {message = "Alerts unavailable. Check permissions or retry."}
                do {try await DM.storageSet("sproutAlerts",scheduled.sorted().joined(separator:","))}
                catch {message = "Could not save alert settings."}
                warning = message
            }
            updating = false
        }
    }
}
