import SwiftUI
import Combine
import DockMagicKit

let months = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".components(separatedBy:" ")
struct Day: Codable, Comparable, Hashable {
    var raw: Int
    static var cal: Calendar {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }
    init(_ date: Date = Date()) {
        let c = Self.cal.dateComponents([.year,.month,.day], from: date)
        raw = (c.year ?? 2000)*10000 + (c.month ?? 1)*100 + (c.day ?? 1)
    }
    init(_ y:Int,_ m:Int,_ d:Int) { raw = y*10000+m*100+d }
    var year:Int { raw/10000 }
    var month:Int { raw/100%100 }
    var day:Int { raw%100 }
    var date:Date { Self.cal.date(from:DateComponents(year:year,month:month,day:day,hour:12)) ?? Date() }
    var valid:Bool { (19000101...99991231).contains(raw) && Day(date)==self }
    var label:String { "\(months[month-1]) \(day), \(year)" }
    func shift(_ n:Int)->Day { Day(Self.cal.date(byAdding:.month,value:n,to:date) ?? date) }
    static func <(a:Day,b:Day)->Bool { a.raw < b.raw }
}
struct Job: Codable, Identifiable {
    var id = UUID()
    var name:String
    var first:Day
    var interval:Int
    var seasonal:Bool = false
    func due(_ last:Day?)->Day {
        guard let last else {return first}
        if !seasonal {return last.shift(interval)}
        // Treat late December work logged in January as the previous season.
        let delta = last.month - first.month
        let year = last.year + (delta < -6 ? -1 : delta > 6 ? 1 : 0)
        let anchor = max(first.year,year + interval/12)
        return Day(anchor,first.month,min(first.day,Day.cal.range(of:.day,in:.month,for:Day(anchor,first.month,1).date)?.count ?? 28))
    }
}
struct Record:Codable,Identifiable {
    var id = UUID()
    var job:UUID
    var name:String
    var date:Day
    var cents:Int
    var note:String
}
func money(_ n:Int)->String {
    "$\(n/100)." + String(format:"%02d",n%100)
}
func cost(_ input:String, locale:Locale = .current)->Int? {
    var s = input.trimmingCharacters(in:.whitespacesAndNewlines)
    if s.isEmpty { return 0 }
    guard s.utf8.count <= 24 else {return nil}
    let group = locale.groupingSeparator ?? ","
    let decimal = locale.decimalSeparator ?? "."
    if !group.isEmpty && s.contains(group) && (s.contains(decimal) || s.components(separatedBy:group).last?.count == 3) {
        let parts = (s.components(separatedBy:decimal).first ?? "").components(separatedBy:group)
        guard parts.count>1,(1...3).contains(parts.first?.count ?? 0),parts.dropFirst().allSatisfy({$0.count==3}),s.components(separatedBy:decimal).last?.contains(group) != true || !s.contains(decimal) else {return nil}
        s = s.replacingOccurrences(of:group,with:"")
    }
    let p = s.replacingOccurrences(of:",",with:".").components(separatedBy:".")
    guard p.count<=2,p.allSatisfy({!$0.isEmpty && $0.utf8.allSatisfy{(48...57).contains($0)}}),
          let whole=Int(p[0]),whole<=999999999 else{return nil}
    let f=p.count==2 ? p[1] : ""
    guard f.count<=2 else{return nil}
    return whole*100 + (Int((f+"00").prefix(2)) ?? 0)
}
struct Draft:Codable {
    var job:Job
    var record:Record? = nil
    var amount=""
    var note=""
    var when:Day = Day()
    var every="1"
    var logging=false
    init(_ j:Job, logging:Bool=false, record:Record?=nil) {
        job=j; self.logging=logging; self.record=record
        every=String(j.seasonal ? j.interval/12 : j.interval)
        if let r=record {amount=String(money(r.cents).dropFirst()); note=r.note; when=r.date}
    }
    var edited:Job? {
        var j=job
        j.name=j.name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !j.name.isEmpty,let n=Int(every),(1...(j.seasonal ? 100 : 1200)).contains(n) else{return nil}
        j.interval=n*(j.seasonal ? 12 : 1)
        return j
    }
}
struct Entry:Identifiable {
    let job:Job
    let due:Day
    var id:UUID {job.id}
    func status(_ today:Day)->String {
        due == today ? "Due today" : (due<today ? "Overdue" : "Due") + " · " + due.label
    }
}
struct Book:Codable {
    var jobs=[Job]()
    var records=[Record]()
    var draft:Draft?
    var version:Int? = 1
    var entries:[Entry] {
        let latest=Dictionary(grouping:records,by:\.job).mapValues{$0.map(\.date).max()}
        return jobs.map{Entry(job:$0,due:$0.due(latest[$0.id] ?? nil))}.sorted{$0.due<$1.due}
    }
    func spend(_ year:Int)->Int { records.filter{$0.date.year==year}.reduce(0){$0+$1.cents} }
    mutating func commit(_ today:Day)->Bool {
        guard let d=draft else{return false}
        if d.logging {
            guard let cents=cost(d.amount),d.when<=today,d.when.valid else{return false}
            let r=Record(id:d.record?.id ?? UUID(),job:d.job.id,name:d.job.name,date:d.when,cents:cents,note:d.note)
            records.removeAll{$0.id==r.id}; records.insert(r,at:0)
        } else {
            guard let j=d.edited,j.first.valid else{return false}
            jobs.removeAll{$0.id==j.id}; jobs.append(j)
        }
        draft=nil
        return true
    }
    enum Failure:Error { case invalid }
    func encoded() throws ->String {
        let data=try JSONEncoder().encode(self)
        guard data.count<490000 else{throw Failure.invalid}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ s:String)throws->Book {
        let data=Data(s.utf8)
        guard data.count<=524288 else{throw Failure.invalid}
        let b:Book
        if let old=try? JSONDecoder().decode([Job].self,from:data) {b=Book(jobs:old)}
        else {b=try JSONDecoder().decode(Book.self,from:data)}
        guard (b.version ?? 0)<=1,Set(b.jobs.map(\.id)).count==b.jobs.count,Set(b.records.map(\.id)).count==b.records.count,
              (b.jobs + [b.draft?.job].compactMap{$0}).allSatisfy({$0.first.valid && (1...1200).contains($0.interval) && (!$0.seasonal || $0.interval%12==0)}),
              b.records.allSatisfy({$0.date.valid && (0...99999999999).contains($0.cents)}),b.draft?.when.valid != false else {throw Failure.invalid}
        return b
    }
}
struct Finish {
    let entry:Entry
    var month:Int {entry.due.month}
}
extension Book {
    func visibleJobs(month:Int?, finish:Finish?)->[Entry] {
        let list=entries.filter{month==nil || month==$0.due.month}
        guard month==nil, let id=finish?.entry.id, let done=list.first(where:{$0.id==id}) else{return list}
        return [done]+list.filter{$0.id != id}
    }
}
final class Ledger:ObservableObject {
    static let shared=Ledger()
    @Published var book=Book()
    @Published var ready=false
    @Published var failure=false
    @Published var today=Day()
    @Published var turns=0
    @Published var finish:Finish?
    @MainActor func celebrate(_ entry:Entry) {
        turns += 1
        let turn=turns
        finish=Finish(entry:entry)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds:3_000_000_000)
            if turns==turn {finish=nil}
        }
    }
    private var bag=Set<AnyCancellable>()
    private var writing=false
    private var revision=0
    let key="upkeep-wheel"
    init(){
        Publishers.Merge(NotificationCenter.default.publisher(for:.NSCalendarDayChanged),NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)).receive(on:RunLoop.main).sink{[weak self] _ in self?.today=Day()}.store(in:&bag)
        Task { @MainActor in await load() }
    }
    @MainActor func load()async {
        failure=false
        do {
            if let s=try await DM.storageGet(key){book=try Book.read(s)}
            ready=true
        } catch {failure=true}
    }
    func update(_ b:Book){
        guard ready else{return}
        book=b; revision += 1
        if writing {return}
        writing=true
        Task { @MainActor in
            defer {writing=false}
            while true {
                let r=revision
                do {try await DM.storageSet(key,try book.encoded()); failure=false}
                catch {failure=true}
                if r==revision {break}
            }
        }
    }
}
