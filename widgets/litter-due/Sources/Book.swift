import SwiftUI
import DockMagicKit
import Combine

var farmCal: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.locale = Locale(identifier:"en_US")
    return c
}
func shift(_ d: Date,_ n:Int)->Date { farmCal.date(byAdding:.day,value:n,to:d) ?? d }
func days(_ a:Date,_ b:Date)->Int {
    farmCal.dateComponents([.day], from:farmCal.startOfDay(for:a),to:farmCal.startOfDay(for:b)).day ?? 0
}
func label(_ d:Date,_ pattern:String = "MMM d, yyyy")->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = pattern
    return f.string(from:d)
}
enum Kind:String,Codable,CaseIterable {
    case goat, rabbit, dog, cat, sheep, cattle, horse
    var term:Int {
        switch self {
        case .goat:return 150
        case .rabbit:return 31
        case .dog:return 63
        case .cat:return 65
        case .sheep:return 147
        case .cattle:return 283
        case .horse:return 340
        }
    }
    var spread:Int { term > 300 ? 14 : term > 200 ? 10 : term > 100 ? 5 : term == 31 ? 2 : 3 }
}
struct Entry:Identifiable,Codable,Equatable {
    var id = UUID()
    var name = ""
    var kind = Kind.goat
    var mating = Date()
    var estimate:Date?
    var birth:Date?
    var young = ""
    var notes = ""
    var remind:Bool?
    var due:Date { estimate ?? shift(mating,kind.term) }
    var alarm:Date? {
        guard birth == nil, remind == true else { return nil }
        return farmCal.date(bySettingHour:9,minute:0,second:0,of:shift(due,-7))
    }
    var mother:String { kind.rawValue+" / "+name.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() }
    var window:String {
        label(shift(due,-kind.spread),"MMM d")+" – "+label(shift(due,kind.spread),"MMM d")
    }
    func problem(_ now:Date)->String? {
        if name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return "Enter the mother’s name." }
        if days(mating,due)<=0 { return "Choose a due date after mating." }
        if let birth {
            if days(mating,birth)<0 || days(birth,now)<0 { return "Birth must be between mating and today." }
            guard !young.isEmpty, young.allSatisfy({$0.isASCII && $0.isNumber}), Int(young) != nil else {return "Enter a whole number of young, including zero."}
        }
        return nil
    }
    func progress(_ now:Date)->Double {
        min(1,max(0,Double(days(mating,now))/Double(max(1,days(mating,due)))))
    }
    func count(_ now:Date)->String {
        let n = days(now,due)
        if n == 0 { return "Today" }
        return "\(abs(n)) day"+(abs(n)==1 ? "" : "s")+(n<0 ? " late":"")
    }
}
struct Ledger:Codable {
    var rows:[Entry] = []
    var draft:Entry?
    var alarms:[String:Date]? 
    var next:[Entry] { rows.filter{$0.birth == nil}.sorted{$0.due<$1.due} }
    mutating func commit(_ now:Date) {
        guard var e=draft,e.problem(now)==nil else{return}
        e.name=e.name.trimmingCharacters(in:.whitespacesAndNewlines)
        if e.birth != nil { e.young=Int(e.young).map(String.init) ?? e.young; e.remind=false }
        rows.removeAll{$0.id==e.id}
        rows.append(e)
        draft=nil
    }
    func encoded() throws ->String {
        let data=try JSONEncoder().encode(self)
        guard data.count<500000 else {throw CocoaError(.fileWriteOutOfSpace)}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ s:String)throws->Ledger {
        let decoder=JSONDecoder(), data=Data(s.utf8)
        let result:Ledger
        if let old=try? decoder.decode([Entry].self,from:data) {result=Ledger(rows:old)}
        else { result=try decoder.decode(Self.self,from:data) }
        guard Set(result.rows.map(\.id)).count == result.rows.count,
              (result.rows+[result.draft].compactMap{$0}).allSatisfy({ e in
                  [e.mating,e.birth,e.estimate].compactMap{$0}.allSatisfy{abs($0.timeIntervalSince1970)<253402300800}
              }) else {throw CocoaError(.fileReadCorruptFile)}
        return result
    }
}
final class Book:ObservableObject {
    static let shared=Book()
    @Published var ledger=Ledger()
    @Published var status="Opening"
    @Published var warning=""
    @Published var today=Date()
    private var bag=Set<AnyCancellable>()
    private var writing=false, dirty=false, reconcile=false
    init(){
        for event in [Notification.Name.NSCalendarDayChanged, Notification.Name.NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink{[weak self] _ in
                self?.today=Date()
                self?.save(true)
            }.store(in:&bag)
        }
        load()
    }
    func load(){
        status="Opening"
        Task { @MainActor in
            do {
                if let s=try await DM.storageGet("litter") {ledger=try Ledger.read(s)}
                status=""
                save(true)
            } catch { status="Read error" }
        }
    }
    func save(_ sync:Bool=false){
        guard status.isEmpty else{return}
        dirty=true
        reconcile = reconcile || sync
        guard !writing else{return}
        writing=true
        Task { @MainActor in
            defer {writing=false}
            while dirty {
                dirty=false
                do {try await DM.storageSet("litter",ledger.encoded())}
                catch {warning="Unsaved • Check storage or shorten notes."; return}
                if warning.hasPrefix("Unsaved"){warning=""}
                if reconcile {
                    reconcile=false
                    await reminders()
                }
            }
        }
    }
    @MainActor func reminders() async {
        warning=""
        let now=Date()
        var planned=ledger.alarms ?? [:]
        let wanted=ledger.next.filter{($0.alarm ?? .distantPast)>now}
        for (key,date) in planned where !wanted.contains(where:{$0.id.uuidString==key && $0.alarm==date}) {
            do {
                if date>now {try await DM.cancelNotification(id:key)}
                planned[key]=nil
            } catch {warning="Couldn’t cancel an old reminder."}
        }
        for e in wanted {
            let key=e.id.uuidString
            guard let d=e.alarm,d.timeIntervalSince(now)<30*86400,planned[key] != d else{continue}
            do {
                try await DM.scheduleNotification(id:key,title:"Litter Due",body:"\(e.name) is due in one week.",at:d)
                planned[key]=d
            } catch {warning="Reminder off • Check notifications or limits."}
        }
        if planned != (ledger.alarms ?? [:]) {ledger.alarms=planned; dirty=true}
    }
}

extension Entry {
    var span:Int {max(1,days(mating,due))}
}
struct BarnMonth {
    let first:Date
    let gap:Int
    let count:Int
    var marks:[Int:[Entry]]=[:]
    var shaded=Set<Int>()
    init(_ date:Date,offset:Int,entries:[Entry]) {
        let start=farmCal.dateInterval(of:.month,for:date)?.start ?? date
        first=farmCal.date(byAdding:.month,value:offset,to:start) ?? start
        gap=farmCal.component(.weekday,from:first)-1
        count=farmCal.range(of:.day,in:.month,for:first)?.count ?? 30
        for e in entries where e.birth==nil {
            let day=days(first,e.due)+1
            if (1...count).contains(day){marks[day,default:[]].append(e)}
            let lo=max(1,day-e.kind.spread),hi=min(count,day+e.kind.spread)
            if lo<=hi {shaded.formUnion(lo...hi)}
        }
    }
}
