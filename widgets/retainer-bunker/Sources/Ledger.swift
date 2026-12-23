import SwiftUI
import Combine
import DockMagicKit

let english = Locale(identifier:"en_US")
func number(_ value:Double)->String {
    value.formatted(.number.locale(english).grouping(.never).precision(.fractionLength(0...2)))
}
func hours(_ value:Double)->String {
    abs(value) > 0 && abs(value) < 0.005 ? "<0.01h" : number(abs(value))+"h"
}
func money(_ value:Double)->String {
    "$"+value.formatted(.number.locale(english).precision(.fractionLength(2)))
}
func parse(_ input:String, max:Double)->Double? {
    let s = input.trimmingCharacters(in:.whitespacesAndNewlines)
    guard s.range(of:#"^(?:[0-9]+(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$"#,options:.regularExpression) != nil,
          let n = Double(s), n.isFinite, n <= max else {return nil}
    return n
}
func stamp(_ d:Date)->String {
    d.formatted(Date.FormatStyle(date:.abbreviated,time:.omitted,locale:english))
}
var calendar:Calendar { Calendar(identifier:.gregorian) }
func boundary(_ date:Date,_ day:Int,_ offset:Int)->Date {
    let cal = calendar
    let month = cal.dateInterval(of:.month,for:date)?.start ?? date
    let base = cal.date(byAdding:.month,value:offset,to:month) ?? month
    let count = cal.range(of:.day,in:.month,for:base)?.count ?? 28
    return cal.date(byAdding:.day,value:min(count,max(1,day))-1,to:base) ?? base
}
struct Terms:Codable,Equatable {
    var base:Double
    var day:Int
    var rate:Double
    var cap:Double
    var valid:Bool { base > 0 && base <= 100000 && (1...31).contains(day) && (0...1000000).contains(rate) && (0...100000).contains(cap) }
}
struct Work:Codable,Identifiable,Equatable {
    var id = UUID()
    var date:Date
    var amount:Double
    var note:String
}
struct Period:Codable,Identifiable,Equatable {
    var id = UUID()
    var start:Date
    var end:Date
    var terms:Terms
    var carry:Double = 0
    var logs:[Work] = []
    var used:Double {logs.reduce(0){$0+$1.amount}}
    var allowance:Double {terms.base+carry}
    var left:Double {let n = allowance-used; return abs(n)<1e-8 ? 0 : n}
    var balance:String {hours(left)+(left<0 ? " over":" left")}
    var fill:Double {min(1,max(0,left/allowance))}
    var rollover:Double {min(terms.cap,max(0,left))}
    var charge:String {"\(hours(left)) × \(money(terms.rate))/h = \(money(max(0,-left)*terms.rate))"}
    var dates:String {stamp(start)+" – "+stamp(end.addingTimeInterval(-1))}
    func elapsed(_ now:Date)->Double { min(1,max(0,now.timeIntervalSince(start)/max(1,end.timeIntervalSince(start)))) }
    func pace(_ now:Date)->String {
        let delta = used/allowance-elapsed(now)
        return delta > 0.05000001 ? "Ahead" : delta < -0.05000001 ? "Behind" : "On pace"
    }
    func summary(_ name:String)->String {
        var lines = [name+" | Retainer hours", dates, "Monthly hours \(hours(terms.base)) + \(hours(carry)) carried in",
                     "\(hours(used)) used of \(hours(allowance)) • \(balance)",
                     left<0 ? "Overage (USD) "+charge : "Eligible to roll over \(hours(rollover))"]
        for w in logs.sorted(by:{$0.date<$1.date}) {
            lines.append("\(stamp(w.date))   \(hours(w.amount))   \(w.note)")
        }
        return lines.joined(separator:"\n")
    }
}
struct Run:Codable,Equatable {
    var start:Date
    var checkpoint:Date
    var note:String
}
struct Client:Codable,Identifiable,Equatable {
    var id = UUID()
    var name:String
    var current:Period
    var history:[Period] = []
    var run:Run?
    var timerNote:String?
    init(_ name:String,_ terms:Terms,_ now:Date) {
        self.name = name
        let shift = boundary(now,terms.day,0) > now ? -1 : 0
        current = Period(start:boundary(now,terms.day,shift),end:boundary(now,terms.day,shift+1),terms:terms)
    }
    mutating func apply(_ terms:Terms,now:Date) {
        if terms.day != current.terms.day {
            let fresh = Client(name,terms,now).current
            if history.isEmpty && current.logs.allSatisfy({$0.date>=fresh.start}) {
                current.start = fresh.start
            }
            current.end = fresh.end
        }
        current.terms = terms
        recalculate()
    }
    mutating func recalculate() {
        var carry = 0.0
        for i in history.indices {
            history[i].carry = carry
            carry = history[i].rollover
        }
        current.carry = carry
    }
    mutating func checkpoint(_ now:Date) {
        if let r = run, now.timeIntervalSince(r.checkpoint)>65 || now<r.checkpoint {
            advance(r.checkpoint,stop:true)
        }
        advance(now)
    }
    func live(_ now:Date)->Period {
        var p = current
        if let r = run, now>r.start {
            p.logs.append(Work(date:r.start,amount:now.timeIntervalSince(r.start)/3600,note:r.note))
        }
        return p
    }
    mutating func advance(_ now:Date, stop:Bool = false) {
        while current.end <= now {
            let end = current.end
            if var r = run, r.start < end {
                current = live(end)
                r.start = end
                run = r
            }
            history.append(current)
            let t = current.terms
            let next = boundary(end,t.day,1)
            current = Period(start:end,end:next>end ? next : end.addingTimeInterval(86400*28),terms:t,carry:current.rollover)
        }
        if stop {
            current = live(now)
            run = nil
        } else {run?.checkpoint = now}
    }
}
struct Draft:Codable,Equatable {
    var client:UUID?
    var period:UUID?
    var entry:UUID?
    var name="", base="", day="1", rate="0", cap="0", amount="", note=""
    var date = Date()
    var terms:Terms? {
        guard let b = parse(base,max:100000), b>0, let d = Int(day),(1...31).contains(d),
              let r = parse(rate,max:1000000), let c = parse(cap,max:100000) else {return nil}
        return Terms(base:b,day:d,rate:r,cap:c)
    }
}
struct Book:Codable,Equatable {
    var version:Int? = 1
    var clients:[Client] = []
    var draft:Draft?
    func tight(_ now:Date)->Client? {clients.min{$0.live(now).left < $1.live(now).left}}
    static func read(_ data:Data?) throws -> Book {
        guard let data else {return Book()}
        let b = try JSONDecoder().decode(Book.self,from:data)
        guard (0...1).contains(b.version ?? 0),Set(b.clients.map(\.id)).count == b.clients.count else {throw Failure.invalid}
        for c in b.clients {
            guard !c.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
                Set((c.history+[c.current]).map(\.id)).count==c.history.count+1 else {throw Failure.invalid}
            for p in c.history+[c.current] {
                guard Set(p.logs.map(\.id)).count==p.logs.count,p.terms.valid,p.start < p.end,p.start.timeIntervalSince1970 > -2208988800,
                      p.end.timeIntervalSince1970 < 32503680000,(0...100000).contains(p.carry),
                      p.logs.allSatisfy({$0.amount>0 && $0.amount<=100000 && $0.date>=p.start && $0.date<p.end})
                else {throw Failure.invalid}
            }
            if let r = c.run, r.start<c.current.start || r.start>=c.current.end || r.checkpoint<r.start || r.checkpoint>=c.current.end {throw Failure.invalid}
        }
        return b
    }
    enum Failure:Error {case invalid}
}
struct Vault {
    var ready = false
    mutating func load(_ data:Data?) throws ->Book {
        ready = false
        let b = try Book.read(data)
        ready = true
        return b
    }
    func save(_ b:Book)throws ->Data {
        guard ready else {throw Book.Failure.invalid}
        return try JSONEncoder().encode(b)
    }
}
@MainActor final class Engine:ObservableObject {
    static let shared = Engine()
    @Published var book = Book()
    @Published var now = Date()
    @Published var status = "Loading"
    @Published var unsaved = false
    private var changes:[UUID:CoalChange] = [:]
    func motion(for client:Client?)->CoalChange? {
        guard let client else {return nil}
        return changes[client.id]
    }
    func tileMotion(_ client:Client?)->CoalChange? {
        guard let client else {return nil}
        let own = motion(for:client)
        guard let latest = changes.values.max(by:{$0.created<$1.created}),
              latest.flare, latest.period != client.current.id else {return own}
        return latest.indicator(for:client.current)
    }
    func record(_ client:UUID, before:Period, after:Period, flare:Bool) {
        changes[client] = CoalChange(before:before,after:after,flare:flare)
    }
    private var vault = Vault()
    private var busy = false, writing = false, dirty = false
    private var dayChange:AnyCancellable?
    private var ticking:Task<Void,Never>?
    let key = "retainers.json"
    init() {
        dayChange = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).sink { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
    }
    func load() async {
        if vault.ready {update(); return}
        guard !busy else {return}
        busy = true
        defer {busy = false}
        do {
            let data = try await DM.dataGet(key)
            book = try vault.load(data)
            status = ""
            update()
        } catch {status = "Read error"}
    }
    func update() {
        guard vault.ready else {return}
        now = Date()
        var b = book
        for i in b.clients.indices {
            let old = book.clients[i]
            b.clients[i].checkpoint(now)
            let next = b.clients[i]
            if old.current.id != next.current.id {
                record(next.id,before:old.live(old.current.end),after:next.live(now),flare:false)
            } else if old.run != nil && next.run == nil {
                record(next.id,before:old.current,after:next.current,flare:true)
            }
        }
        if b != book {change(b)}
    }
    func change(_ next:Book) {
        guard vault.ready else {return}
        if next.clients.count < book.clients.count {
            let ids = Set(next.clients.map(\.id))
            changes = changes.filter {ids.contains($0.key)}
        }
        book = next
        if next.clients.contains(where:{$0.run != nil}) && ticking == nil {
            ticking = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for:.seconds(15))
                    if Task.isCancelled {break}
                    update()
                }
            }
        } else if !next.clients.contains(where:{$0.run != nil}) {
            ticking?.cancel()
            ticking = nil
        }
        dirty = true
        guard !writing else {return}
        writing = true
        Task {
            defer {writing = false}
            while dirty {
                dirty = false
                do {
                    let data = try vault.save(book)
                    try await DM.dataSet(key,data)
                    unsaved = false
                } catch {unsaved = true}
            }
        }
    }
}
