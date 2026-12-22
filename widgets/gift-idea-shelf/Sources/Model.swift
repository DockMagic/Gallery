import SwiftUI
import Combine
import DockMagicKit

struct Idea: Codable, Identifiable {
    var id = UUID()
    var title = "", price = ""
    var bought = false
}
let months = ["January","February","March","April","May","June","July","August","September","October","November","December"]
func daysIn(_ month:Int, _ year:Int = 2000) -> Int {
    [31,year % 400 == 0 || (year % 4 == 0 && year % 100 != 0) ? 29 : 28,31,30,31,30,31,31,30,31,30,31][month-1]
}
struct Person: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var month = 1, day = 1, color = 0
    var ideas = [Idea]()
    var draft = Idea()
    var dateLabel:String { "\(months[month-1]) \(day)" }
    func birthday(_ year:Int, _ cal:Calendar) -> Date {
        cal.date(from:DateComponents(year:year,month:month,day:min(day, daysIn(month,year))))!
    }
    func days(_ now:Date, _ cal:Calendar = Calendar(identifier:.gregorian)) -> Int {
        let today = cal.startOfDay(for:now)
        let y = cal.component(.year, from:now)
        let d = birthday(y,cal)
        return cal.dateComponents([.day],from:today,to:d < today ? birthday(y+1,cal) : d).day!
    }
}
struct Alert: Codable, Equatable {
    var at:Date
    var body:String
}
struct Shelf: Codable {
    var people = [Person]()
    var edit:Person?
    var selected:UUID?
    var scheduled = [String:Alert]()
    func sorted(_ now:Date)->[Person] { people.sorted { $0.days(now) < $1.days(now) } }
    func plan(_ now:Date, _ cal:Calendar = Calendar(identifier:.gregorian))->[String:Alert] {
        var result = [String:Alert]()
        let y = cal.component(.year,from:now)
        for p in people {
            for year in y...y+1 {
                for lead in [14,1] {
                    let date = cal.date(byAdding:.day,value: -lead,to:p.birthday(year,cal))!
                    guard let at = cal.date(bySettingHour:9,minute:0,second:0,of:date),
                          at > now, at.timeIntervalSince(now) < 30*86400 else { continue }
                    let key = "gift-\(Int(at.timeIntervalSince1970))"
                    let line = p.name + (lead == 1 ? "’s birthday is tomorrow." : "’s birthday is in two weeks.")
                    if result[key] != nil { result[key]?.body += "\n" + line }
                    else { result[key] = Alert(at:at,body:line) }
                }
            }
        }
        return result
    }
    static func sample(_ now:Date,open:Bool)->Shelf {
        let cal = Calendar(identifier:.gregorian)
        var s = Shelf()
        for (i,name) in ["Poppy","Robin","Clover","Sunny"].enumerated() {
            let d = cal.date(byAdding:.day,value:[6,24,57,113][i],to:now)!
            s.people.append(Person(name:name,month:cal.component(.month,from:d),day:cal.component(.day,from:d),color:i,ideas:[Idea(title:"Ceramic teapot",price:"$32"),Idea(title:"Jasmine tea",price:"$12",bought:true)]))
        }
        if open { s.selected = s.people.first?.id }
        return s
    }
}
@MainActor final class Store: ObservableObject {
    static let shared = Store()
    @Published var shelf = Shelf() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var off = false
    private var saving = false, dirty = false, running = false
    private var bag = Set<AnyCancellable>()
    init() {
        Task { await load() }
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink { [weak self] _ in self?.sync() }.store(in:&bag)
        }
    }
    func load() async {
        failed = false
        do {
            if let raw = try await DM.storageGet("shelf") {
                shelf = try JSONDecoder().decode(Shelf.self,from:Data(raw.utf8))
            }
            ready = true
            sync()
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(shelf)
                    try await DM.storageSet("shelf",String(decoding:data,as:UTF8.self))
                    unsaved = false
                } catch { unsaved = true }
            }
            saving = false
        }
    }
    func sync() {
        guard ready, !running else { return }
        running = true
        Task {
            defer { running = false }
            while true {
                let plan = shelf.plan(.now)
                do {
                    if let key = shelf.scheduled.keys.first(where:{ plan[$0] == nil }) {
                        if shelf.scheduled[key]!.at > Date() { try await DM.cancelNotification(id:key) }
                        shelf.scheduled[key] = nil
                    } else if let (key,a) = plan.first(where:{ shelf.scheduled[$0.key] != $0.value }) {
                        try await DM.scheduleNotification(id:key,title:"Gift Shelf",body:a.body,at:a.at)
                        shelf.scheduled[key] = a
                    } else { off = false; break }
                } catch { off = true; break }
            }
        }
    }
}
