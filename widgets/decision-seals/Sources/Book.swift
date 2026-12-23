import Foundation
import SwiftUI
import Combine
import DockMagicKit

var cal: Calendar {
    var c = Calendar(identifier:.gregorian)
    c.timeZone = .current
    return c
}
func day(_ d:Date = Date())->Int {
    cal.component(.year,from:d)*10000 + cal.component(.month,from:d)*100 + cal.component(.day,from:d)
}
func date(_ n:Int)->Date? {
    guard (10000101...99991231).contains(n),
          let d = cal.date(from:DateComponents(year:n/10000,month:n/100%100,day:n%100,hour:9)), day(d)==n else {return nil}
    return d
}
func stamp(_ n:Int, format:String = "MMM d, yyyy")->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US")
    f.dateFormat = format
    return date(n).map{f.string(from:$0)} ?? "Invalid date"
}
struct Entry: Codable, Equatable {
    var title="", choice="", rejected="", who=""
    var due = day(cal.date(byAdding:.month,value:1,to:Date()) ?? Date())
    var previous:Int?
    var outcome:Bool?
    var sealed:Int?
    var fields:[String]{[title,choice,rejected,who]}
    var valid:Bool { date(due) != nil && fields.allSatisfy{!$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty} }
    func matches(_ q:String)->Bool { fields.contains{$0.localizedStandardContains(q)} || q.isEmpty }
    var result:String {outcome.map{$0 ? "Worked well":"Did not work well"} ?? "Pending"}
}
enum BookError:Error {case invalid}
struct Book:Codable,Equatable {
    var rows:[Entry]=[]
    var draft:Entry?
    var muted:Bool?
    var version:Int? = 1
    var links:[Int:Int] {
        var map=[Int:Int]()
        for (i,e) in rows.enumerated(){if let p=e.previous {map[p]=i}}
        return map
    }
    func pending(_ today:Int)->[Int] {
        let l=links
        return rows.indices.filter{l[$0]==nil && rows[$0].outcome==nil && rows[$0].due<=today}
    }
    func oldest(in pending:[Int])->Int? {
        pending.filter{rows.indices.contains($0)}.min{(rows[$0].due,$0)<(rows[$1].due,$1)}
    }
    mutating func seal(on today:Int = day())->Bool {
        guard date(today) != nil,var e=draft,e.valid,e.outcome==nil else{return false}
        if let p=e.previous, !rows.indices.contains(p) || links[p] != nil {return false}
        e.sealed=today
        rows.append(e)
        draft=nil
        return true
    }
    mutating func review(_ i:Int,_ value:Bool)->Bool {
        guard rows.indices.contains(i),links[i]==nil,rows[i].outcome==nil else{return false}
        rows[i].outcome=value
        return true
    }
    static func read(_ data:Data)throws->Book {
        let b:Book
        if let old=try? JSONDecoder().decode([Entry].self,from:data){b=Book(rows:old)}
        else {b=try JSONDecoder().decode(Book.self,from:data)}
        guard (b.version ?? 1)==1 else{throw BookError.invalid}
        var used=Set<Int>()
        for (i,e) in b.rows.enumerated(){
            guard e.valid else{throw BookError.invalid}
            if let p=e.previous, !(0..<i).contains(p) || !used.insert(p).inserted {throw BookError.invalid}
        }
        if let d=b.draft {
            guard date(d.due) != nil,d.outcome==nil else{throw BookError.invalid}
            if let p=d.previous,!b.rows.indices.contains(p) || used.contains(p){throw BookError.invalid}
        }
        return b
    }
    func text(_ i:Int,_ next:Int?,md:Bool=false)->String {
        guard rows.indices.contains(i) else{return ""}
        let e=rows[i]
        func clean(_ s:String)->String {
            guard md else{return s}
            return s.map{ch in "\\`*_{}[]<>()#+-.!|~&".contains(ch) ? "\\" + String(ch) : String(ch)}.joined().replacingOccurrences(of:"\n",with:"  \n")
        }
        func ref(_ j:Int)->String {md ? "[#\(j+1)](#decision-\(j+1))":"#\(j+1)"}
        var title="#\(i+1)  "+clean(e.title)
        if md {title="<a id=\"decision-\(i+1)\"></a>\n\n## "+(next==nil ? title:"~~"+title+"~~")}
        var lines=[title]
        if let n=e.sealed {lines.append("Sealed: "+stamp(n))}
        if let n=next {lines.append("Replaced by "+ref(n))}
        if let p=e.previous {lines.append("Replaces "+ref(p))}
        lines += ["Chosen: "+clean(e.choice),"Rejected and why: "+clean(e.rejected),"Decided by: "+clean(e.who),"Revisit: "+stamp(e.due),"Outcome: "+(next != nil && e.outcome==nil ? "Superseded":e.result)]
        return lines.joined(separator:md ? "\n\n":"\n")
    }
    var markdown:String {
        let l=links
        return "# Decision Register\n\n"+rows.indices.map{text($0,l[$0],md:true)}.joined(separator:"\n\n")
    }
    func alarms(_ now:Date)->[Int:Date] {
        if muted==true{return [:]}
        let l=links
        var a=[Int:Date]()
        for (i,e) in rows.enumerated() where l[i]==nil && e.outcome==nil {
            if let d=date(e.due),d>now,d.timeIntervalSince(now)<2591900 {a[e.due]=d}
        }
        return a
    }
}

@MainActor final class Ledger:ObservableObject {
    static let shared=Ledger()
    @Published var book=Book()
    @Published var state="Reading"
    @Published var warning=""
    @Published var saving=false
    @Published var today=day()
    private var needsSync=false
    private var dirty=false, syncing=false, repeatSync=false
    private let file="register.json"
    private var subscription:AnyCancellable?
    init(){
        subscription=NotificationCenter.default.publisher(for:.NSCalendarDayChanged)
            .merge(with:NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange))
            .receive(on:RunLoop.main).sink{[weak self] _ in Task{@MainActor in self?.refresh()}}
    }
    func load() async {
        guard state=="Reading" || state=="Unavailable" else{return}
        state="Opening"
        do {
            if let data=try await DM.dataGet(file){book=try Book.read(data)}
            state=""
            refresh()
        }catch{state="Unavailable"}
    }
    func refresh(){
        today=day()
        if state.isEmpty {Task{await sync()}}
    }
    func update(_ value:Book){
        if value.rows != book.rows || value.muted != book.muted {needsSync=true}
        book=value
        dirty=true
        guard !saving else{return}
        saving=true
        Task{
            while dirty {
                dirty=false
                let snapshot=book
                do{
                    let data=try JSONEncoder().encode(snapshot)
                    try await DM.dataSet(file,data)
                    state=""
                }catch{state="Unsaved"}
            }
            saving=false
            if state.isEmpty && needsSync {needsSync=false;await sync()}
        }
    }
    private func sync() async {
        if syncing {repeatSync=true;return}
        syncing=true
        defer {syncing=false}
        repeat {
            repeatSync=false
            do {
                let key="reviewDates"
                let raw=try await DM.storageGet(key) ?? ""
                var queued=Set(raw.split(separator:",").compactMap{Int($0)})
                let now=Date()
                let wanted=book.alarms(now)
                for n in queued.subtracting(wanted.keys) {
                    if let d=date(n),d>now {try await DM.cancelNotification(id:"review-\(n)")}
                    queued.remove(n)
                    try await DM.storageSet(key,queued.map(String.init).joined(separator:","))
                }
                for n in wanted.keys.sorted() where !queued.contains(n) {
                    guard let d=wanted[n] else{continue}
                    try await DM.scheduleNotification(id:"review-\(n)",title:"Decision Register",body:"Decisions are due for review today.",at:d)
                    queued.insert(n)
                    try await DM.storageSet(key,queued.map(String.init).joined(separator:","))
                }
                warning=""
            }catch{warning="Couldn’t sync reminders"}
        }while repeatSync
    }
}
