import SwiftUI
import DockMagicKit
import Combine
import AVFoundation

func shifted(_ date: Date, _ n:Int)->Date {
    Calendar.current.date(byAdding:.day,value:n,to:date) ?? date
}
func day(_ date:Date)->Int {
    let c = Calendar.current.dateComponents([.year,.month,.day], from:date)
    return (c.year ?? 0)*10000 + (c.month ?? 0)*100 + (c.day ?? 0)
}
func clock(_ n:Int)->String { String(format:"%02d:%02d",n/60,n%60) }
func minutes(_ s:String)->Int? {
    let p = s.split(separator:":",omittingEmptySubsequences:false)
    guard p.count == 2, (1...2).contains(p[0].count), p[1].count == 2,
          p.allSatisfy({$0.allSatisfy(\.isNumber)}), let h = Int(p[0]), let m = Int(p[1]), h<24,m<60 else {return nil}
    return h*60+m
}
struct Dose: Codable, Identifiable {
    var id = UUID().uuidString
    var name:String
    var time:Int
    var start:Int
    var end:Int?
    var taken:[Int] = []
    var alert = false
}
struct StripLog:Codable {
    var doses:[Dose] = []
    var draft = ""
    var time = "08:00"
    func rows(_ d:Int)->[Dose] {
        doses.filter{$0.start <= d && ($0.end ?? Int.max) > d}.sorted{$0.time < $1.time}
    }
    func next(_ d:Int)->Dose? {rows(d).first{!$0.taken.contains(d)}}
    var order:[String] = []
    var orderDay = 0
    func undoTarget(_ d:Int)->Dose? {
        let done = rows(d).filter{$0.taken.contains(d)}
        if orderDay == d, let id = order.last {return done.first{$0.id == id} ?? done.last}
        return done.last
    }
    mutating func toggle(_ id:String,_ d:Int) {
        guard let i = doses.firstIndex(where:{$0.id == id}),rows(d).contains(where:{$0.id == id}) else{return}
        if orderDay != d {orderDay = d; order = []}
        order.removeAll{$0 == id}
        if doses[i].taken.contains(d) {doses[i].taken.removeAll{$0 == d}}
        else { doses[i].taken.append(d); order.append(id) }
    }
    var title:String { draft.trimmingCharacters(in:.whitespacesAndNewlines) }
    var valid:Bool { !title.isEmpty && minutes(time) != nil && doses.filter{$0.end == nil}.count < 4 }
    mutating func add(_ d:Int) {
        guard valid, let m = minutes(time) else{return}
        let item = Dose(name:title,time:m,start:d)
        doses.append(item)
        draft = ""; time = "08:00"
    }
    mutating func prune(_ now:Date) {
        let cutoff = day(shifted(now,-35))
        doses.removeAll{($0.end ?? Int.max) <= cutoff}
        for i in doses.indices { doses[i].taken.removeAll{$0 < cutoff} }
    }
    static func sample(_ now:Date)->StripLog {
        var l = StripLog()
        for (i,s) in ["Vitamin D","Omega 3","Zinc","Magnesium"].enumerated(){
            l.draft = s; l.time = ["08:00","12:30","16:00","21:00"][i]
            l.add(day(shifted(now,-32)))
            for j in -29...0 where j == 0 ? i<2 : (j*3+i)%11 != 0 {l.toggle(l.doses[i].id,day(shifted(now,j)))}
        }
        return l
    }
}
final class StripStore:ObservableObject {
    static let shared = StripStore()
    @Published var log = StripLog()
    @Published var ready = false
    @Published var error = ""
    @Published var busy = false
    @Published var recent = false
    private var reset:Task<Void,Never>?
    private var audio:AVAudioPlayer?
    private var bag = Set<AnyCancellable>()
    private var pending:Task<Void,Never>?
    init(){
        DM.tileActions.filter{$0.widget == "pill-strip"}.receive(on:RunLoop.main).sink{ [weak self] a in
            guard let self else{return}
            let d = day(.now)
            let item = a.action == "pop" ? log.next(d) : log.undoTarget(d)
            if let item {
                tap(item.id,d)
                reset?.cancel()
                recent = a.action == "pop"
                reset = Task { @MainActor in
                    try? await Task.sleep(for:.seconds(5))
                    if !Task.isCancelled { self.recent = false }
                }
            }
        }.store(in:&bag)
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink{[weak self] _ in self?.objectWillChange.send()}.store(in:&bag)
        Task {await load()}
    }
    @MainActor func load() async {
        do {
            if let raw = try await DM.storageGet("strip1"){log = try JSONDecoder().decode(StripLog.self,from:Data(raw.utf8))}
            ready = true; error = ""
        } catch {self.error = "Couldn’t load your strip."}
    }
    func save(){
        guard ready else{return}
        log.prune(.now)
        let snapshot = log, previous = pending
        pending = Task { @MainActor in
            await previous?.value
            do {
                let raw = String(decoding:try JSONEncoder().encode(snapshot),as:UTF8.self)
                try await DM.storageSet("strip1",raw)
                if error == "Changes unsaved" {error = ""}
            } catch {self.error = "Changes unsaved"}
        }
    }
    func tap(_ id:String,_ d:Int){
        guard ready,d <= day(.now), let item = log.rows(d).first(where:{$0.id == id}) else{return}
        if !item.taken.contains(d),let url = DMResources.url("foil.wav"){
            audio = try? AVAudioPlayer(contentsOf:url); audio?.play()
        }
        log.toggle(id,d); save()
    }
    @MainActor func change(_ item:Dose,remove:Bool = false) async {
        guard ready,!busy,let i = log.doses.firstIndex(where:{$0.id == item.id}) else{return}
        busy = true; defer {busy = false}
        do {
            if item.alert {try await DM.cancelNotification(id:item.id)}
            else if !remove {
                try await DM.scheduleDailyNotification(id:item.id,title:"Pill Strip",body:"Check your \(clock(item.time)) dose in Pill Strip.",hour:item.time/60,minute:item.time%60)
            }
            log.doses[i].alert = !remove && !item.alert
            if remove {log.doses[i].end = day(.now)}
            error = "";save()
        } catch {self.error = item.alert ? "Couldn’t cancel reminder" : "Reminders off · Check notification access"}
    }
}
