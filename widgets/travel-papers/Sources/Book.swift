import SwiftUI
import DockMagicKit
import Combine

enum Dates {
    static var cal: Calendar { Calendar(identifier: .gregorian) }
    static func iso(_ d: Date) -> String {
        let c = cal.dateComponents([.year,.month,.day], from:d)
        return String(format:"%04d-%02d-%02d",c.year ?? 0,c.month ?? 0,c.day ?? 0)
    }
    static func parse(_ s:String) -> Date? {
        guard s.utf8.count == 10 else { return nil }
        let p = s.split(separator:"-").compactMap { Int($0) }
        guard p.count == 3, (1900...9998).contains(p[0]), (1...12).contains(p[1]), (1...31).contains(p[2]),
              let d = cal.date(from:DateComponents(year:p[0],month:p[1],day:p[2],hour:12)), iso(d)==s else { return nil }
        return d
    }
    static func shift(_ s:String,_ n:Int)->String {
        guard (-120000...120000).contains(n), let d=parse(s), let r=cal.date(byAdding:.month,value:n,to:d) else { return "" }
        return iso(r)
    }
    static func label(_ s:String)->String {
        guard let d=parse(s) else {return s}
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_US_POSIX")
        f.dateFormat="d MMM yyyy"
        return f.string(from:d)
    }
    static func left(_ s:String,_ today:String)->String {
        guard let a=parse(today),let b=parse(s) else {return "Check date"}
        if s < today {return "Expired"}
        if s == today {return "Today"}
        let m=(cal.component(.year,from:b)-cal.component(.year,from:a))*12 + cal.component(.month,from:b)-cal.component(.month,from:a)
        let count=m - (shift(today,m)>s ? 1 : 0)
        if count==0 {
            let days=cal.dateComponents([.day],from:a,to:b).day ?? 0
            return days==1 ? "1 day" : "\(days) days"
        }
        return count==1 ? "1 month" : "\(count) months"
    }
}
struct Paper: Codable, Identifiable, Equatable {
    var id=UUID()
    var name=""
    var holder=""
    var date=""
    var rule:Int?=nil
    var trip:Bool { rule != nil }
    var cutoff:String { Dates.shift(date,rule ?? 0) }
    var reminder:String { Dates.shift(date,-9) }
    func passes(_ journey:Paper)->Bool {
        !trip && valid && journey.trip && journey.valid && date >= journey.cutoff
    }
    var valid:Bool {
        !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        (trip || !holder.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) &&
        [0,3,6].contains(rule ?? 0) && Dates.parse(date) != nil
    }
}
struct Book:Codable,Equatable {
    var items:[Paper]=[]
    var draft:Paper?
    var alerts:Bool?
    var scheduled:[String]?
    var docs:[Paper] {items.filter{ !$0.trip }.sorted{$0.date<$1.date}}
    var trips:[Paper] {items.filter{$0.trip}.sorted{$0.date<$1.date}}
    mutating func commit() {
        guard var p=draft,p.valid else {return}
        p.name=p.name.trimmingCharacters(in:.whitespacesAndNewlines)
        p.holder=p.holder.trimmingCharacters(in:.whitespacesAndNewlines)
        items.removeAll{$0.id==p.id}
        items.append(p)
        draft=nil
    }
    enum Problem:Error { case invalid }
    func encode() throws -> String {
        let data=try JSONEncoder().encode(self)
        guard data.count<480000 else {throw Problem.invalid}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ value:String?) throws -> Book {
        guard let value else {return Book()}
        let data=Data(value.utf8)
        let decoder=JSONDecoder()
        let b:Book
        if let current=try? decoder.decode(Book.self,from:data) {b=current}
        else { b=Book(items:try decoder.decode([Paper].self,from:data)) }
        guard b.items.allSatisfy({$0.valid}), Set(b.items.map{$0.id}).count==b.items.count else {throw Problem.invalid}
        return b
    }
    static let sample=Book(items:[Paper(name:"Passport",holder:"Alex",date:"2027-08-20"),Paper(name:"Passport",holder:"Sam",date:"2029-03-14"),Paper(name:"Lisbon",date:"2027-04-12",rule:6)])
}
@MainActor final class Wallet:ObservableObject {
    static let shared=Wallet()
    @Published var book=Book()
    @Published var today=Dates.iso(Date())
    @Published var ready=false
    @Published var failed=false
    @Published var warning=""
    @Published var alertError=false
    private var clock:AnyCancellable?
    private var busy=false
    private var dirty=false
    private var syncAlerts=false
    private let key="papers"
    init(){
        clock=NotificationCenter.default.publisher(for:.NSCalendarDayChanged)
            .merge(with:NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange))
            .receive(on:RunLoop.main).sink{ [weak self] _ in self?.tick() }
    }
    func tick(){
        today=Dates.iso(Date())
        if ready && (book.alerts==true || !(book.scheduled ?? []).isEmpty) {save(true)}
    }
    func load() async {
        guard !ready && !busy else {return}
        busy=true
        failed=false
        do {
            book=try Book.read(try await DM.storageGet(key))
            ready=true
        } catch {failed=true}
        busy=false
        if ready {tick()}
    }
    func save(_ alerts:Bool=false){
        guard ready else {return}
        dirty=true
        syncAlerts=syncAlerts || alerts
        guard !busy else {return}
        busy=true
        Task {
            defer {busy=false}
            while dirty {
                dirty=false
                do {try await DM.storageSet(key,try book.encode()); warning=""}
                catch {warning="Changes unsaved. Check storage or shorten the entry.";continue}
                if syncAlerts {
                    syncAlerts=false
                    await schedule()
                }
            }
        }
    }
    private func schedule() async {
        let now=Date()
        var wanted=Set<String>()
        if book.alerts==true {
            for p in book.docs {
                if let d=Dates.parse(p.reminder), d>now, d.timeIntervalSince(now)<2592000 {wanted.insert(p.reminder)}
            }
        }
        var old=Set(book.scheduled ?? [])
        alertError=false
        do {
            for day in old.subtracting(wanted) {
                try await DM.cancelNotification(id:"papers-"+day)
                old.remove(day)
            }
            for day in wanted.subtracting(old).sorted() {
                if let d=Dates.parse(day) {
                    try await DM.scheduleNotification(id:"papers-"+day,title:"Travel Papers",body:"A document expires in nine months. Check your wallet.",at:d)
                    old.insert(day)
                }
            }
        } catch {alertError=true}
        if old != Set(book.scheduled ?? []) {book.scheduled=old.sorted();dirty=true}
    }
}

struct Verdict:Hashable {
    let trip:UUID
    let holder:String
    let cutoff:String
    let expiries:[String]
}
extension Book {
    func needsRenewal(_ today:String)->Bool {
        guard let first=docs.first else {return false}
        return trips.contains{$0.date >= today && !first.passes($0)}
    }
    var passes:Set<Verdict> {
        var results=Set<Verdict>()
        let groups=Dictionary(grouping:docs,by:{$0.holder})
        for trip in trips {
            let limit=trip.cutoff
            for (holder,papers) in groups where papers.allSatisfy({$0.date>=limit}) {
                results.insert(Verdict(trip:trip.id,holder:holder,cutoff:limit,expiries:papers.map{$0.date}))
            }
        }
        return results
    }
}
