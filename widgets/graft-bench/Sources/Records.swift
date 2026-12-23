import Foundation
import Combine
import DockMagicKit

enum Method:String,Codable,CaseIterable {
    case whip = "Whip and tongue", cleft = "Cleft", bud = "Bud"
}
enum Outcome:String,Codable,CaseIterable {
    case waiting = "Waiting", taken = "Taken", failed = "Failed"
}
enum Day {
    static var calendar: Calendar { Calendar(identifier:.gregorian) }
    static func key(_ date:Date) -> Int {
        let c = calendar.dateComponents([.year,.month,.day], from:date)
        return (c.year ?? 0)*10000 + (c.month ?? 0)*100 + (c.day ?? 0)
    }
    static func date(_ key:Int) -> Date? {
        guard (10000101...99991231).contains(key),
              let d = calendar.date(from:DateComponents(year:key/10000,month:key/100%100,day:key%100,hour:12)),
              self.key(d) == key else { return nil }
        return d
    }
    static func age(_ start:Int,_ end:Int) -> Int {
        guard let a = date(start), let b = date(end) else { return 0 }
        return max(0,calendar.dateComponents([.day],from:a,to:b).day ?? 0)
    }
    static func label(_ key:Int, adding:Int = 0) -> String {
        guard let d = date(key), let result = calendar.date(byAdding:.day,value:adding,to:d) else {return "Unknown date"}
        return result.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier:"en_US")))
    }
}
struct Graft:Identifiable,Codable {
    var id = UUID()
    var variety = ""
    var stock = ""
    var method = Method.whip
    var day = Day.key(Date())
    var outcome = Outcome.waiting
    static func clean(_ s:String)->String { s.split(whereSeparator:{$0.isWhitespace}).joined(separator:" ") }
    static func valid(_ s:String)->Bool {
        !clean(s).isEmpty && s.count <= 48 && s.utf8.count <= 192 && s.rangeOfCharacter(from:.controlCharacters) == nil
    }
    var sound:Bool { Self.valid(variety) && Self.valid(stock) && Day.date(day) != nil }
    func ready(_ today:Int)->Bool { sound && day <= today }
    func due(_ today:Int)->Bool { outcome == .waiting && Day.age(day,today) >= 21 }
}
struct Rate {
    var taken = 0
    var total = 0
    var percent:String { total == 0 ? "No results" : "\(Int((Double(taken)*100/Double(total)).rounded()))%" }
}
struct Book:Codable {
    var version = 1
    var labels:[Graft] = []
    var draft:Graft?
    var waiting:[Graft] { labels.filter{$0.outcome == .waiting} }
    func oldest(_ today:Int)->Int { Day.age(waiting.map(\.day).min() ?? today,today) }
    func rates(_ field:KeyPath<Graft,String>)->[(String,Rate)] {
        var table:[String:Rate] = [:]
        var names:[String:String] = [:]
        for g in labels {
            let name = Graft.clean(g[keyPath:field]), key = name.lowercased()
            names[key] = name
            var r = table[key] ?? Rate()
            if g.outcome != .waiting { r.total += 1 }
            if g.outcome == .taken { r.taken += 1 }
            table[key] = r
        }
        return table.keys.sorted().map { (names[$0] ?? $0,table[$0] ?? Rate()) }
    }
    mutating func add(_ today:Int)->Bool {
        guard var g = draft, g.ready(today), labels.count < 10000 else {return false}
        g.id = UUID()
        g.variety = Graft.clean(g.variety)
        g.stock = Graft.clean(g.stock)
        g.outcome = .waiting
        labels.insert(g,at:0)
        draft = nil
        return true
    }
    func encoded()->String? {
        guard let bytes = try? JSONEncoder().encode(self), bytes.count <= 500000 else {return nil}
        return String(data:bytes,encoding:.utf8)
    }
    static func read(_ raw:String?)->Book? {
        guard let raw else {return Book()}
        let bytes = Data(raw.utf8)
        let decoder = JSONDecoder()
        let b = (try? decoder.decode(Book.self,from:bytes)) ?? (try? decoder.decode([Graft].self,from:bytes)).map{Book(labels:$0)}
        guard let b, b.version == 1, Set(b.labels.map(\.id)).count == b.labels.count, b.labels.allSatisfy({$0.sound}) else {return nil}
        return b
    }
    static func example(_ now:Date)->Book {
        func day(_ n:Int)->Int { Day.key(Day.calendar.date(byAdding:.day,value:-n,to:now) ?? now) }
        return Book(labels:[
            Graft(variety:"Ashmead’s Kernel",stock:"M.26",method:.cleft,day:day(24)),
            Graft(variety:"Conference",stock:"Quince A",method:.bud,day:day(12)),
            Graft(variety:"Roxbury Russet",stock:"M.26",day:day(6)),
            Graft(variety:"Conference",stock:"Quince A",method:.bud,day:day(64),outcome:.taken),
            Graft(variety:"Roxbury Russet",stock:"M.26",day:day(75),outcome:.failed),
            Graft(variety:"Ashmead’s Kernel",stock:"M.26",day:day(80),outcome:.taken)])
    }
}
@MainActor final class Bench:ObservableObject {
    static let shared = Bench()
    let key = "graft-bench"
    @Published var book = Book()
    @Published var unreadable = false
    @Published var warning = ""
    @Published var today = Day.key(Date())
    private var events = Set<AnyCancellable>()
    init() {
        reload()
        for event in [Notification.Name.NSCalendarDayChanged,.NSSystemTimeZoneDidChange,.NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink { [weak self] _ in
                self?.today = Day.key(Date())
            }.store(in:&events)
        }
    }
    @Published var loading = true
    private var writing = false
    private var pending:String?
    func reload(){
        loading = true
        Task {
            defer { loading = false }
            do {
                guard let b = Book.read(try await DM.storageGet(key)) else {unreadable = true; return}
                book = b
                unreadable = false
            } catch { unreadable = true }
        }
    }
    func save(_ b:Book)->Bool {
        guard !loading, !unreadable, let raw = b.encoded(), raw.utf8.count <= (b.draft == nil ? 500000 : 499500) else {
            warning = "Storage full. Change rejected."
            return false
        }
        book = b
        pending = raw
        retry()
        return true
    }
    func retry(){
        guard !writing else {return}
        writing = true
        Task {
            defer {writing = false}
            while let raw = pending {
                pending = nil
                do {
                    try await DM.storageSet(key,raw)
                    warning = ""
                } catch {
                    if pending == nil {pending = raw}
                    warning = "Unsaved changes"
                    return
                }
            }
        }
    }
}
