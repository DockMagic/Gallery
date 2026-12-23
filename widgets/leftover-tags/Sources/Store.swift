import Foundation
import SwiftUI
import DockMagicKit
import Combine

let cal = Calendar(identifier: .gregorian)
func day(_ date: Date = Date()) -> Int {
    let c = cal.dateComponents([.year,.month,.day], from: date)
    return (c.year ?? 0)*10000 + (c.month ?? 0)*100 + (c.day ?? 0)
}
func dateOf(_ n: Int) -> Date? {
    guard (10000101...99991231).contains(n),
          let d = cal.date(from: DateComponents(year:n/10000,month:n/100%100,day:n%100)), day(d)==n else {return nil}
    return d
}
func shifted(_ n:Int,_ offset:Int)->Int {
    guard let d = dateOf(n), let result = cal.date(byAdding:.day,value:offset,to:d) else {return n}
    return day(result)
}
func stamp(_ n:Int,year:Bool=false)->String {
    guard let d = dateOf(n) else {return "Unknown"}
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = year ? "MMM d, yyyy" : "MMM d"
    return f.string(from:d)
}
struct Dish: Codable,Identifiable {
    var id = UUID()
    var name:String
    var cooked:Int
    var days:Int
    var reminder:Bool?
    var colorIndex:Int {name.utf8.reduce(0){($0+Int($1))%3}}
    var due:Int { shifted(cooked,days) }
    func left(_ today:Int)->Int {
        guard let a = dateOf(today), let b = dateOf(due) else {return -1}
        return cal.dateComponents([.day],from:a,to:b).day ?? -1
    }
    func label(_ today:Int)->String {
        let n = left(today)
        return n<0 ? "Past due" : n==0 ? "Today" : n==1 ? "1 day" : "\(n) days"
    }
    func alarm(_ now:Date)->Date? {
        guard let d = dateOf(due),due>=day(now), let morning = cal.date(byAdding:.hour,value:9,to:d) else {return nil}
        let at = max(morning,now.addingTimeInterval(65))
        return day(at)==due ? at:nil
    }
}
struct Shelf:Codable {
    var dishes:[Dish] = []
    var draft:String?
    var cooked:Int?
    var keeps:Int?
    var month:Int?
    var saved:Int?
    var wasted:Int?
    var version:Int? = 1
    func totals(_ today:Int)->(Int,Int) {month==today/100 ? (saved ?? 0,wasted ?? 0):(0,0)}
    mutating func add(_ today:Int)->Bool {
        let name = (draft ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
        let d = cooked ?? today
        guard !name.isEmpty,name.utf8.count<=1024,d<=today,dateOf(d) != nil,(1...30).contains(keeps ?? 3),dishes.count<200 else {return false}
        dishes.append(Dish(name:name,cooked:d,days:keeps ?? 3))
        dishes.sort{$0.due<$1.due}
        draft=nil; cooked=nil; keeps=nil
        return true
    }
    mutating func finish(_ id:UUID,waste:Bool,today:Int) {
        guard let i = dishes.firstIndex(where:{$0.id==id}) else {return}
        dishes.remove(at:i)
        let (s,w) = totals(today)
        saved=s+(waste ? 0:1); wasted=w+(waste ? 1:0); month=today/100
    }
    enum Problem:Error {case invalid}
    func encode() throws -> String {
        let data=try JSONEncoder().encode(self)
        guard data.count<500000 else {throw Problem.invalid}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String)throws->Shelf {
        let data=Data(raw.utf8)
        var s:Shelf
        if raw.trimmingCharacters(in:.whitespacesAndNewlines).first=="[" {
            s=Shelf(dishes:try JSONDecoder().decode([Dish].self,from:data))
        } else {s=try JSONDecoder().decode(Self.self,from:data)}
        guard (s.version ?? 1)==1, Set(s.dishes.map{$0.id}).count==s.dishes.count,
              [s.saved,s.wasted].allSatisfy({(0...1000000000).contains($0 ?? 0)}),
              (1...30).contains(s.keeps ?? 3),dateOf(s.cooked ?? day()) != nil,
              s.dishes.allSatisfy({dateOf($0.cooked) != nil && (1...30).contains($0.days) && !$0.name.isEmpty})
        else {throw Problem.invalid}
        s.dishes.sort{$0.due<$1.due}
        return s
    }
}
enum Phase {case loading,ready,failed,unsaved}
final class Fridge:ObservableObject {
    static let shared=Fridge()
    @Published var shelf=Shelf()
    @Published var phase=Phase.loading
    @Published var today=day()
    @Published var warning=""
    @Published var busy=false
    var writing=false,dirty=false
    private var watch:AnyCancellable?
    init(preview:PreviewState?=nil,example:Bool=false,scenario:String?=nil) {
        if example {
            phase = preview == .failed ? .failed : preview == .loading ? .loading:.ready
            if preview != .empty && phase == .ready {
                shelf=Shelf(dishes:[Dish(name:"Tomato soup",cooked:shifted(today,-2),days:3),Dish(name:"Pesto pasta",cooked:shifted(today,-1),days:3),Dish(name:"Roast squash",cooked:today,days:4)],month:today/100,saved:8,wasted:2)
                if scenario == "Today" || scenario == "Past due" {
                    shelf.dishes[0].cooked = shifted(today,scenario == "Today" ? -3:-4)
                    shelf.dishes[0].name = "Chicken and wild rice soup"
                }
            }
        } else {
            watch=NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink{[weak self] _ in self?.today=day()}
            load()
        }
    }
    func load(){
        phase = .loading
        Task { @MainActor in
            do {
                if let raw=try await DM.storageGet("leftover-tags"){shelf=try Shelf.read(raw)}
                phase = .ready
            } catch {phase = .failed}
        }
    }
    func save(){
        dirty=true
        guard !writing else{return}
        writing=true
        Task { @MainActor in
            defer {writing=false}
            do {
                while dirty {
                    dirty=false
                    try await DM.storageSet("leftover-tags",try shelf.encode())
                }
                phase = .ready
            } catch {phase = .unsaved}
        }
    }
    func act(_ dish:Dish,_ action:String,reduce:Bool){
        guard !busy,let i=shelf.dishes.firstIndex(where:{$0.id==dish.id}) else{return}
        busy=true; warning=""
        Task { @MainActor in
            defer {busy=false}
            let key=dish.id.uuidString
            do {
                if dish.reminder==true {try await DM.cancelNotification(id:key)}
                if action=="Bell" {
                    if dish.reminder != true {
                        guard let at=dish.alarm(Date()) else {warning="Last day has passed.";return}
                        try await DM.scheduleNotification(id:key,title:"Leftover Tags",body:"Last day for \(dish.name.prefix(80))",at:at)
                    }
                    shelf.dishes[i].reminder = dish.reminder != true
                }
            } catch {
                warning = dish.reminder==true ? "Couldn’t cancel reminder." : "Reminder off. Check notifications."
                if action=="Bell" {return}
            }
            if action != "Bell" {
                withAnimation(reduce ? nil:.easeInOut(duration:0.38)){
                    shelf.finish(dish.id,waste:action=="Thrown out",today:day())
                }
            }
            save()
        }
    }
}
