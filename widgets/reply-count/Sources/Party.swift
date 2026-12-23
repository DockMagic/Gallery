import SwiftUI
import DockMagicKit

enum Reply: String, Codable, CaseIterable {
    case waiting = "Unanswered", yes = "Yes", no = "No", maybe = "Maybe"
    var attending: Bool { self == .yes || self == .maybe }
    var column: Int { self == .yes ? 0 : self == .no ? 1 : 2 }
}
func clean(_ s:String)->String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
func countValue(_ s:String)->Int? {
    let t = clean(s)
    guard !t.isEmpty, t.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(t), n <= 999999 else { return nil }
    return n
}
struct Need: Codable, Equatable {
    var name:String
    var count = 1
    var key:String { clean(name).lowercased() }

    mutating func step(_ delta:Int) {
        if delta > 0 && count < 999999 { count += 1 }
        if delta < 0 && count > 1 { count -= 1 }
    }

    static func legacy(_ text:String)->[Need] {
        var rows:[Need] = []
        var positions:[String:Int] = [:]
        for part in text.split(separator:",") {
            let row = Need(name:clean(String(part)))
            guard !row.key.isEmpty else { continue }
            if let i = positions[row.key] { rows[i].count += 1 }
            else { positions[row.key] = rows.count; rows.append(row) }
        }
        return rows
    }
}
struct House: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var invited = "2", kids = "0"
    var reply = Reply.waiting
    var adults = "", children = ""
    var diet: String?
    var portions:[Need]?
    var a:Int { countValue(adults) ?? 0 }
    var b:Int { countValue(children) ?? 0 }
    var needs:[Need] {
        get { portions ?? Need.legacy(diet ?? "") }
        set { portions = newValue; diet = nil }
    }
    var dietString:String {
        needs.map { "\(clean($0.name)) × \($0.count)" }.joined(separator:", ")
    }
    var issue:String? {
        if needs.contains(where:{ $0.key.isEmpty || !(1...999999).contains($0.count) }) { return "Name each dietary need or remove the empty row." }
        if Set(needs.map(\.key)).count != needs.count { return "Use the count buttons for repeated dietary needs." }
        if clean(name).isEmpty { return "Enter a household name." }
        guard let x = countValue(invited), let y = countValue(kids), x+y > 0 else { return "Invite at least one guest. Use 0–999999 per field." }
        if reply.attending && (countValue(adults) == nil || countValue(children) == nil || a+b == 0) { return "Enter both counts, at least one guest in total (0–999999 each)." }
        return nil
    }
}
let cal = Calendar(identifier:.gregorian)
func days(_ start:Date,_ end:Date)->Int {
    cal.dateComponents([.day], from:cal.startOfDay(for:start), to:cal.startOfDay(for:end)).day ?? 0
}
func deadline(_ n:Int)->String {
    if n == 0 { return "Due today" }
    if n == 1 { return "Due tomorrow" }
    return "\(abs(n)) day\(n == -1 ? "" : "s") \(n < 0 ? "late" : "left")"
}
func dateText(_ d:Date, _ format:String = "MMM d, yyyy")->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = format
    return f.string(from:d)
}
func cell(_ s:String)->String {
    let prefix = clean(s).first.map { "=+-@".contains($0) } == true ? "'" : ""
    return "\"" + prefix + s.replacingOccurrences(of:"\"",with:"\"\"") + "\""
}
struct Party: Codable, Equatable {
    var houses:[House] = []
    var due:DateComponents?
    var draft:House?
    var date:Date? { due.flatMap { cal.date(from:$0) } }
    var yes:[House] { houses.filter { $0.reply == .yes } }
    var adults:Int { yes.reduce(0){$0+$1.a} }
    var children:Int { yes.reduce(0){$0+$1.b} }
    var guests:Int { adults+children }
    func columnCount(_ column:Int)->Int { houses.filter { $0.reply.column == column }.count }
    var waiting:Int { houses.filter{$0.reply == .waiting}.count }
    var expected:String {
        let m = houses.filter{$0.reply == .maybe}.reduce(0){$0+$1.a+$1.b}
        return String(guests+m/2) + (m%2 == 1 ? ".5" : "")
    }
    var diets:[String:Int] { yes.flatMap(\.needs).reduce(into:[:]) { $0[$1.key,default:0] += $1.count } }
    var csv:String {
        (["Household,Reply,Adults,Children,Dietary needs"] + houses.filter{$0.reply.attending}.map {
            [cell($0.name),$0.reply.rawValue,String($0.a),String($0.b),cell($0.dietString)].joined(separator:",")
        }).joined(separator:"\r\n")+"\r\n"
    }
    static func read(_ data:Data)throws->Party {
        let p = try JSONDecoder().decode(Party.self,from:data)
        guard Set(p.houses.map(\.id)).count == p.houses.count, p.houses.allSatisfy({$0.issue == nil}), p.due == nil || p.date != nil else { throw CocoaError(.fileReadCorruptFile) }
        return p
    }
    static var sample:Party {
        Party(houses:[House(name:"Rose Cottage",reply:.yes,adults:"2",children:"1",diet:"Vegetarian, Vegetarian, Nut free"),House(name:"The Laurels",reply:.no),House(name:"Orchard House"),House(name:"Ivy Lodge",reply:.maybe,adults:"1",children:"0"),House(name:"Fern Villa",invited:"3",reply:.yes,adults:"3",children:"0",diet:"Vegetarian"), House(name:"Willow Barn")],due:cal.dateComponents([.year,.month,.day],from:Date().addingTimeInterval(86400*8)))
    }
}
@MainActor final class Book:ObservableObject {
    static let shared = Book()
    @Published var party = Party() { didSet { if ready { save() } } }
    @Published var ready = false; @Published var failed = false; @Published var unsaved = false
    @Published var message = ""
    private var writing = false, loading = false
    func load() async {
        guard !ready && !loading else { return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            if let data = try await DM.dataGet("replies.json") { party = try Party.read(data) }
            ready = true
        } catch { failed = true }
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let snapshot = party
                do {
                    try await DM.dataSet("replies.json",JSONEncoder().encode(snapshot))
                    unsaved = false
                } catch { unsaved = true }
                if party == snapshot { break }
            }
        }
    }
}
