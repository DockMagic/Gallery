import SwiftUI
import DockMagicKit
import Combine

let civil: Calendar = {
    var cal = Calendar(identifier:.gregorian)
    cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
    return cal
}()
func date(_ day:Int)->Date { Date(timeIntervalSince1970: Double(day)*86400) }
func today()->Int {
    var local = Calendar(identifier:.gregorian)
    local.timeZone = .autoupdatingCurrent
    let now = Date()
    return Int(floor((now.timeIntervalSince1970 + Double(local.timeZone.secondsFromGMT(for:now)))/86400))
}
func stamp(_ d:Int,_ pattern:String = "MMM d, yyyy")->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.timeZone = civil.timeZone
    f.dateFormat = pattern
    return f.string(from:date(d))
}
func journalDate(_ day:Int, relativeTo now:Int)->String {
    let sameYear = civil.component(.year,from:date(day)) == civil.component(.year,from:date(now))
    return stamp(day,sameYear ? "EEE, MMM d" : "EEE, MMM d, yyyy")
}
func weekday(_ d:Int)->Int { ((d % 7 + 10) % 7) } // Monday first
let limit = 999_999_999
func words(_ raw:String)->Int? {
    let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
    let sep = Locale.current.groupingSeparator ?? ","
    let parts = sep.isEmpty ? [s] : s.components(separatedBy:sep)
    guard parts.count == 1 || ((1...3).contains(parts.first?.count ?? 0) && parts.dropFirst().allSatisfy{$0.count == 3}) else {return nil}
    let digits = parts.joined()
    guard digits.allSatisfy({$0.isNumber}), let n = Int(digits), (0...limit).contains(n) else {return nil}
    return n
}
func fmt(_ n:Int)->String {n.formatted(.number)}
func short(_ n:Int)->String {
    if n < 10000 {return fmt(n)}
    let unit = n >= 999500 ? 1000000 : 1000
    return (Double(n)/Double(unit)).formatted(.number.precision(.fractionLength(0...1))) + (unit == 1000 ? "K" : "M")
}
struct Chapter: Codable, Identifiable {
    var id = UUID()
    var name:String
    var target:Int
}
struct Book: Codable {
    var start:Int
    var due:Int
    var goal:Int
    var initial:Int?
    var weights:[Int]
    var logs:[Int:Int] = [:]
    var chapters:[Chapter]? = []
    var valid:Bool {
        (0...100000).contains(start) && (start...100000).contains(due) && (1...limit).contains(goal) && (0...limit).contains(initial ?? 0) &&
        weights.count == 7 && weights.allSatisfy{(0...2).contains($0)} && weights.contains(where:{$0>0}) &&
        logs.allSatisfy{ (start...100000).contains($0.key) && (0...limit).contains($0.value) } &&
        (chapters ?? []).allSatisfy{ (1...limit).contains($0.target) } && Set((chapters ?? []).map(\.id)).count == chapters?.count ?? 0
    }
    func total(_ d:Int)->Int {logs.keys.filter{$0<=d}.max().flatMap{logs[$0]} ?? initial ?? 0}
    func delta(_ d:Int)->Int {total(d)-total(d-1)}
    func units(_ a:Int,_ b:Int)->Int {
        let n = max(0,b-a+1)
        return n/7 * weights.reduce(0,+) + (0..<(n%7)).reduce(0){$0+weights[weekday(a+$1)]}
    }
    func needed(_ d:Int)->Int {
        let u = units(d,due)
        guard d>=start,u>0,weights[weekday(d)]>0 else{return 0}
        let left = max(0,goal-total(d-1))
        return min(max(0,goal-total(d)),max(0,(left*weights[weekday(d)]+u-1)/u-delta(d)))
    }
    func status(_ d:Int)->String? {
        if total(d)>=goal{return "Done"}
        if d<start{return "Wait"}
        if d>due{return "Late"}
        if units(d,due)==0{return "Reset"}
        if weights[weekday(d)]==0{return "Rest"}
        return needed(d)==0 ? "Met" : nil
    }
    func projected(_ d:Int)->Int? {
        let end = logs[d]==nil ? d-1 : d
        let days = min(14,end-start+1)
        let gain = total(end)-total(end-days)
        guard days>0,gain>0 else{return nil}
        let finish = end + (max(0,goal-total(end))*days+gain-1)/gain
        return finish<=100000 ? finish : nil
    }
    static func example(_ d:Int)->Book {
        Book(start:d-12,due:d+12,goal:50000,initial:12000,weights:[2,2,2,2,2,1,1],logs:[d-11:14500,d-9:19700,d-7:18500,d-5:26000,d-3:28600,d-1:32000,d:32400],chapters:[Chapter(name:"The crossing",target:5000)])
    }
}
struct FileState:Codable {
    var version:Int? = 1
    var book:Book?
    var fields:[String:String]? = [:]
    var selected:Int?
    var editing:UUID?
    func encode()->String? {
        guard let data = try? JSONEncoder().encode(self),data.count<220000 else{return nil}
        return String(data:data,encoding:.utf8)
    }
    static func read(_ s:String)->Self? {
        guard let file = try? JSONDecoder().decode(Self.self,from:Data(s.utf8)), (file.version ?? 1)==1,file.book?.valid != false,(0...100000).contains(file.selected ?? 0) else{return nil}
        return file
    }
}
@MainActor final class Shelf:ObservableObject {
    static let shared = Shelf()
    @Published var day = today()
    @Published private(set) var logEvent = UUID()
    func log(_ total:Int, on day:Int) {
        var copy = state
        copy.book?.logs[day] = total
        copy.fields?["total\(day)"] = nil
        state = copy
        logEvent = UUID()
    }
    @Published var state = FileState() {didSet {save()}}
    @Published var face = "Loading"
    private var dirty = false
    private var writing = false
    private var listener:AnyCancellable?
    init(){
        listener = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink{ [weak self] _ in self?.day = today() }
        load()
    }
    func load(){
        face = "Loading"
        Task {
            do {
                let raw = try await DM.storageGet("draft")
                if let raw {
                    guard let data = FileState.read(raw) else {face = "Read error";return}
                    state = data
                }
                face = ""
            } catch {face = "Read error"}
        }
    }
    func save(){
        guard face != "Loading",face != "Read error" else{return}
        dirty = true
        guard !writing else{return}
        writing = true
        Task {
            defer {writing = false}
            while dirty {
                dirty = false
                guard let raw = state.encode() else {face = "Storage full";return}
                do {try await DM.storageSet("draft",raw);face = ""}
                catch {face = "Unsaved";return}
            }
        }
    }
}
