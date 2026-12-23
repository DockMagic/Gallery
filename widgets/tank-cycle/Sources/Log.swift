import DockMagicKit
import SwiftUI
import Combine

let names = ["Ammonia","Nitrite","Nitrate","pH","Water change"]
func number(_ raw:String, _ i:Int)->Double? {
    let s = raw.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
    guard s.allSatisfy({"0123456789.".contains($0)}), (s.split(separator:".",omittingEmptySubsequences:false).last?.count ?? 0) <= (s.contains(".") ? 4 : Int.max),
          let n = Double(s), n.isFinite, n >= 0, n <= [1000000,1000000,1000000,14,100][i], i != 4 || n > 0 else {return nil}
    return n
}
func fmt(_ v:Double)->String {v.formatted(.number.locale(Locale(identifier:"en_US")).grouping(.never).precision(.fractionLength(0...4)))}
func days(_ a:Date,_ b:Date)->Int {
    let cal = Calendar.current
    return cal.dateComponents([.day],from:cal.startOfDay(for:a),to:cal.startOfDay(for:b)).day ?? 0
}
struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var values:[Double]
    var test:Bool {values.count == 4}
    var valid:Bool {
        (test || values.count == 1) && values.enumerated().allSatisfy { number(fmt($1),test ? $0 : 4) == $1 } && abs(date.timeIntervalSince1970)<1e11
    }
}
struct Draft:Codable,Equatable {
    var kind:String
    var id:UUID?
    var date = Date()
    var fields:[String] = []
    var repeatRule: RepeatRule?
    var parsed:[Double]? {
        let nums = fields.enumerated().compactMap { number($1,kind == "Change" ? 4 : $0) }
        return nums.count == fields.count ? nums : nil
    }
}
struct Book:Codable,Equatable {
    var entries:[Entry] = []
    var targets:[[Double]]?
    var alarms:[Int]?
    var draft:Draft?
    var schedules:[RepeatRule]?
    var rules:[RepeatRule] {schedules ?? [RepeatRule(),RepeatRule()]}
    var sorted:[Entry] { entries.sorted{$0.date < $1.date} }
    var tests:[Entry] {sorted.filter(\.test)}
    var change:Entry? {sorted.last{!$0.test}}
    var ranges:[[Double]] {targets ?? Array(repeating:[],count:4)}
    var times:[Int] {alarms ?? [-1,-1]}
    var cycle:(String,Int) {
        var a=false, b=false, count=0
        var previous:Date?
        var blocked:Date?
        for e in tests {
            let v=e.values
            a = a || v[0]>0
            b = b || v[1]>0
            if count >= 7 && v[0] == 0 && v[1] == 0 {continue}
            if !a || !b || v[0]>0 || v[1]>0 || v[2]==0 {
                count=0
                blocked=e.date
            } else if blocked.map({days($0,e.date) != 0}) ?? true {
                let gap=previous.map{days($0,e.date)} ?? 2
                count = gap==1 ? count+1 : gap==0 ? count : 1
            }
            previous=e.date
        }
        return (count>=7 ? "Cycled" : b ? "Middle" : a ? "Starting" : "Waiting",count)
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s:String?) throws -> Book {
        guard let s else{return Book()}
        let data=Data(s.utf8)
        let book:Book
        if let old=try? JSONDecoder().decode([Entry].self,from:data){book=Book(entries:old)}
        else {book=try JSONDecoder().decode(Book.self,from:data)}
        guard book.rules.count==2,book.rules.allSatisfy({$0.valid}),book.draft?.repeatRule?.valid != false,book.entries.allSatisfy(\.valid),Set(book.entries.map(\.id)).count==book.entries.count,
              book.ranges.count==4,book.times.count==2,book.times.allSatisfy({(-1...1439).contains($0)}) else {throw Failure.invalid}
        for (i,r) in book.ranges.enumerated() where !r.isEmpty {
            guard r.count==2,r[0]<=r[1],r.allSatisfy({number(fmt($0),i)==$0}) else {throw Failure.invalid}
        }
        if let d=book.draft {
            guard ["Test":4,"Change":1,"Targets":8,"Test reminder":0,"Change reminder":0][d.kind]==d.fields.count,abs(d.date.timeIntervalSince1970)<1e11 else {throw Failure.invalid}
        }
        return book
    }
    enum Failure:Error {case invalid}
    static var sample:Book {
        let rows:[[Double]]=[[1,0,0,7],[2,0.25,0,7.3],[1,1,5,7.2],[0.5,2,10,7.6],[0,1,15,7.4],[0,0.25,20,7.2]]
        return Book(entries:rows.enumerated().map{Entry(date:Date().addingTimeInterval(Double([-10,-9,-6,-5,-2,0][$0])*86400),values:$1)}+[Entry(date:Date().addingTimeInterval(-259200),values:[25])],targets:[[0,0.25],[0,0.5],[10,30],[6.8,7.6]])
    }
}
struct RepeatRule:Codable,Equatable {
    var weekday=0
    var interval=1
    var anchor=Date()
    static let weekdays=["Every day","Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
    var valid:Bool {(0...7).contains(weekday) && (1...28).contains(interval) && abs(anchor.timeIntervalSince1970)<1e11}
    var daily:Bool {weekday==0 && interval==1}
    var label:String {weekday>0 ? "Every "+Self.weekdays[weekday] : daily ? "Every day":"Every \(interval) days"}
    func upcoming(_ minutes:Int,after now:Date)->[Date] {
        let calendar=Calendar.current
        var result=[Date]()
        for offset in 0...30 {
            guard let day=calendar.date(byAdding:.day,value:offset,to:now),
                  let time=calendar.date(bySettingHour:minutes/60,minute:minutes%60,second:0,of:day),
                  time>now,time.timeIntervalSince(now)<30*86400 else {continue}
            let delta=days(anchor,day)
            if weekday>0 ? calendar.component(.weekday,from:day)==weekday : (delta>=0 && delta%interval==0) {
                result.append(time)
                if result.count==4 {break}
            }
        }
        return result
    }
}
@MainActor final class Journal:ObservableObject {
    static let shared=Journal()
    @Published var book=Book()
    @Published var state="Loading"
    @Published var notice=""
    @Published var testEvent:UUID?
    @Published var today=Date()
    private var saving=false
    private var pending=false
    private var observer:AnyCancellable?
    init(){
        observer=NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink{[weak self] _ in self?.today=Date();self?.refill()}
        Task{await load()}
    }
    func load() async {
        guard state != "" else{return}
        state="Loading"
        do {book=try Book.read(try await DM.storageGet("tank")); state="";refill()}
        catch {state="Read error"}
    }
    func update(_ next:Book){
        guard state.isEmpty else{return}
        book=next
        pending=true
        guard !saving else{return}
        saving=true
        Task {
            while pending {
                pending=false
                do { try await DM.storageSet("tank",try book.encode());notice="" }
                catch {notice="Unsaved · Retry"}
            }
            saving=false
        }
    }
    @Published var alarmError=""
    @Published var busy=false
    private var queue=[String:Date]()
    private func schedule(_ i:Int,_ minutes:Int,_ rule:RepeatRule,refilling:Bool=false) async throws {
        let key="tank-\(i)"
        let message=i==0 ? "Time to test your water." : "Water change reminder"
        if minutes>=0 && rule.daily {
            try await DM.scheduleDailyNotification(id:key,title:"Tank Cycle",body:message,hour:minutes/60,minute:minutes%60)
        }
        let dates=minutes>=0 && !rule.daily ? rule.upcoming(minutes,after:Date()) : []
        var used=Set<Int>()
        for date in dates {
            if let slot=(0..<4).first(where:{queue["\(key)-\($0)"]==date}) {
                used.insert(slot)
            }
        }
        for date in dates where !queue.contains(where:{$0.key.hasPrefix(key+"-") && $0.value==date}) {
            guard let slot=(0..<4).first(where:{!used.contains($0)}) else {continue}
            let id="\(key)-\(slot)"
            try await DM.scheduleNotification(id:id,title:"Tank Cycle",body:message,at:date)
            queue[id]=date
            used.insert(slot)
        }
        if !refilling && book.times[i]>=0 && book.rules[i].daily && (minutes<0 || !rule.daily) {
            try await DM.cancelNotification(id:key)
        }
        if !book.rules[i].daily {
            for slot in 0..<4 where !used.contains(slot) {
                let id="\(key)-\(slot)"
                if !refilling || queue[id] == nil || (queue[id] ?? .distantPast)>Date() {
                    try await DM.cancelNotification(id:id)
                }
                queue[id]=nil
            }
        }
    }
    func refill(){
        guard state.isEmpty,!busy else{return}
        busy=true
        Task {
            defer {busy=false}
            for i in 0..<2 where book.times[i]>=0 && !book.rules[i].daily {
                do {try await schedule(i,book.times[i],book.rules[i],refilling:true)}
                catch {alarmError="Could not refresh reminders. Check notification access and save again."}
            }
        }
    }
    func alarm(_ i:Int,_ minutes:Int,_ rule:RepeatRule=RepeatRule()){
        guard !busy,state.isEmpty else{return}
        busy=true
        Task {
            defer {busy=false}
            do {
                try await schedule(i,minutes,rule)
                var next=book
                var times=next.times
                times[i]=minutes
                next.alarms=times
                var rules=next.rules
                rules[i]=rule
                next.schedules=rules
                next.draft=nil
                update(next)
                alarmError=""
            } catch {alarmError="Could not finish scheduling. Check notification access and retry."}
        }
    }
}
