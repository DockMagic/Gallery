import Foundation
import Combine
import DockMagicKit

func number(_ n:Double)->String {
    String(format:"%.2f",n).replacingOccurrences(of:"\\.?0+$",with:"",options:.regularExpression)
}
func amount(_ raw:String)->Double? {
    let s = raw.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
    guard s.count <= 30, s.allSatisfy({ "0123456789.".contains($0) }),
          let n = Double(s), n.isFinite, n <= 1_000_000 else { return nil }
    return n
}
func day(_ date:Date = Date(),zone:TimeZone = .current)->Int {
    var cal = Calendar(identifier:.gregorian)
    cal.timeZone = zone
    let parts = cal.dateComponents([.year,.month,.day],from:date)
    cal.timeZone = TimeZone(secondsFromGMT:0) ?? zone
    return Int((cal.date(from:parts) ?? date).timeIntervalSince1970 / 86400)
}
func stamp(_ d:Int,_ format:String = "MMM d")->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.timeZone = TimeZone(secondsFromGMT:0)
    f.dateFormat = format
    return f.string(from:Date(timeIntervalSince1970:Double(d)*86400))
}
struct Reading:Codable,Equatable {
    let date:Int
    let mm:Double
    var watered:Bool? = false
}
struct Book:Codable,Equatable {
    var entries:[Reading] = []
    var target:Double? = 25
    var area:Double?
    var inches:Bool?
    var watering:Bool?
    var draft:String?
    var selected:Int?
    var goalText:String?
    var bedText:String?
    var version:Int? = 1
    var goal:Double { target ?? 25 }
    var factor:Double { inches == true ? 25.4 : 1 }
    var unit:String { inches == true ? "in" : "mm" }
    func show(_ mm:Double)->String { number(mm/factor) + " " + unit }
    func total(_ end:Int)->Double {
        entries.reduce(0){ $0 + (($1.date <= end && $1.date > end-7) ? $1.mm : 0) }
    }
    func short(_ end:Int)->Double { max(0,goal-total(end)) }
    func litres(_ end:Int)->Double? { area.map{short(end)*$0} }
    var pending:Double? {
        guard let n = amount(draft ?? ""), n == 0 || n >= 0.01 else {return nil}
        return n*factor
    }
    mutating func add(today:Int) {
        guard let n = pending,(selected ?? today) <= today else {return}
        entries.append(Reading(date:selected ?? today,mm:n,watered:watering))
        draft = nil
        selected = nil
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s:String)throws->Book {
        let b = try JSONDecoder().decode(Book.self,from:Data(s.utf8))
        guard (b.version ?? 1)==1,(0.01...1_000_000).contains(b.goal),
              (0.01...1_000_000).contains(b.area ?? 1),
              (-700000...2900000).contains(b.selected ?? 0),
              b.entries.allSatisfy({(-700000...2900000).contains($0.date) && (0...25400000).contains($0.mm)}) else {throw Fault.invalid}
        return b
    }
    enum Fault:Error {case invalid}
    static func example(_ d:Int)->Book {
        Book(entries:[12,24,8,31,17,21,10,16].enumerated().map{Reading(date:d-49+$0.offset*7,mm:Double($0.element))} + [Reading(date:d-2,mm:3,watered:true)],area:6,draft:"32")
    }
}
@MainActor final class Journal:ObservableObject {
    static let shared = Journal()
    @Published var book = Book()
    @Published var today = day()
    @Published var ready = false
    @Published var error:String?
    private var loading = false
    private var saving = false
    private let key = "rain-log"
    private var observers = Set<AnyCancellable>()
    init(){
        for name in [Notification.Name.NSCalendarDayChanged,.NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main).sink{ [weak self] _ in self?.today = day() }.store(in:&observers)
        }
    }
    func load() async {
        today = day()
        guard !loading,!ready else{return}
        loading = true
        defer{loading = false}
        do {
            if let raw = try await DM.storageGet(key){book = try Book.read(raw)}
            ready = true
            error = nil
        } catch {self.error = "Couldn’t read saved data. Log protected."}
    }
    func change(_ update:(inout Book)->Void){
        guard ready else{return}
        var copy = book
        update(&copy)
        if copy.entries.count > book.entries.count, ((try? copy.encode().utf8.count) ?? Int.max)>480000 {
            error = "Log full. Remove an older reading."
            return
        }
        book = copy
        save()
    }
    func save(){
        guard !saving else{return}
        saving = true
        Task {
            defer{saving = false}
            while true {
                let snapshot = book
                do {try await DM.storageSet(key,snapshot.encode())}
                catch {self.error = "Changes unsaved. Keep the app open.";return}
                error = nil
                if book == snapshot {return}
            }
        }
    }
}

struct GaugeScale:Equatable {
    let inches:Bool
    let capacity:Double
    var divisions:Int { inches ? 4 : 5 }
    var ticks:Int { divisions * 10 }
    var unit:String { inches ? "in" : "mm" }
    init(inches:Bool, value:Double) {
        self.inches = inches
        var cap:Double = inches ? 2 : 50
        while value.isFinite && cap < value && cap < 1_000_000 {
            cap = min(1_000_000,cap*2)
        }
        capacity = cap
    }
    func reading(at fraction:Double)->Double {
        guard fraction.isFinite else {return 0}
        let multiplier:Double = inches ? 20 : 1
        return (min(1,max(0,fraction))*capacity*multiplier).rounded()/multiplier
    }
    func label(_ index:Int)->String {number(capacity*Double(index)/Double(divisions))}
}
