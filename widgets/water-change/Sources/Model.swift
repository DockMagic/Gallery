import SwiftUI
import DockMagicKit
import Combine

struct Entry: Codable {
    var date: Date
    var percent: Int
    var litres: Double?
    var nitrate: Double?
}
struct Tank: Codable {
    var fields = [String:String]()
    var percent = 25
    var days = 7
    var log = [Entry]()
    static func read(_ value:String) throws -> Tank {
        let data = Data(value.utf8)
        var tank:Tank
        if let old = try? JSONDecoder().decode([Entry].self, from:data) { tank=Tank(log:old) }
        else {tank = try JSONDecoder().decode(Tank.self, from:data)}
        tank.percent = min(100,max(1,tank.percent))
        tank.days = min(365,max(1,tank.days))
        guard tank.log.allSatisfy({ abs($0.date.timeIntervalSince1970)<253402300800 }) else { throw CocoaError(.coderInvalidValue) }
        return tank
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    func number(_ key:String) -> Double? {
        let raw = (fields[key] ?? (key=="Gravel" ? "0":"")).trimmingCharacters(in:.whitespaces)
        let dim = ["Length","Width","Water height"].contains(key)
        guard raw.allSatisfy({"0123456789.,".contains($0)}),
              let n = Double(raw.replacingOccurrences(of:",",with:".")), n.isFinite,
              n >= (dim ? 0.1:0), n <= (dim ? 1000:key=="Gravel" ? 99:10000) else {return nil}
        return n
    }
    var volume:Double? {
        guard let l=number("Length"), let w=number("Width"), let h=number("Water height"), let g=number("Gravel") else{return nil}
        return l*w*h/1000*(1-g/100)
    }
    var fraction:Double { Double(percent)/100 }
    var remove:Double? { volume.map{$0*fraction} }
    var after:Double? {
        guard let a=number("Current"), let b=number("Tap") else{return nil}
        return a*(1-fraction)+b*fraction
    }
    mutating func delete(_ index:Int) {
        guard log.indices.contains(index) else{return}
        log.remove(at:index)
    }
    var targetLabel:String {
        guard let remove else{return "\(percent)%"}
        let litres = remove < 0.1 ? amount(remove) : remove.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...1)))
        return "\(percent)% · "+litres+" L"
    }
    var last:Date? {log.map(\.date).max()}
    var due:Date? {last.flatMap{Calendar.current.date(byAdding:.day,value:days,to:Calendar.current.startOfDay(for:$0))}}
    func elapsed(_ now:Date)->Int {
        let cal=Calendar.current
        return max(0,cal.dateComponents([.day],from:cal.startOfDay(for:last ?? now),to:cal.startOfDay(for:now)).day ?? 0)
    }
    func dueText(_ now:Date)->String {
        guard let due else{return "Log a change"}
        if due < Calendar.current.startOfDay(for:now){return "Overdue"}
        if Calendar.current.isDate(now,inSameDayAs:due){return "Due today"}
        return "Due "+stamp(due)
    }
    static func example(_ empty:Bool)->Tank {
        if empty{return Tank()}
        var t=Tank(fields:["Length":"80","Width":"35","Water height":"40","Gravel":"10","Current":"40","Tap":"4"],percent:35)
        for d in [4,11,18] {t.log.append(Entry(date:Calendar.current.date(byAdding:.day,value: -d,to:Date()) ?? Date(),percent:35,litres:t.remove,nitrate:t.after))}
        return t
    }
}
func stamp(_ date:Date,year:Bool=false)->String {
    let f=DateFormatter()
    f.locale=Locale(identifier:"en_US")
    f.dateFormat=year ? "MMM d, yyyy":"MMM d"
    return f.string(from:date)
}
func amount(_ n:Double?)->String {
    guard let n else{return "—"}
    if n>0 && n<0.01{return "<0.01"}
    return n.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...2)))
}

@MainActor final class Book:ObservableObject {
    static let shared=Book()
    @Published var tank=Tank()
    @Published var state="Loading"
    @Published var unsaved=false
    @Published var reminder="After first log"
    @Published var cycle:Cycle?
    @Published var today=Date()
    private var observer:AnyCancellable?
    private var writer:Task<Void,Never>?
    private var motion:Task<Void,Never>?
    private var revision=0
    private var scheduled:Date?
    init(){
        observer=NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink{[weak self] _ in self?.today=Date()}
        load()
    }
    func load(){
        state="Loading"
        Task {
            do {
                if let raw=try await DM.storageGet("water-book"){tank=try Tank.read(raw)}
                await schedule(tank.due)
                state=""
            } catch {state="Read error"}
        }
    }
    func save(){
        guard state.isEmpty else{return}
        revision += 1
        guard writer==nil else{return}
        writer=Task {
            while true {
                let r=revision, snapshot=tank
                do {
                    try await DM.storageSet("water-book",snapshot.encoded())
                    unsaved=false
                    if scheduled != snapshot.due {await schedule(snapshot.due)}
                } catch {unsaved=true}
                if r==revision {break}
            }
            writer=nil
        }
    }
    func schedule(_ date:Date?) async {
        scheduled=date
        guard let date else {
            do {
                try await DM.cancelNotification(id:"water-due")
                reminder="After first log"
            } catch {reminder="Reminders off"}
            return
        }
        let time=Calendar.current.date(bySettingHour:9,minute:0,second:0,of:date) ?? date
        do {
            if time>Date(){
                try await DM.scheduleNotification(id:"water-due",title:"Water Change",body:"Your aquarium water change is due today.",at:time)
                reminder="9 AM on due date"
            } else {
                try await DM.cancelNotification(id:"water-due")
                reminder="Due now"
            }
        } catch {reminder="Reminders off"}
    }
    func drain(reduce:Bool, restart:Bool=false){
        motion?.cancel()
        if reduce {cycle=nil;return}
        let now=Date()
        let start = !restart && (cycle?.refill ?? .distantPast)>now ? cycle?.start ?? now : now
        let fill=max(start.addingTimeInterval(1),now.addingTimeInterval(0.35))
        cycle=Cycle(start:start, refill:fill)
        motion=Task {
            try? await Task.sleep(nanoseconds:UInt64(min(3,max(0,fill.timeIntervalSince(now)+1.1))*1e9))
            guard !Task.isCancelled else{return}
            cycle=nil
        }
    }
}

struct Cycle {
    let start:Date
    let refill:Date
    func phase(_ now:Date)->Double {
        if now<refill {return min(1,max(0,now.timeIntervalSince(start)/0.8))}
        return min(2,1+now.timeIntervalSince(refill))
    }
    static func depth(_ target:Double,_ phase:Double)->Double {
        target * max(0,1-abs(phase-1))
    }
}
