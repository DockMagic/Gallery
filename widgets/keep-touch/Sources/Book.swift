import Foundation
import Combine
import DockMagicKit

enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = TimeZone(secondsFromGMT:0) ?? .current
        c.locale = Locale(identifier:"en_US")
        return c
    }
    static func number(_ date:Date, zone:TimeZone = .current) -> Int {
        var local = calendar
        local.timeZone = zone
        let parts = local.dateComponents([.year,.month,.day], from:date)
        return Int((calendar.date(from:parts) ?? date).timeIntervalSince1970.rounded()/86400)
    }
    static var today:Int { number(Date()) }
    static func date(_ n:Int)->Date { Date(timeIntervalSince1970:Double(n)*86400) }
    static func label(_ n:Int, month:Bool = false)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = month ? "MMMM yyyy" : "MMM d, yyyy"
        return f.string(from:date(n))
    }
    static func age(_ n:Int)->String {
        switch n {
        case ...0: return "Today"
        case 1: return "Yesterday"
        case 2..<100: return "\(n) days ago"
        case 100..<365: return "\(n/30) months ago"
        default: return n < 730 ? "1 year ago" : "\(n/365) years ago"
        }
    }
}
enum Rhythm:String, Codable, CaseIterable {
    case weekly = "Weekly", monthly = "Monthly", quarterly = "Quarterly", yearly = "Yearly"
    var days:Int { switch self {case .weekly:7; case .monthly:30; case .quarterly:90; case .yearly:365} }
}
struct Talk:Codable, Equatable {
    var day:Int
    var note:String
}
struct Friend:Identifiable,Codable,Equatable {
    var id = UUID()
    var name:String
    var rhythm:Rhythm
    var talks:[Talk] = []
    var until:Int?
    var last:Talk? { talks.first }
    func age(_ now:Int)->String { last.map{Day.age(Int(min(4000000,max(0,Double(now)-Double($0.day)))))} ?? "First hello" }
    func score(_ now:Int)->Double {
        guard let last else { return .infinity }
        return (Double(now)-Double(last.day))/Double(rhythm.days)-1
    }
    func sleeping(_ now:Int)->Bool { (until ?? now)>now }
    func due(_ now:Int)->Bool { last != nil && !sleeping(now) && score(now)>0 }
    func light(_ now:Int)->Double {
        last == nil ? 0.05 : 0.12+0.88*exp(-0.85*max(0,score(now)+1))
    }
    mutating func log(_ t:Talk, today:Int) {
        guard t.day >= -25567, t.day <= today, t.day <= 2932896 else { return }
        if t.day >= (last?.day ?? t.day) { until = nil }
        talks.insert(t,at:talks.firstIndex{$0.day <= t.day} ?? talks.count)
    }
}
struct Draft:Codable {
    var target:UUID?
    var editing = false
    var name = ""
    var rhythm = Rhythm.monthly
    var day:Int?
    var note = ""
}
struct Book:Codable {
    var version:Int? = 1
    var people:[Friend] = []
    var draft:Draft?
    func ordered(_ now:Int)->[Friend] {
        people.sorted {
            if $0.sleeping(now) != $1.sleeping(now) { return !$0.sleeping(now) }
            if $0.due(now) != $1.due(now) { return $0.due(now) }
            return $0.score(now)>$1.score(now)
        }
    }
    mutating func commit(_ now:Int)->Bool {
        guard let d = draft, d.day.map({$0 >= -25567 && $0 <= now && $0 <= 2932896}) ?? true else { return false }
        let name = d.name.trimmingCharacters(in:.whitespacesAndNewlines)
        if let id = d.target {
            guard let i = people.firstIndex(where:{$0.id==id}) else {return false}
            if d.editing {
                guard !name.isEmpty else {return false}
                people[i].name = name
                people[i].rhythm = d.rhythm
            } else {
                people[i].log(Talk(day:d.day ?? now,note:d.note),today:now)
            }
        } else {
            guard !name.isEmpty else {return false}
            var p = Friend(name:name,rhythm:d.rhythm)
            if let day = d.day { p.log(Talk(day:day,note:d.note),today:now) }
            people.append(p)
        }
        draft = nil
        return true
    }
    enum Problem:Error { case invalid, full }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 480000 else {throw Problem.full}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ s:String)throws->Book {
        let data = Data(s.utf8), decoder = JSONDecoder()
        var b:Book
        if let old = try? decoder.decode([Friend].self,from:data) { b = Book(people:old) }
        else { b = try decoder.decode(Book.self,from:data) }
        guard (b.version ?? 0) <= 1, Set(b.people.map(\.id)).count == b.people.count,
              b.draft?.day.map({(-25567...2932896).contains($0)}) ?? true else {throw Problem.invalid}
        for i in b.people.indices {
            let p = b.people[i]
            guard !p.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
                  (-25567...2932896).contains(p.until ?? 0),
                  p.talks.allSatisfy({(-25567...2932896).contains($0.day)}) else {throw Problem.invalid}
            b.people[i].talks.sort{$0.day>$1.day}
        }
        return b
    }
    static func example(_ n:Int)->Book {
        Book(people:[
            Friend(id:UUID(uuidString:"00000000-0000-4000-8000-000000000001") ?? UUID(),name:"Maya",rhythm:.weekly,talks:[Talk(day:n-12,note:"Ask about the ceramics class and the blue bowl."),Talk(day:n-19,note:"Planning a weekend by the sea.")]),
            Friend(id:UUID(uuidString:"01000000-0000-4000-8000-000000000001") ?? UUID(),name:"Uncle Joe",rhythm:.monthly,talks:[Talk(day:n-23,note:"The garden tomatoes are finally turning red.")]),
            Friend(id:UUID(uuidString:"02000000-0000-4000-8000-000000000001") ?? UUID(),name:"June",rhythm:.quarterly,talks:[Talk(day:n-2,note:"We picked a trail for our next walk.")]),
            Friend(id:UUID(uuidString:"03000000-0000-4000-8000-000000000001") ?? UUID(),name:"Sam",rhythm:.weekly,talks:[Talk(day:n-11,note:"Settling into the new apartment.")],until:n+3)])
    }
}
final class Shelf:ObservableObject {
    static let shared = Shelf()
    @Published var book = Book()
    @Published var ready = false
    @Published var error = ""
    @Published var today = Day.today
    @Published var warmth: Warming?
    func warm(_ event: Warming) {
        warmth = event
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(2500))
            if warmth?.id == event.id { warmth = nil }
        }
    }
    private var watch:AnyCancellable?
    private var saving = false
    private var dirty = false
    private let key = "keep-close.book"
    init(){
        watch = Publishers.Merge(NotificationCenter.default.publisher(for:.NSCalendarDayChanged),NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange))
            .receive(on:RunLoop.main).sink{[weak self] _ in self?.today = Day.today}
        Task { await load() }
    }
    @MainActor func load() async {
        guard !ready else {return}
        error = ""
        do {
            if let s = try await DM.storageGet(key) {book = try Book.read(s)}
            ready = true
        } catch { self.error = "Couldn’t open your list. Your saved copy is untouched." }
    }
    func change(_ update:(inout Book)->Void){
        guard ready else {return}
        var copy = book
        update(&copy)
        guard (try? copy.encoded()) != nil else {error = "Storage full. Shorten a note or remove a person."; return}
        book = copy
        save()
    }
    func save(){
        dirty = true
        guard !saving else {return}
        saving = true
        Task { @MainActor in
            defer {saving = false}
            while dirty {
                dirty = false
                do {try await DM.storageSet(key,try book.encoded()); error = ""}
                catch {self.error = "Changes aren’t saved yet."; break}
            }
        }
    }
}

struct Warming: Identifiable {
    let id = UUID()
    let person: UUID
    let old: Double

    // Rise for 1.5 seconds, then settle to the light for the actual contact date.
    func level(at seconds: Double, resting: Double) -> Double {
        let rise = min(1,max(0,seconds/1.5))
        let settle = min(1,max(0,(seconds-1.5)/0.7))
        return old + (1-old)*rise - (1-resting)*settle
    }
}

extension Book {
    func page(for id: UUID?) -> Int {
        (people.firstIndex{$0.id == id} ?? 0)/5
    }
    func houses(page:Int) -> [Friend] {
        let safe = min(max(0,page),max(0,people.count-1)/5)
        return Array(people.dropFirst(safe*5).prefix(5))
    }
    func warming(for draft:Draft, previous:Book, today:Int) -> Warming? {
        guard !draft.editing, draft.target != nil || draft.day != nil,
              let id = draft.target ?? people.last?.id,
              people.contains(where:{$0.id == id}) else { return nil }
        let old = previous.people.first{$0.id == id}?.light(today) ?? 0.05
        return Warming(person:id,old:old)
    }
}
