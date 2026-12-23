import SwiftUI
import DockMagicKit
import Combine

enum Day {
    static let utc: Calendar = {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = TimeZone(secondsFromGMT:0) ?? .current
        return c
    }()
    static var local: Calendar {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }
    static func index(_ date: Date) -> Int {
        let parts = local.dateComponents([.year,.month,.day], from:date)
        return Int((utc.date(from:parts) ?? date).timeIntervalSince1970 / 86400)
    }
    static var today:Int { index(Date()) }
    static func date(_ n:Int)->Date {
        var parts = utc.dateComponents([.year,.month,.day], from:Date(timeIntervalSince1970:Double(n)*86400))
        parts.hour = 9
        return local.date(from:parts) ?? Date()
    }
    static func label(_ n:Int, _ format:String = "MMM d, yyyy")->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US")
        f.dateFormat = format
        return f.string(from:date(n))
    }
}
func cents(_ input:String)->Int64? {
    let s = input.trimmingCharacters(in:.whitespacesAndNewlines)
    guard s.count <= 25, s.wholeMatch(of: #/[0-9]+(\.[0-9]{1,2})?/#) != nil else {return nil}
    let p = s.components(separatedBy:".")
    guard let whole = Int64(p[0]), whole < 10_000_000_000_000 else {return nil}
    let v = whole*100 + (Int64(((p.count>1 ? p[1] : "")+"00").prefix(2)) ?? 0)
    return v>0 ? v:nil
}
func entry(_ v:Int64)->String { "\(v/100)." + String(format:"%02lld",v%100) }
func cash(_ v:Decimal)->String {
    let f = NumberFormatter()
    f.locale = Locale(identifier:"en_US")
    f.numberStyle = .currency
    f.maximumFractionDigits = 2
    f.minimumFractionDigits = 2
    return f.string(from:NSDecimalNumber(decimal:v/100)) ?? "$\(v/100)"
}
func money(_ v:Int64)->String {cash(Decimal(v))}
func days(_ n:Int)->String { "\(n) day" + (n==1 ? "":"s") }
let tones = ["Friendly","Firm","Final"]
struct Event:Codable,Identifiable,Equatable {
    var id = UUID()
    var day = Day.today
    var amount:Int64 = 0
    var tone = "Friendly"
}
struct Invoice:Codable,Identifiable,Equatable {
    var id = UUID()
    var client = "", number = ""
    var amount:Int64 = 0
    var issued = Day.today, terms = 30
    var history:[Event]? = []
    var events:[Event] {history ?? []}
    var due:Int {issued+terms}
    var remaining:Int64 {events.reduce(amount){$0-$1.amount}}
    var duration:Int? { remaining == 0 ? events.filter{$0.amount>0}.map(\.day).max().map{$0-issued}:nil }
    var key:String {client.lowercased()}
    func bucket(_ now:Int)->Int {
        switch now-due { case ...0:return 0; case ...30:return 1; case ...60:return 2; default:return 3 }
    }
    func status(_ now:Int)->String {
        if remaining==0 {return "Paid"}
        if now==due {return "Due today"}
        return now>due ? days(now-due)+" late":"Due in "+days(due-now)
    }
    var valid:Bool {
        guard (1...999_999_999_999_999).contains(amount), (-300000...2000000).contains(issued),
              (0...36500).contains(terms), !client.isEmpty,!number.isEmpty,
              Set(events.map(\.id)).count == events.count else {return false}
        var left = amount
        for e in events {
            guard (issued...2000000).contains(e.day), e.amount>=0,e.amount<=left,tones.contains(e.tone) else {return false}
            left -= e.amount
        }
        return true
    }
    func message(_ tone:String,_ now:Int)->String {
        let action:String
        if now < due {
            action = tone=="Friendly" ? "Could you please confirm that payment is scheduled? Thank you!" : tone=="Firm" ? "Please confirm payment will arrive by the due date." : "This is a final reminder ahead of the due date. Please arrange payment by \(Day.label(due))."
        } else {
            action = tone=="Friendly" ? "Could you please confirm when payment will arrive? Thank you!" : tone=="Firm" ? "Please arrange payment promptly and confirm the transfer date." : "This is my final reminder. Please settle the balance immediately or contact me today."
        }
        let balance = remaining == amount ? "" : " Thank you for paying \(money(amount-remaining)). The remaining balance is \(money(remaining))."
        let late = now>due ? " It is \(status(now))." : ""
        return "Hello \(client),\n\nInvoice #\(number) issued \(Day.label(issued)) for \(money(amount)) \(now>due ? "was":"is") due \(Day.label(due)).\(balance)\(late)\n\n"+action
    }
}
struct Draft:Codable {
    var invoice:Invoice
    var amount:String, terms:String
    var event:Event?
    init(_ i:Invoice, _ e:Event? = nil) {
        invoice=i
        event=e
        amount=(e?.amount ?? i.amount)>0 ? entry(e?.amount ?? i.amount):""
        terms=String(i.terms)
    }
}
struct Book:Codable {
    var invoices:[Invoice]=[]
    var alerts:Bool? = true
    var draft:Draft?
    var version:Int? = 1
    func open(_ paid:Bool=false)->[Invoice] {invoices.filter{($0.remaining==0)==paid}.sorted{$0.due<$1.due}}
    func total(_ now:Int)->Decimal {invoices.reduce(Decimal(0)){$0+($1.due<now ? Decimal($1.remaining):0)}}
    func average(_ i:Invoice)->String {
        let list=invoices.filter{$0.key==i.key}.compactMap(\.duration)
        guard !list.isEmpty else {return "No paid invoices"}
        return days(Int((Double(list.reduce(0,+))/Double(list.count)).rounded()))+" to pay on average"
    }
    func encode() throws ->String {String(decoding:try JSONEncoder().encode(self),as:UTF8.self)}
    static func read(_ s:String)throws->Book {
        let b=try JSONDecoder().decode(Book.self,from:Data(s.utf8))
        if let draft=b.draft {
            guard (-300000...2000000).contains(draft.invoice.issued),(-300000...2000000).contains(draft.event?.day ?? 0), draft.event == nil || b.invoices.contains(draft.invoice) else {throw CocoaError(.fileReadCorruptFile)}
        }
        guard (b.version ?? 0)<=1,b.invoices.allSatisfy(\.valid),Set(b.invoices.map(\.id)).count==b.invoices.count else {throw CocoaError(.fileReadCorruptFile)}
        return b
    }
    static func sample(_ now:Int)->Book {
        Book(invoices:[Invoice(client:"Cove",number:"099",amount:72000,issued:now-60,history:[Event(day:now-42,amount:72000)]),Invoice(client:"Fern Studio",number:"104",amount:180000,issued:now-103,history:[Event(day:now-40,amount:30000)]),Invoice(client:"Paper Mill",number:"108",amount:62500,issued:now-72),Invoice(client:"Ochre",number:"112",amount:35000,issued:now-37),Invoice(client:"Cove",number:"116",amount:92000,issued:now-18)])
    }
}
@MainActor final class Ledger:ObservableObject {
    static let shared=Ledger()
    @Published var book=Book()
    @Published var state="Loading"
    @Published var warning=""
    @Published var alertError=false
    @Published var release:Release?
    func unpin(_ invoice:Invoice) {
        let motion=Release(invoice:invoice, before:book.open())
        release=motion
        Task {
            try? await Task.sleep(for:.milliseconds(1650))
            if release?.start==motion.start { release=nil }
        }
    }
    @Published var today=Day.today
    private var writing=false, dirty=false
    private var saved=Book()
    private var observer:AnyCancellable?
    init(){
        observer=NotificationCenter.default.publisher(for:.NSCalendarDayChanged).sink { [weak self] _ in Task { @MainActor in self?.today=Day.today } }
        load()
    }
    func load(){
        state="Loading"
        Task {
            do {
                if let s=try await DM.storageGet("clothesline"){ book=try Book.read(s) }
                saved=book
                state=""
                await reconcile(Book(),book, startup:true)
            } catch {state="Read error"}
        }
    }
    func update(_ b:Book){
        book=b
        dirty=true
        guard !writing else{return}
        writing=true
        Task {
            defer {writing=false}
            while dirty {
                dirty=false
                let next=book
                do {
                    try await DM.storageSet("clothesline",try next.encode())
                    warning=""
                    let old=saved
                    saved=next
                    if old.invoices != next.invoices || old.alerts != next.alerts { await reconcile(old,next) }
                } catch {warning="Unsaved changes • Storage unavailable or full";break}
            }
        }
    }
    func reconcile(_ old:Book,_ new:Book, startup:Bool=false) async {
        func scheduled(_ b:Book)->[UUID:Int] {
            guard b.alerts != false else{return [:]}
            return Dictionary(uniqueKeysWithValues:b.open().filter{$0.due>=Day.today}.map{($0.id,$0.due)})
        }
        let a=scheduled(old), b=scheduled(new)
        var failed=false
        for id in Set(a.keys).union(b.keys) where a[id] != b[id] {
            do {
                let key="invoice-"+id.uuidString
                if a[id] != nil {try await DM.cancelNotification(id:key)}
                if let d=b[id] {
                    let when=Day.date(d)
                    if when>Date() {try await DM.scheduleNotification(id:key,title:"Overdue Clothesline",body:"An invoice is due today.",at:when)}
                    else if !startup {try await DM.notify(title:"Overdue Clothesline",body:"An invoice is due today.",sound:false)}
                }
            } catch {failed=true}
        }
        if a != b {alertError=failed}
    }
}
