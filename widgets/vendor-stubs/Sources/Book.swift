import Foundation
import Combine
import DockMagicKit

enum Terms {
    static let ceiling = 99_999_999_999_999
    static func cents(_ input:String) -> Int? {
        let parts = input.trimmingCharacters(in:.whitespacesAndNewlines).components(separatedBy:".")
        guard parts.count <= 2, parts.allSatisfy({$0.allSatisfy{"0123456789".contains($0)}}),
              input.utf8.count<=48, let whole = Int(parts[0]), whole <= ceiling/100 else { return nil }
        let f = parts.count == 2 ? parts[1] : ""
        guard f.count <= 2, let tail = Int((f+"00").prefix(2)) else { return nil }
        return whole*100+tail
    }
    static func money(_ n:Int, _ unit:String="$") -> String {
        let whole = (n/100).formatted(.number.locale(Locale(identifier:"en_US")))
        return unit+whole+(n%100 == 0 ? "" : String(format:".%02d",n%100))
    }
    static var cal:Calendar { Calendar(identifier:.gregorian) }
    static func iso(_ d:Date)->String {
        let p = cal.dateComponents([.year,.month,.day],from:d)
        return String(format:"%04d-%02d-%02d",p.year ?? 0,p.month ?? 0,p.day ?? 0)
    }
    static func date(_ s:String)->Date? {
        guard s.utf8.count == 10 else { return nil }
        let p = s.components(separatedBy:"-").compactMap{Int($0)}
        guard p.count == 3, (1000...9999).contains(p[0]), (1...12).contains(p[1]), (1...31).contains(p[2]),
              let d = cal.date(from:DateComponents(year:p[0],month:p[1],day:p[2],hour:9)), iso(d)==s else {return nil}
        return d
    }
    static func days(_ s:String, from now:Date = Date())->Int {
        cal.dateComponents([.day],from:cal.startOfDay(for:now),to:cal.startOfDay(for:date(s) ?? now)).day ?? 0
    }
    static func label(_ n:Int)->String {
        if n == 0 {return "Today"}
        return "\(abs(n)) day"+(abs(n)==1 ? "" : "s")+(n<0 ? " overdue":"")
    }
    static func reminder(_ s:String)->Date? {
        date(s).flatMap{cal.date(byAdding:.day,value:-7,to:$0)}
    }
}
struct Stub: Codable,Identifiable {
    var id = UUID()
    var amount = ""
    var due = ""
    var paid:String?
    var cents:Int {Terms.cents(amount) ?? 0}
}
struct Vendor:Codable,Identifiable {
    var id = UUID()
    var name = ""
    var total = ""
    var deposit = "0"
    var rows:[Stub] = []
    var agreed:Int {Terms.cents(total) ?? 0}
    var down:Int {Terms.cents(deposit) ?? 0}
    var paid:Int { rows.filter{$0.paid != nil}.reduce(down){$0+$1.cents} }
    var balance:Int {agreed-paid}
    var problem:String? {
        if name.utf8.count>256 {return "Use a shorter supplier name."}
        if name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {return "Enter a supplier name."}
        if agreed == 0 || Terms.cents(deposit)==nil {return "Use positive totals and a deposit of zero or more. Enter up to 12 digits and two decimal places."}
        if down > agreed {return "Deposit exceeds the agreed total."}
        if rows.count > 12 {return "Use up to 12 instalments."}
        if rows.contains(where:{$0.cents == 0 || Terms.date($0.due)==nil || ($0.paid != nil && Terms.date($0.paid ?? "")==nil)}) {return "Enter a positive amount and a valid YYYY-MM-DD date for each stub."}
        if rows.reduce(down,{$0+$1.cents}) != agreed {return "Deposit and instalments must add up to the agreed total."}
        return nil
    }
}
struct Book:Codable {
    var version:Int? = 1
    var vendors:[Vendor] = []
    var budget:String?
    var unit:String?
    var draft:Vendor?
    var checking:UUID?
    var paidDate:String?
    var zone:String?
    var muted:Bool?
    var scheduled:[String:String]?
    var currency:String {unit ?? "$"}
    func money(_ n:Int)->String {Terms.money(n,currency)}
    var agreed:Int {vendors.reduce(0){$0+$1.agreed}}
    var paid:Int {vendors.reduce(0){$0+$1.paid}}
    var over:Int? {Terms.cents(budget ?? "").map{agreed-$0}}
    var queue:[(vendor:Vendor,stub:Stub)] {
        vendors.flatMap{v in v.rows.filter{$0.paid==nil}.map{(vendor:v,stub:$0)}}.sorted{$0.stub.due<$1.stub.due}
    }
    mutating func commit()->Bool {
        guard let v=draft, v.problem==nil else{return false}
        if let i=vendors.firstIndex(where:{$0.id==v.id}) {vendors[i]=v}
        else if vendors.count<150 {vendors.append(v)} else{return false}
        draft=nil
        return true
    }
    mutating func tick(_ id:UUID,_ s:String,now:Date=Date())->Bool {
        guard Terms.date(s) != nil, s<=Terms.iso(now),draft==nil else{return false}
        for i in vendors.indices {
            if let j=vendors[i].rows.firstIndex(where:{$0.id==id && $0.paid==nil}) {
                vendors[i].rows[j].paid=s
                checking=nil
                paidDate=nil
                return true
            }
        }
        return false
    }
    func encoded() throws -> String {
        let data=try JSONEncoder().encode(self)
        guard data.count<490000 else {throw Failure.invalid}
        return String(decoding:data,as:UTF8.self)
    }
    enum Failure:Error {case invalid}
    static func read(_ s:String)throws->Book {
        let b=try JSONDecoder().decode(Book.self,from:Data(s.utf8))
        let ids=b.vendors.flatMap{$0.rows.map(\.id)}
        guard (b.version ?? 1)==1,b.vendors.count<=150,b.vendors.allSatisfy({$0.problem==nil}),
              Set(ids).count==ids.count, Set(b.vendors.map(\.id)).count==b.vendors.count,
              (b.draft?.rows.count ?? 0)<=12 else {throw Failure.invalid}
        return b
    }
    static var sample:Book {
        func day(_ n:Int)->String {Terms.iso(Terms.cal.date(byAdding:.day,value:n,to:Date()) ?? Date())}
        return Book(vendors:[
            Vendor(name:"Florist",total:"1800",deposit:"400",rows:[Stub(amount:"650",due:day(4)),Stub(amount:"750",due:day(30))]),
            Vendor(name:"Venue",total:"5400",deposit:"1200",rows:[Stub(amount:"4200",due:day(18))]),
            Vendor(name:"Quartet",total:"950",deposit:"250",rows:[Stub(amount:"700",due:day(-3),paid:day(-4))])
        ],budget:"8000")
    }
}

final class Ledger:ObservableObject {
    static let shared=Ledger()
    @Published var book=Book()
    @Published var ready=false
    @Published var failed=false
    @Published var unsaved=false
    @Published var notice="Reminders • 7 days before, 9 am"
    @Published var today=Date()
    private var bag=Set<AnyCancellable>()
    private var busy=false, dirty=false, syncing=false, again=false
    init(){
        for event in [Notification.Name.NSCalendarDayChanged,Notification.Name.NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink{[weak self] _ in
                self?.today=Date()
                self?.sync()
            }.store(in:&bag)
        }
        load()
    }
    func load(){
        failed=false
        Task { @MainActor in
            do {
                if let data=try await DM.storageGet("vendorBook"){book=try Book.read(data)}
                ready=true
                sync()
            } catch {failed=true}
        }
    }
    func save(){
        guard ready else{return}
        dirty=true
        guard !busy else{return}
        busy=true
        Task { @MainActor in
            while dirty {
                dirty=false
                do {try await DM.storageSet("vendorBook",book.encoded()); unsaved=false}
                catch {unsaved=true}
            }
            busy=false
        }
    }
    private var sent=[Date]()
    private func throttle() async {
        sent.removeAll {Date().timeIntervalSince($0)>61}
        if sent.count>=9,let start=sent.first {
            notice="Queueing reminders…"
            try? await Task.sleep(for:.seconds(min(62,max(0,62-Date().timeIntervalSince(start)))))
            sent.removeAll {Date().timeIntervalSince($0)>61}
        }
        sent.append(Date())
    }
    func sync(){
        guard ready else{return}
        if syncing {again=true;return}
        syncing=true
        Task { @MainActor in
            defer {syncing=false;if again {again=false;sync()}}
            let now=Date()
            var planned=book.scheduled ?? [:]
            let groups=Dictionary(grouping:book.queue,by:{$0.stub.due})
            var target=[String:String]()
            for (s,items) in groups where book.muted != true {
                guard let d=Terms.reminder(s),d>now,d.timeIntervalSince(now)<30*86400 else {continue}
                target[s]="\(items.count) payment\(items.count==1 ? "" : "s") due \(s) • \(book.money(items.reduce(0){$0+$1.stub.cents}))"
            }
            do {
                for s in planned.keys.sorted() where target[s]==nil {
                    if let d=Terms.reminder(s),d>now {await throttle();try await DM.cancelNotification(id:"stub-"+s)}
                    planned[s]=nil
                }
                for (s,msg) in target.sorted(by:{$0.key<$1.key}) where planned[s] != msg || book.zone != TimeZone.current.identifier {
                    if let d=Terms.reminder(s) {
                        await throttle()
                        try await DM.scheduleNotification(id:"stub-"+s,title:"Vendor Stubs • Due in a week",body:msg,at:d)
                        planned[s]=msg
                    }
                }
                if book.zone != TimeZone.current.identifier { book.zone=TimeZone.current.identifier;save() }
                notice="Reminders • 7 days before, 9 am"
            } catch {notice="Reminders off or incomplete • Retry"}
            if planned != book.scheduled {book.scheduled=planned;save()}
        }
    }
}
