import SwiftUI
import DockMagicKit
import Combine

struct Mix: Codable, Equatable {
    var starter = "1", flour = "2", water = "2", temp = "24"
    static func number(_ s:String)->Double? {
        let t = s.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        guard t.count <= 16, t.allSatisfy({ "0123456789.-".contains($0) }),
              let n = Double(t), n.isFinite else { return nil }
        return n
    }
    var normalized:(Double,Double,Double)? {
        guard let s=Self.number(starter), let f=Self.number(flour), let w=Self.number(water), let t=Self.number(temp),
              [s,f,w].allSatisfy({(0.001...1000000).contains($0)}), (-20...60).contains(t) else { return nil }
        return (f/s,w/s,t)
    }
    func matches(_ other:Mix)->Bool {
        guard let (f,w,t)=normalized, let (a,b,c)=other.normalized else {return false}
        return abs(a/f-1)<=0.100000001 && abs(b/w-1)<=0.100000001 && abs(c-t)<=2
    }
    var label:String { "\(starter):\(flour):\(water)  ·  \(temp)°C" }
}
struct Feed: Identifiable, Codable, Equatable {
    var id = UUID()
    var mix:Mix
    var start:Date
    var peak:Date?
    var fall:Date?
    var done:Bool { peak != nil || fall != nil }
    func valid(_ now:Date)->Bool {
        guard mix.normalized != nil, start >= Date.distantPast, start <= now else {return false}
        if let peak, peak <= start || peak > now {return false}
        if let fall, fall <= (peak ?? start) || fall > now {return false}
        return true
    }
}
struct Forecast {
    let samples:[Double]
    init(_ records:[Feed],_ mix:Mix,before:Date) {
        samples=records.compactMap { r in
            guard let p=r.peak, p<=before, p>r.start, mix.matches(r.mix) else {return nil}
            return p.timeIntervalSince(r.start)
        }
    }
    var duration:Double? { samples.count<2 ? nil : samples.reduce(0,+)/Double(samples.count) }
    func plan(_ bake:Date)->Date? {duration.map{bake.addingTimeInterval(-$0)}}
    var need:String { "Need \(2-samples.count) more similar peak" + (samples.count==0 ? "s" : "") }
}
struct Book: Codable, Equatable {
    var version:Int? = 1
    var feeds:[Feed]=[]
    var alert:Bool? = false
    var draft:Mix? = Mix()
    var bake:Date?
    var active:Feed? { guard let first=feeds.first,!first.done else {return nil}; return first }
    var estimate:Forecast { Forecast(feeds,active?.mix ?? Mix(),before:active?.start ?? .distantPast) }
    var due:Date? { guard let f=active, let length=estimate.duration else{return nil}; return f.start.addingTimeInterval(length) }
    mutating func put(_ f:Feed,now:Date)->Bool {
        guard f.valid(now), !feeds.contains(where:{$0.id != f.id && $0.start == f.start}) else {return false}
        feeds.removeAll{$0.id==f.id}
        feeds.append(f)
        feeds.sort{$0.start>$1.start}
        return true
    }
}
struct Archive {
    private(set) var writable=false
    mutating func read(_ s:String?) throws -> Book {
        writable=false
        var b=try s.map{try JSONDecoder().decode(Book.self,from:Data($0.utf8))} ?? Book()
        guard (b.version ?? 1)==1, Set(b.feeds.map(\.id)).count==b.feeds.count,
              b.feeds.allSatisfy({$0.valid(.distantFuture)}),
              (b.bake ?? Date()) >= Date.distantPast, (b.bake ?? Date()) <= Date.distantFuture else {throw CocoaError(.fileReadCorruptFile)}
        b.feeds.sort{$0.start>$1.start}
        writable=true
        return b
    }
    func save(_ b:Book)throws->String {
        guard writable else {throw CocoaError(.fileWriteNoPermission)}
        return String(decoding:try JSONEncoder().encode(b),as:UTF8.self)
    }
}
func age(_ seconds:Double)->String {
    let h=max(0,seconds/3600)
    if h>=24 {return "\(Int(min(999999,h/24)))d"}
    if h<1 {return "\(Int(h*60))m"}
    return String(format:"%.1f",floor(h*10)/10).replacingOccurrences(of:".0",with:"")+"h"
}
func stamp(_ d:Date,day:Bool=true)->String {
    let fmt=DateFormatter()
    fmt.locale=Locale(identifier:"en_US_POSIX")
    fmt.dateFormat=day ? "MMM d, HH:mm" : "HH:mm"
    return fmt.string(from:d)
}
@MainActor final class Journal: ObservableObject {
    static let shared=Journal()
    @Published var book=Book()
    @Published var state="Loading"
    @Published var warning=""
    @Published var editing:Feed?
    private var archive=Archive()
    private var writing=false
    private var pending=false
    @Published private(set) var scheduled:Date?
    private let key="starter.book"
    init(){load()}
    func load(){
        state="Loading"
        Task {
            do {
                let raw=try await DM.storageGet(key)
                book=try archive.read(raw)
                state=""
                if book.alert == true {await sync()}
            } catch {state="Read error"}
        }
    }
    func update(_ b:Book){
        guard archive.writable,state.isEmpty else{return}
        book=b
        pending=true
        guard !writing else{return}
        writing=true
        Task {
            while pending {
                pending=false
                do {
                    try await DM.storageSet(key,archive.save(book))
                    warning=""
                    await sync()
                } catch {warning="Unsaved changes · Retry"}
            }
            writing=false
        }
    }
    private var attempted=false
    private var synced=false
    func sync() async {
        let target=book.alert == true ? book.due.flatMap{$0>Date() ? $0:nil}:nil
        if synced && target==scheduled {return}
        do {
            if let target {
                attempted=true
                try await DM.scheduleNotification(id:"starter.peak",title:"Starter Jar",body:"Expected peak now. Check your starter.",at:target)
            } else if scheduled != nil || book.alert == true || attempted {
                try await DM.cancelNotification(id:"starter.peak")
                attempted=false
            }
            scheduled=target
            synced=true
        } catch {warning="Check notification access · Retry"; synced=false}
    }
}

extension Book {
    func nextBake(at now:Date, calendar:Calendar = .current)->Date? {
        guard let bake, bake <= now else {return bake}
        let clock=calendar.dateComponents([.hour,.minute],from:bake)
        return calendar.nextDate(after:now,matching:clock,matchingPolicy:.nextTimePreservingSmallerComponents)
    }
    func alertLine(at now:Date, scheduled:Date?)->String {
        guard alert==true else{return "Peak alerts are off"}
        guard active != nil else{return "No alert scheduled · Log a new feeding"}
        guard let due else{return "No alert scheduled · "+estimate.need}
        guard due>now else{return "No alert scheduled · Expected peak has passed"}
        return scheduled==due ? "Alert scheduled for "+stamp(due):"Peak alert not yet scheduled"
    }
    func level(at now:Date)->Double {
        guard let feed=feeds.first else{return -1}
        if feed.fall != nil {return 0.13}
        if feed.peak != nil {return 1}
        let elapsed=max(0,now.timeIntervalSince(feed.start))
        if let t=estimate.duration {return min(1,elapsed/t)}
        return 0.8*elapsed/(elapsed+14400)
    }
    func foaming(at now:Date)->Bool {
        guard let feed=feeds.first,feed.fall==nil else{return false}
        return feed.peak != nil || (due.map{$0<=now} ?? false)
    }
}
