import SwiftUI
import DockMagicKit
import Combine

var civil: Calendar { Calendar(identifier:.gregorian) }
func day(_ date: Date) -> Int {
    var utc = civil
    utc.timeZone = TimeZone(secondsFromGMT:0) ?? .current
    return Int((utc.date(from:civil.dateComponents([.year,.month,.day], from:date)) ?? date).timeIntervalSince1970 / 86400)
}
func dateOf(_ n:Int) -> Date {
    var utc = civil
    utc.timeZone = TimeZone(secondsFromGMT:0) ?? .current
    let d = Date(timeIntervalSince1970:Double(n)*86400)
    return civil.date(from:utc.dateComponents([.year,.month,.day],from:d)) ?? d
}
func month(_ d:Date, _ shift:Int=0) -> Date {
    let start = civil.dateInterval(of:.month,for:d)?.start ?? d
    return civil.date(byAdding:.month,value:shift,to:start) ?? start
}
func stamp(_ n:Int, _ pattern:String="d MMM yyyy")->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_GB")
    f.dateFormat = pattern
    return f.string(from:dateOf(n))
}
func num(_ x:Double)->String {
    if x > 0 && x < 0.005 {return "<0.01"}
    return x.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
}
func cash(_ x:Double)->String { "£"+x.formatted(.number.grouping(.never).precision(.fractionLength(2))) }
func amount(_ raw:String, locale:Locale = .current)->Double? {
    let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
    let parts = s.components(separatedBy:locale.decimalSeparator ?? ".")
    let groups = (parts.first ?? "").components(separatedBy:locale.groupingSeparator ?? ",")
    guard parts.count<=2, groups.count==1 || ((groups.first?.count ?? 0)<=3 && groups.dropFirst().allSatisfy{$0.count==3}),
          groups.allSatisfy({!$0.isEmpty}), (parts.count==1 || (1...6).contains(parts.last?.count ?? 0)) else{return nil}
    let digits = groups.joined()
    let fract = parts.count==2 ? parts[1] : "0"
    guard (digits+fract).allSatisfy({$0.isASCII && $0.isNumber}),let x=Double(digits+"."+fract), x<=1000000 else{return nil}
    return x
}
let fuels=["Electricity","Gas","Water"]
let units=["kWh","m³","m³"]
struct Entry:Codable,Identifiable {
    var id=UUID()
    var when:Int
    var value:Int
    var roll:Int? = nil
}
struct Meter:Codable {
    var readings=[Entry]()
    var alerts:Bool?
    var price:Double?
    var standing:Double?
    func delta(_ a:Entry,_ b:Entry)->Int? {
        if let r=b.roll {
            guard r>a.value,r>b.value,r<=1000000000000,b.value<a.value else{return nil}
            return r-a.value+b.value
        }
        return b.value>=a.value ? b.value-a.value : nil
    }
    func valid(_ list:[Entry])->Bool {
        guard list.first?.roll==nil,list.allSatisfy({(0...999999999999).contains($0.value) && (-25567...2932896).contains($0.when)}) else{return false}
        return zip(list,list.dropFirst()).allSatisfy{a,b in a.when<b.when && delta(a,b) != nil}
    }
    mutating func change(_ id:UUID?,_ replacement:Entry?,today:Int)->String? {
        var list=readings.filter{$0.id != id}
        if var e=replacement {
            guard e.when<=today,!list.contains(where:{$0.when==e.when}) else{return "Choose a past or current date without a reading."}
            e.id=id ?? e.id
            list.append(e)
            list.sort{$0.when<$1.when}
        }
        if !list.isEmpty {list[0].roll=nil}
        if replacement==nil, let id, let index=readings.firstIndex(where:{$0.id==id}),index>0,index<list.count {
            if list[index].value>=list[index-1].value {list[index].roll=nil}
            else if list[index].roll==nil {list[index].roll=readings[index].roll}
        }
        guard valid(list) else{return "Check the order and rollover limits of adjacent readings."}
        readings=list
        return nil
    }
    var rate:Double? {
        guard readings.count>=2,let b=readings.last else{return nil}
        let a=readings[readings.count-2]
        guard let diff=delta(a,b),b.when>a.when else{return nil}
        return Double(diff)/Double(b.when-a.when)
    }
    func forecast(_ now:Date)->Double? {
        guard let rate,let price,let standing else{return nil}
        return (rate*price+standing)*Double(day(month(now,1))-day(month(now)))
    }
    func usage(_ start:Int,_ end:Int)->Double? {
        guard let first=readings.first,let last=readings.last,first.when<=start,last.when>=end,end>start else{return nil}
        var total=0.0
        for (a,b) in zip(readings,readings.dropFirst()) where b.when>start && a.when<end {
            guard let diff=delta(a,b) else{return nil}
            total += Double(diff)*Double(min(end,b.when)-max(start,a.when))/Double(b.when-a.when)
        }
        return total
    }
    func monthlyUsage(_ offset:Int, now:Date, previousYear:Bool=false)->Double? {
        let shift=offset-(previousYear ? 12:0)
        let start=day(month(now,shift))
        var end=day(month(now,shift+1))
        if offset==0 {
            guard let last=readings.last else{return nil}
            let elapsed=min(day(now),last.when)-day(month(now))
            guard elapsed>0 else{return nil}
            end=min(end,start+elapsed)
        }
        return usage(start,end)
    }
    func due(_ now:Date)->Int? {
        guard let last=readings.last,let next=civil.date(byAdding:.month,value:1,to:dateOf(last.when)) else{return nil}
        return day(next)
    }
}
struct Home:Codable,Identifiable {
    var id=UUID()
    var name:String
    var meters=[Meter(),Meter(),Meter()]
}
struct Ledger:Codable {
    var homes=[Home]()
    var selected:UUID?
    var fuel=0
    var draft:String?
    var price:String?
    var charge:String?
    var when:Int?
    var editing:UUID?
    var rollover:Bool?
    var digits:Int?
    var property:String?
    var rename:Bool?
    var version:Int?=1
    var home:Home? {homes.first{$0.id==selected} ?? homes.first}
    var meter:Meter {home?.meters[fuel] ?? Meter()}
    mutating func clear() {
        draft=nil;price=nil;charge=nil;when=nil;editing=nil;rollover=nil;digits=nil
    }
    mutating func set(_ m:Meter) {
        if let i=homes.firstIndex(where:{$0.id==home?.id}) {homes[i].meters[fuel]=m}
    }
    static func decode(_ s:String)throws->Ledger {
        let b=try JSONDecoder().decode(Self.self,from:Data(s.utf8))
        guard (b.version ?? 0)<=1, fuels.indices.contains(b.fuel),(1...12).contains(b.digits ?? 5),
              (-25567...2932896).contains(b.when ?? 0),
              Set(b.homes.map(\.id)).count==b.homes.count,
              b.homes.allSatisfy({$0.meters.count==3 && $0.meters.allSatisfy{ $0.valid($0.readings) && Set($0.readings.map(\.id)).count==$0.readings.count && (0...1000000).contains($0.price ?? 0) && (0...1000000).contains($0.standing ?? 0) }}) else{throw CocoaError(.fileReadCorruptFile)}
        return b
    }
    static let sampleID=UUID()
    static func sample(_ state:PreviewState?)->Ledger {
        var b=Ledger()
        guard state != .empty && state != .failed && state != .loading else{return b}
        var h=Home(id:sampleID,name:"Flat")
        let n=day(Date())-20
        var m=Meter(price:0.24,standing:0.5)
        for i in -5...15 {m.readings.append(Entry(when:n-450+i*30,value:8200+i*310+[0,90,160,30,-80][(i+5)%5]))}
        m.readings.append(Entry(when:n+20,value:13100))
        h.meters[0]=m;b.homes=[h];return b
    }
}
@MainActor final class Store:ObservableObject {
    static let shared=Store()
    @Published var book=Ledger() {didSet {if ready {save()}}}
    @Published var ready=false
    @Published var failed=false
    @Published var unsaved=false
    @Published var today=Date()
    private var pending:String?
    private var busy=false
    private var revision=0
    private var observer:AnyCancellable?
    init(){
        observer=NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink{[weak self] _ in self?.today=Date()}
        load()
    }
    func load(){
        failed=false
        Task {
            do {
                if let s=try await DM.storageGet("ledger"){book=try Ledger.decode(s)}
                today=Date();ready=true;syncAlerts()
            }catch{failed=true}
        }
    }
    @Published var spin=0
    @Published var alertError=false
    private var scheduled=[String:Reminder]()
    private var syncing=false
    private var again=false
    func syncAlerts(){
        if syncing {again=true;return}
        syncing=true
        Task {
            repeat {
                again=false
                let desired=book.reminders(at:Date())
                var failed=false
                for key in Set(scheduled.keys).subtracting(desired.keys) {
                    do {
                        try await DM.cancelNotification(id:key)
                        scheduled[key]=nil
                    }catch{failed=true}
                }
                for (key,item) in desired where scheduled[key] != item {
                    do {
                        if scheduled[key] != nil {
                            try await DM.cancelNotification(id:key)
                            scheduled[key]=nil
                        }
                        try await DM.scheduleNotification(id:key,title:"Meter Book",body:item.body,at:item.date)
                        scheduled[key]=item
                    }catch{failed=true}
                }
                alertError=failed
            }while again
            syncing=false
        }
    }
    func save(){
        revision &+= 1
        guard let data=try? JSONEncoder().encode(book),data.count<510000 else{unsaved=true;pending=nil;return}
        pending=String(decoding:data,as:UTF8.self)
        guard !busy else{return}
        busy=true
        Task {
            while let s=pending {
                let saving=revision
                pending=nil
                do {try await DM.storageSet("ledger",s);if saving==revision {unsaved=false}}
                catch{unsaved=true}
            }
            busy=false
        }
    }
}

struct Reminder:Equatable {
    let date:Date
    let body:String
}
extension Ledger {
    func reminders(at now:Date)->[String:Reminder] {
        var result=[String:Reminder]()
        for home in homes {
            for (index,meter) in home.meters.enumerated() where meter.alerts != false {
                guard let due=meter.due(now),
                      let date=civil.date(bySettingHour:9,minute:0,second:0,of:dateOf(due)),date>now else{continue}
                let key="meter-\(home.id.uuidString)-\(index)"
                result[key]=Reminder(date:date,body:"Take the \(fuels[index].lowercased()) reading for \(home.name).")
            }
        }
        return result
    }
}
