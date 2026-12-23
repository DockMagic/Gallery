import SwiftUI
import DockMagicKit
import Combine

enum Skill: String, Codable, CaseIterable {
    case listening = "Listening", speaking = "Speaking", reading = "Reading", writing = "Writing"
    var color: Color {
        switch self {
        case .listening: coral
        case .speaking: gold
        case .reading: mint
        case .writing: Color(red:0.74,green:0.61,blue:1)
        }
    }
}
struct Day {
    static func number(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        Int(floor((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for:date))) / 86400))
    }
    static func date(_ n:Int) -> Date {
        let noon = Date(timeIntervalSince1970:Double(n)*86400+43200)
        return noon.addingTimeInterval(-Double(TimeZone.current.secondsFromGMT(for:noon)))
    }
    static func monday(_ n:Int)->Int { n - ((n+3)%7+7)%7 }
    static func label(_ n:Int, year:Bool = true)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = year ? "MMM d, yyyy" : "MMM d"
        return f.string(from: date(n))
    }
}
func duration(_ minutes:Int)->String {
    if minutes < 60 { return "\(minutes)m" }
    return String(format:"%.1f",Double(minutes)/60).replacingOccurrences(of:".0",with:"")+"h"
}
func amount(_ s:String, max:Int)->Int? {
    let t = s.trimmingCharacters(in:.whitespacesAndNewlines)
    guard t.allSatisfy({$0.isASCII && $0.isNumber}), let n = Int(t), (1...max).contains(n) else {return nil}
    return n
}
struct Session: Codable, Identifiable, Equatable {
    var id = UUID()
    var day:Int
    var skill:Skill
    var minutes:Int
}
struct Language: Codable, Identifiable {
    var id = UUID()
    var name:String
    var sessions:[Session] = []
    var weekly = 5
    var target = 100
    var total:Int { sessions.reduce(0){$0+$1.minutes} }
    func valid(_ s:Session, today:Int)->Bool {
        s.day <= today && s.day >= -25567 && (1...1440).contains(s.minutes) &&
        sessions.filter{$0.day == s.day && $0.id != s.id}.reduce(0){$0+$1.minutes} <= 1440-s.minutes
    }
    func range(_ start:Int,_ end:Int)->[Session] { sessions.filter{($0.day >= start && $0.day <= end)} }
    func week(_ today:Int)->[Session] { range(Day.monday(today),today) }
    func mix(_ start:Int,_ end:Int)->[Int] {
        let group = range(start,end)
        return Skill.allCases.map { k in group.filter{$0.skill == k}.reduce(0){$0+$1.minutes} }
    }
    func least(_ today:Int)->[Skill] {
        let a = mix(today-13,today)
        guard a.max() != a.min() else {return []}
        return zip(Skill.allCases,a).compactMap{$1 == a.min() ? $0:nil}
    }
    func forecast(_ today:Int)->String {
        let left = target*60-total
        if left <= 0 { return "Reached" }
        let pace = mix(today-13,today).reduce(0,+)
        if pace == 0 {return "No recent study"}
        let days = (left*14+pace-1)/pace
        return days > 2932896-today ? "After 9999" : Day.label(today+days)
    }
}
struct Journal: Codable {
    var languages = [Language(name:"Japanese")]
    var index = 0
    var version:Int? = 1
    var draft:Draft?
    struct Draft:Codable {
        var page:String
        var name:String
        var weekly:String
        var target:String
        var minutes:String
        var skill:Skill
        var day:Int
        var editing:UUID?
    }
    var current: Language {
        get { languages.indices.contains(index) ? languages[index] : Language(name:"Japanese") }
        set { if languages.indices.contains(index) {languages[index] = newValue} }
    }
    func encoded()->String? {
        guard let d = try? JSONEncoder().encode(self), d.count < 470000 else {return nil}
        return String(decoding:d,as:UTF8.self)
    }
    static func read(_ raw:String)->Journal? {
        guard raw.utf8.count <= 524288, let j = try? JSONDecoder().decode(Journal.self,from:Data(raw.utf8)),
              (j.version ?? 1) == 1, j.languages.indices.contains(j.index),
              Set(j.languages.map(\.id)).count == j.languages.count else {return nil}
        for l in j.languages {
            guard !l.name.isEmpty, (1...168).contains(l.weekly), (1...1000000).contains(l.target),
                  Set(l.sessions.map(\.id)).count == l.sessions.count else {return nil}
            var sums:[Int:Int] = [:]
            for s in l.sessions {
                guard (-25567...2932896).contains(s.day), (1...1440).contains(s.minutes) else {return nil}
                sums[s.day,default:0] += s.minutes
                if (sums[s.day] ?? 0)>1440 {return nil}
            }
        }
        return j
    }
    static func example(_ today:Int)->Journal {
        var j = Journal()
        for w in 0...3 {
            for i in 0..<(10+w) {
                let k = Skill.allCases[(i+w)%4]
                let m = k == .speaking ? 5 : [30,15,45,20,10][(i+w)%5]
                var session = Session(day:today-7*w,skill:k,minutes:m)
                session.id = UUID(uuidString:String(format:"1177CDBE-3801-421A-B06F-%012d",100*w+i)) ?? session.id
                j.current.sessions.append(session)
            }
        }
        return j
    }
}
@MainActor final class Shelf: ObservableObject {
    static let shared = Shelf()
    @Published var book = Journal()
    @Published var ready = false
    @Published var error = ""
    @Published var last:UUID?
    @Published var today = Day.number()
    private var writing = false
    private var revision = 0
    private let key = "immersionJournal"
    init(){
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main)
            .sink { [weak self] _ in self?.today = Day.number() }.store(in:&subscriptions)
        load()
    }
    private var subscriptions = Set<AnyCancellable>()
    func load(){
        error = ""
        Task {
            do {
                if let raw = try await DM.storageGet(key) {
                    guard let saved = Journal.read(raw) else {error = "Cannot read the saved jar. Your original is untouched.";return}
                    book = saved
                }
                ready = true
            } catch { self.error = "Could not open local storage." }
        }
    }
    func keep(_ draft:Journal.Draft?) {
        guard ready else {return}
        book.draft = draft
        revision += 1
        if !writing {save()}
    }
    func change(_ j:Journal, drop:UUID? = nil){
        guard ready else {return}
        book = j
        book.draft = nil
        last = drop
        revision += 1
        save()
    }
    func save(){
        guard !writing else {return}
        writing = true
        error = ""
        Task {
            defer { writing = false }
            while true {
                let r = revision
                guard let raw = book.encoded() else {error = "Storage full. Changes are unsaved. Remove entries to save.";return}
                do {try await DM.storageSet(key,raw)}
                catch {self.error = "Changes unsaved. Retry before closing.";return}
                if revision == r {break}
            }
        }
    }
}
