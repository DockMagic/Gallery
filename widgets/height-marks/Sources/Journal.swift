import Foundation
import Combine
import DockMagicKit

enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return c
    }
    static func format(_ date: Date, _ pattern: String = "yyyy-MM-dd", local: Bool = false) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = local ? .current : calendar.timeZone
        f.dateFormat = pattern
        return f.string(from: date)
    }
    static var today: String { format(Date(), local:true) }
    static func parse(_ s:String)->Date? {
        guard s.count == 10, s >= "0001-01-01" else { return nil }
        let p = s.split(separator:"-").compactMap { Int($0) }
        guard p.count == 3, (1...9999).contains(p[0]), (1...12).contains(p[1]), (1...31).contains(p[2]),
              let date = calendar.date(from:DateComponents(year:p[0],month:p[1],day:p[2])), calendar.component(.year,from:date) == p[0], calendar.component(.month,from:date) == p[1], calendar.component(.day,from:date) == p[2], s.utf8.count == 10, Array(s.utf8)[4] == 45, Array(s.utf8)[7] == 45, s.allSatisfy({"0123456789-".contains($0)}) else { return nil }
        return date
    }
    static func days(_ a:String,_ b:String)->Int {
        guard let x = parse(a), let y = parse(b) else { return 0 }
        return calendar.dateComponents([.day],from:x,to:y).day ?? 0
    }
    static func late(_ a:String,_ b:String)->Bool {
        guard let start = parse(a), let end = parse(b), let due = calendar.date(byAdding:.month,value:6,to:start) else { return false }
        return end > due
    }
    static func label(_ s:String)->String { parse(s).map { format($0,"MMM d, yyyy") } ?? s }
}
func number(_ v:Double, sign:Bool = false)->String {
    let rounded = (v*10).rounded()/10
    let s = String(format:"%.1f",locale:Locale(identifier:"en_US_POSIX"),rounded == 0 ? 0 : rounded)
    return (sign && rounded > 0 ? "+" : "") + (s.hasSuffix(".0") ? String(s.dropLast(2)) : s)
}
struct Mark: Codable, Equatable {
    var date:String
    var cm:Double
    func annual(_ old:Mark)->Double? {
        let n = Day.days(old.date,date)
        return n > 0 ? (cm-old.cm)/Double(n)*365 : nil
    }
}
struct Child: Codable, Equatable {
    var name:String
    var birth:String?
    var marks:[Mark]
    var ages:[Int] { guard let birth else {return []}; return marks.map { Day.days(birth,$0.date) } }
    func height(at age:Int)->Double? {
        let a = ages
        guard let i = a.firstIndex(where:{$0 >= age}) else {return nil}
        if a[i] == age {return marks[i].cm}
        guard i > 0 else {return nil}
        return marks[i-1].cm + (marks[i].cm-marks[i-1].cm)*Double(age-a[i-1])/Double(a[i]-a[i-1])
    }
}
struct Draft: Codable, Equatable {
    var name = "", birth = "", date = "", value = "", inches = ""
    var feet = false
    var height:Double? {
        func read(_ s:String)->Double? {
            let t = s.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")
            guard t.allSatisfy({"0123456789.".contains($0)}), let x = Double(t), x.isFinite else {return nil}
            return x
        }
        guard let v = read(value) else {return nil}
        if !feet {return v}
        guard v.rounded() == v, v <= 9, let i = read(inches.isEmpty ? "0":inches), i < 12 else {return nil}
        return (12*v+i)*2.54
    }
}
struct Book: Codable, Equatable {
    var children:[Child] = []
    var draft = Draft()
    static func decode(_ raw:String)->Book? {
        let d = Data(raw.utf8), decoder = JSONDecoder()
        var b:Book
        if let current = try? decoder.decode(Book.self,from:d) { b = current }
        else if let old = try? decoder.decode([Child].self,from:d) {b = Book(children:old)}
        else {return nil}
        var names = Set<String>()
        for i in b.children.indices {
            b.children[i].marks.sort {$0.date < $1.date}
            let c = b.children[i]
            guard !c.name.isEmpty, names.insert(c.name.lowercased()).inserted, let first = c.marks.first,
                  Set(c.marks.map(\.date)).count == c.marks.count,
                  c.marks.allSatisfy({Day.parse($0.date) != nil && (0.1...300).contains($0.cm)}) else {return nil}
            if let birth = c.birth, Day.parse(birth) == nil || birth > first.date {return nil}
        }
        return b
    }
    func encode()->String? {
        guard let d = try? JSONEncoder().encode(self), d.count < 480000 else {return nil}
        return String(data:d,encoding:.utf8)
    }
    mutating func add(today:String)->String? {
        let n = draft.name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !n.isEmpty else {return "Enter a name."}
        guard Day.parse(draft.date) != nil, draft.date <= today else {return "Enter a valid date through today (YYYY-MM-DD)."}
        guard let h = draft.height, (0.1...300).contains(h) else {return "Use 0.1–300 cm or whole feet and inches under 12."}
        let index = children.firstIndex {$0.name.lowercased() == n.lowercased()}
        var child = index.map { children[$0] } ?? Child(name:n,marks:[])
        if !draft.birth.isEmpty {
            if let b = child.birth, b != draft.birth {return "This name already has a different birthday."}
            child.birth = draft.birth
        }
        if let b = child.birth, Day.parse(b) == nil || b > min(draft.date,child.marks.first?.date ?? draft.date) {return "Check birth date against the earliest mark."}
        guard !child.marks.contains(where:{$0.date == draft.date}) else {return "Already marked on this date."}
        child.marks.append(Mark(date:draft.date,cm:h))
        child.marks.sort {$0.date < $1.date}
        if let index {children.remove(at:index)}
        children.insert(child,at:0)
        draft = Draft()
        return nil
    }
    static let example = Book(children:[
        Child(name:"Milo",birth:"2018-04-12",marks:[Mark(date:"2024-05-10",cm:112),Mark(date:"2025-05-12",cm:118.5),Mark(date:"2026-09-05",cm:126)]),
        Child(name:"June",birth:"2019-01-03",marks:[Mark(date:"2025-03-11",cm:114),Mark(date:"2026-08-09",cm:122.5)])])
}

@MainActor final class Ledger:ObservableObject {
    static let shared = Ledger()
    @Published private(set) var book = Book()
    @Published var ready = false; @Published var failed = false; @Published var today = Day.today
    @Published var stroke = ""
    private var writing = false
    private var revision = 0
    private let key = "height-marks"
    init() {
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).map {_ in Day.today}.assign(to:&$today)
        reload()
    }
    func reload() {
        failed = false
        Task {
            do {
                if let raw = try await DM.storageGet(key) {
                    guard let saved = Book.decode(raw) else {failed = true; return}
                    book = saved
                }
                ready = true
            } catch {failed = true}
        }
    }
    func update(_ b:Book) {
        book = b
        revision += 1
        flush()
    }
    func endStroke() {
        let key = stroke
        Task {
            try? await Task.sleep(for:.milliseconds(450))
            if stroke == key {stroke = ""}
        }
    }
    func flush() {
        guard !writing else {return}
        writing = true
        Task {
            defer {writing = false}
            while true {
                let r = revision
                guard let raw = book.encode() else {failed = true;return}
                do {try await DM.storageSet(key,raw)}
                catch {failed = true;return}
                failed = false
                if r == revision {return}
            }
        }
    }
}

struct FrameScale {
    let middle: Double
    let span: Double
    init(_ heights: [Double]) {
        let low = heights.min() ?? 0
        let high = heights.max() ?? 0
        middle = high == low ? 100 : (high + low) / 2
        span = high == low ? 240 : max(10, (high - low) * 2)
    }
    func position(_ cm: Double) -> Double {
        min(0.92, max(0.08, 0.5 + (middle - cm) / span))
    }
}
