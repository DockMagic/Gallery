import DockMagicKit
import SwiftUI
import Combine

struct Day: Codable, Comparable, Equatable {
    var n:Int
    static func <(a:Day,b:Day)->Bool { a.n < b.n }
    static var cal:Calendar { Calendar(identifier:.gregorian) }
    static func from(_ date:Date)->Day {
        let d = cal.dateComponents([.year,.month,.day], from:date)
        return Day(n:(d.year ?? 0)*10000+(d.month ?? 0)*100+(d.day ?? 0))
    }
    static var today:Day { from(Date()) }
    var date:Date? {
        guard (10000101...99991231).contains(n),
              let d = Self.cal.date(from:DateComponents(year:n/10000,month:n/100%100,day:n%100,hour:12)),
              Self.from(d)==self else { return nil }
        return d
    }
    var label:String {
        guard let d = date else { return "Choose date" }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:d)
    }
    func elapsed(_ end:Day)->(months:Int,days:Int)? {
        guard let start = date, let finish = end.date, end >= self else { return nil }
        var m = (end.n/10000-n/10000)*12 + end.n/100%100-n/100%100
        let c = Self.cal
        if (c.date(byAdding:.month,value:m,to:start) ?? start)>finish { m -= 1 }
        guard let anniversary = c.date(byAdding:.month,value:m,to:start),
              let days = c.dateComponents([.day],from:anniversary,to:finish).day else { return nil }
        return (m,days)
    }
    func shortAge(_ end:Day)->String {
        guard let (months,days)=elapsed(end) else { return "Age?" }
        return months>0 ? "\(months)m" : "\(days)d"
    }
    func age(_ end:Day)->String {
        guard let (m,days)=elapsed(end) else { return "Check dates" }
        let tail = "\(days) day" + (days==1 ? "" : "s")
        let head = "\(m) month" + (m==1 ? "" : "s")
        return m==0 ? tail : days==0 ? head : head+" "+tail
    }
}
struct Child:Identifiable,Codable {
    var id = UUID()
    var name = ""
    var born = Day.today
}
struct First:Identifiable,Codable {
    var id = UUID()
    var child:UUID
    var line = ""
    var day = Day.today
}
struct Book:Codable {
    var version:Int? = 1
    var children:[Child] = []
    var entries:[First] = []
    var kid:Child?
    var note:First?
    func person(_ id:UUID)->Child? { children.first{$0.id==id} }
    func problem(_ k:Child)->String? {
        if k.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return "Enter a name." }
        if k.born.date==nil || k.born > .today { return "Choose a birth date through today." }
        if entries.contains(where:{$0.child==k.id && $0.day<k.born}) { return "A saved first comes before this birthday." }
        return nil
    }
    func problem(_ e:First)->String? {
        guard let k = person(e.child) else { return "Choose a child." }
        if e.day.date==nil || e.day<k.born || e.day > .today { return "Choose a date from birth through today." }
        return e.line.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "Write a first." : nil
    }
    mutating func remove(_ id:UUID) {
        children.removeAll{$0.id==id}
        entries.removeAll{$0.id==id || $0.child==id}
        kid=nil
        note=nil
    }
    func timeline(_ child:UUID?=nil,_ query:String="")->[First] {
        entries.reversed().filter{ e in
            (child==nil || e.child==child) && (query.isEmpty || e.line.localizedCaseInsensitiveContains(query) || person(e.child)?.name.localizedCaseInsensitiveContains(query)==true)
        }.sorted{$0.day>$1.day}
    }
    func highlight(_ now:Day)->(First?,Bool) {
        let list = timeline()
        if let e = list.first(where:{$0.day.n==now.n-10000}) { return (e,true) }
        return (list.first,false)
    }
    var export:String {
        (["First Times"] + children.map{"\($0.name) · Born \($0.born.label)"} + timeline().compactMap{ e -> String? in
            guard let k = person(e.child) else { return nil }
            return "\(e.day.label) · \(k.name) · \(k.born.age(e.day))\n\(e.line)"
        }).joined(separator:"\n\n")
    }
    func packed() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 4900000 else { throw BookError.full }
        return data
    }
    static func read(_ data:Data)throws->Book {
        let b = try JSONDecoder().decode(Book.self,from:data)
        let ids = Set(b.children.map(\.id))
        guard (b.version ?? 0)<=1, ids.count==b.children.count,
              Set(b.entries.map(\.id)).union(ids).count==ids.count+b.entries.count,
              b.children.allSatisfy({$0.born.date != nil}),
              b.entries.allSatisfy({$0.day.date != nil && ids.contains($0.child)}),
              b.note?.day.date != nil || b.note==nil, b.kid?.born.date != nil || b.kid==nil else { throw BookError.invalid }
        return b
    }
    static let sample:Book = {
        let a=Child(name:"Ivy",born:Day(n:20260108))
        let b=Child(name:"Leo",born:Day(n:20250313))
        return Book(children:[a,b],entries:[
            First(child:a.id,line:"Smiled back at me",day:Day(n:20260226)),
            First(child:b.id,line:"Called a banana “nana”",day:Day(n:20260611)),
            First(child:a.id,line:"First tooth",day:Day(n:20260812))])
    }()
}
enum BookError:Error { case full, invalid }
@MainActor final class Shelf:ObservableObject {
    static let shared = Shelf()
    @Published var book=Book()
    @Published var state="Opening book"
    @Published var warning=""
    @Published var today=Day.today
    @Published private(set) var swing:TagSwing?
    func didCommit(_ entry:First) {
        let event=TagSwing(entry:entry.id)
        swing=event
        Task {
            try? await Task.sleep(for:.seconds(TagSwing.duration))
            if swing==event { swing=nil }
        }
    }
    private var busy=false
    private var dirty=false
    let file="first-times.json"
    private var watch:AnyCancellable?
    init(){
        watch = Publishers.Merge3(NotificationCenter.default.publisher(for:.NSCalendarDayChanged),NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange),NotificationCenter.default.publisher(for:.NSSystemClockDidChange)).receive(on:RunLoop.main).sink{ [weak self] _ in self?.today = .today }
        load()
    }
    func load(){
        state="Opening book"
        Task {
            do {
                if let data = try await DM.dataGet(file) { book = try Book.read(data) }
                state=""
            } catch { state="Couldn’t open book" }
        }
    }
    func save(_ value:Book){
        guard state.isEmpty else { return }
        book=value
        dirty=true
        guard !busy else { return }
        busy=true
        Task {
            defer { busy=false }
            while dirty {
                dirty=false
                do {
                    let data=try book.packed()
                    try await DM.dataSet(file,data)
                    warning=""
                } catch BookError.full { warning="Book full. Changes unsaved. Export and shorten." }
                catch { warning="Changes unsaved. Keep the book open." }
            }
        }
    }
}
