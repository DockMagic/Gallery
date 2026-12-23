import Foundation
import Combine
import DockMagicKit

let titles = ["Yesterday","Today","Blocked"]
func calendar() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = .current
    return c
}
func workday(_ date: Date) -> Date {
    let c = calendar()
    let w = c.component(.weekday, from: date)
    return c.startOfDay(for:c.date(byAdding:.day,value:w == 1 ? -2 : w == 7 ? -1 : 0,to:date) ?? date)
}
func stamp(_ d:Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "EEE, MMM d, yyyy"
    return f.string(from:d)
}
func clean(_ s:String)->String { s.split(whereSeparator:{$0.isWhitespace || $0.isNewline}).joined(separator:" ") }
struct Note: Codable,Identifiable {
    var id = UUID()
    var text:String
    var start:Date
    var done = false
    func days(_ date:Date)->Int {
        let c = calendar()
        let n = c.dateComponents([.day],from:c.startOfDay(for:start),to:c.startOfDay(for:date)).day ?? 0
        return max(0,n)
    }
    func age(_ date:Date)->String {
        let n = days(date)
        return n > 2 ? " · \(n) days" : ""
    }
}
struct Page: Codable {
    var day:Date
    var rows = [[Note](),[],[]]
    var open:Int { rows[1].filter{ !$0.done }.count }
    func lines(_ i:Int, at date:Date)->[String] {
        rows[i].map { n in
            (i == 2 ? "" : n.done ? "✓ " : "○ ") + n.text + (i == 2 ? n.age(date) : "")
        }
    }
    func bullets(_ date:Date)->String {
        titles.indices.map { i in
            let list = lines(i,at:date)
            return "• \(titles[i]): " + (list.isEmpty ? "None" : list.joined(separator:", "))
        }.joined(separator:"\n")
    }
    mutating func toggle(_ i:Int,_ id:UUID) {
        guard i == 0 || i == 1, let j = rows[i].firstIndex(where:{$0.id == id}) else {return}
        rows[i][j].done.toggle()
        let n = rows[i][j]
        if i == 0 {
            rows[1].removeAll{$0.id == id}
            if !n.done {rows[1].append(n)}
        } else if let k = rows[0].firstIndex(where:{$0.id == id}) {
            rows[0][k].done = n.done
        }
    }
    mutating func put(_ i:Int,_ input:String,_ id:UUID?,_ date:Date) -> Bool {
        let s = clean(input)
        guard rows.indices.contains(i), !s.isEmpty else {return false}
        if let id {
            guard rows[i].contains(where:{$0.id == id}) else{return false}
            for k in rows.indices {
                if let j = rows[k].firstIndex(where:{$0.id == id}) { rows[k][j].text = s }
            }
        } else { rows[i].append(Note(text:s,start:date)) }
        return true
    }
}
struct Book:Codable {
    var page:Page
    var past:[Page] = []
    var draft:String? = nil
    var lane:Int? = nil
    var editing:UUID? = nil
    var end:Date? = nil
    var panel:Int? = nil
    var previousDay: Date?
    var popupShown: Date?
    var tileShown: Date?

    func previous(forTile tile: Bool) -> Page? {
        guard (tile ? tileShown : popupShown) != page.day,
              let day = previousDay, day < page.day else { return nil }
        // The archive owns the snapshot, including the original checkmarks.
        return past.first(where: { $0.day == day }) ?? Page(day: day)
    }

    mutating func markShown(tile: Bool) {
        if tile { tileShown = page.day } else { popupShown = page.day }
    }

    var version:Int? = 1
    init(_ date:Date = Date()){page = Page(day:workday(date))}
    mutating func advance(_ date:Date) {
        let next = workday(date)
        guard next > page.day, !calendar().isDate(next,inSameDayAs:page.day) else{return}
        previousDay = page.day
        if page.rows.contains(where:{ !$0.isEmpty }) {past.insert(page,at:0)}
        let tasks = page.rows[1]
        page = Page(day:next,rows:[tasks,tasks.filter{ !$0.done },page.rows[2]])
        if editing != nil && lane != 2 { editing = nil }
        end = nil
        panel = nil
    }
    func search(_ q:String)->[Page] {
        past.filter { p in clean(q).isEmpty || (stamp(p.day)+" "+p.bullets(p.day)).localizedCaseInsensitiveContains(clean(q)) }
    }
    func saved() throws ->String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String)throws ->Book {
        let b = try JSONDecoder().decode(Book.self,from:Data(raw.utf8))
        guard (b.version ?? 1) <= 1, titles.indices.contains(b.lane ?? 0), titles.indices.contains(b.panel ?? 0),
              ([b.page]+b.past).allSatisfy({ p in p.rows.count == 3 && p.rows.allSatisfy{Set($0.map(\.id)).count == $0.count} })
        else {throw CocoaError(.fileReadCorruptFile)}
        return b
    }
    static let demo:Book = {
        let d = Date(timeIntervalSince1970:1774353600)
        var b = Book(d)
        b.page.rows = [[Note(text:"Shipped the new filters",start:d,done:true),Note(text:"Reviewed search copy",start:d,done:true)],["Sketch empty states","Test keyboard shortcuts","Share the prototype"].map{Note(text:$0,start:d)},[Note(text:"Waiting for test access",start:d.addingTimeInterval(-345600))]]
        b.past = [Page(day:d.addingTimeInterval(-86400),rows:[[],b.page.rows[0],b.page.rows[2]])]
        return b
    }()
}
@MainActor final class Store:ObservableObject {
    static let shared = Store()
    @Published var book = Book()
    @Published var status = "Opening"
    private var busy = false
    private var pending = false
    private var dayChange:AnyCancellable?
    init(){
        dayChange = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink{ [weak self] _ in self?.roll() }
        load()
    }
    func load(){
        status = "Opening"
        Task {
            do {
                if let raw = try await DM.storageGet("strips"){book = try Book.read(raw)}
                status = ""
                roll()
            } catch {status = "Retry"}
        }
    }
    func roll(){
        guard status == "" || status == "Unsaved" else{return}
        var b = book
        b.advance(Date())
        if b.page.day != book.page.day { change{$0 = b} }
    }
    func change(_ action:(inout Book)->Void){
        guard status == "" || status == "Unsaved" else{return}
        var b = book
        action(&b)
        book = b
        pending = true
        guard !busy else{return}
        busy = true
        Task {
            while pending {
                pending = false
                do {
                    try await DM.storageSet("strips",book.saved())
                    if status != "" {status = ""}
                } catch { status = "Unsaved" }
            }
            busy = false
        }
    }
}
