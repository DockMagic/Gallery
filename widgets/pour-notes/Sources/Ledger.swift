import Foundation
import SwiftUI
import DockMagicKit

enum Day {
    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        if let zone = TimeZone(secondsFromGMT: 0) { c.timeZone = zone }
        return c
    }()
    static func number(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        var local = utc
        local.timeZone = zone
        let parts = local.dateComponents([.year,.month,.day], from: date)
        return Int(((utc.date(from: parts) ?? date).timeIntervalSince1970 / 86400).rounded())
    }
    static func date(_ n:Int) -> Date { Date(timeIntervalSince1970: Double(n)*86400) }
    static func label(_ n:Int, _ pattern:String = "MMM d, yyyy") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = utc.timeZone
        f.dateFormat = pattern
        return f.string(from: date(n))
    }
}

func roundedText(_ value:Double, money:Bool = false) -> String {
    let s = String(format:"%.2f",value)
    if money { return s }
    if value > 0 && s == "0.00" { return "<0.01" }
    return s.hasSuffix(".00") ? String(s.dropLast(3)) : (s.hasSuffix("0") ? String(s.dropLast()) : s)
}

struct Mix {
    let wax, oil:Double
    let cost:Double?
}
struct Pour: Codable, Identifiable {
    var id = UUID()
    var fields:[String:String] = ["factor":"0.86","spill":"5","days":"14"]
    var poured = Day.number()
    var finished:Bool? = false
    subscript(_ key:String) -> String {
        get { fields[key] ?? "" }
        set { fields[key] = newValue }
    }
    func number(_ key:String) -> Double? {
        let s = self[key].trimmingCharacters(in:.whitespacesAndNewlines)
        guard s.count <= 20, s.allSatisfy({ "0123456789.,".contains($0) }),
              let n = Double(s.replacingOccurrences(of:",",with:".")), n.isFinite, n <= 1e9 else { return nil }
        return n
    }
    var days:Int { Int(number("days") ?? 0) }
    var due:Int { poured + days }
    var count:Int { Int(number("count") ?? 0) }
    var name:String { self["name"].trimmingCharacters(in:.whitespacesAndNewlines) }
    func status(_ today:Int) -> String {
        let d = due - today
        return d <= 0 ? "Ready" : "In \(d) day" + (d == 1 ? "" : "s")
    }
    var problem:String? {
        for (key,title,minV,maxV,whole) in [
            ("count","Jars",1.0,1000000.0,true),("ml","Jar ml",0.01,100000.0,false),
            ("factor","Fill factor",0.001,10.0,false),("load","Load %",0.0,100.0,false),
            ("spill","Spill %",0.0,100.0,false),("days","Cure days",0.0,36500.0,true),
            ("waxMax","Wax limit %",0.0,100.0,false),("oilMax","Fragrance limit %",0.0,100.0,false),
            ("wax","Wax price",0.0,1e9,false),("oil","Fragrance price",0.0,1e9,false),
            ("jar","Jar price",0.0,1e9,false),("wickPrice","Wick price",0.0,1e9,false)
        ] {
            if self[key].isEmpty && !["count","ml","factor","load","spill","days"].contains(key) { continue }
            guard let n = number(key), n >= minV, n <= maxV, !whole || n.rounded() == n else {
                return title + (whole ? " needs a whole number" : " must be") + " from \(minV == 0.001 ? "0.001" : roundedText(minV)) to \(roundedText(maxV))."
            }
        }
        return nil
    }
    var warning:String? {
        func percent(_ key:String) -> Double? {
            guard let value = number(key), (0...100).contains(value) else { return nil }
            return value
        }
        let load = percent("load"), wax = percent("waxMax"), oil = percent("oilMax")
        var messages:[String] = []
        if let load, let limit = [wax,oil].compactMap({$0}).min(), load > limit {
            messages.append("Over the label limit of \(roundedText(limit))%.")
        }
        var needed:[String] = []
        if load == nil { needed.append("fragrance load") }
        if wax == nil { needed.append("wax limit") }
        if oil == nil { needed.append("fragrance limit") }
        if !needed.isEmpty {
            messages.append("Enter valid percentages (0–100) for " + needed.joined(separator:", ") + ".")
        }
        return messages.isEmpty ? nil : messages.joined(separator:" ")
    }
    var mix:Mix? {
        guard problem == nil, let ml = number("ml"), let f = number("factor"),
              let l = number("load"), let s = number("spill") else { return nil }
        let wax = Double(count)*ml*f*(1+s/100)/(1+l/100)
        let oil = wax*l/100
        var cost:Double?
        if let w = number("wax"), let o = number("oil") ?? (l == 0 ? 0 : nil),
           let j = number("jar"), let k = number("wickPrice") {
            cost = (wax*w + oil*o)/1000/Double(count) + j + k
        }
        return Mix(wax:wax,oil:oil,cost:cost)
    }
}

struct Book:Codable {
    var version:Int? = 1
    var items:[Pour] = []
    var draft:Pour?
    var active:[Pour] { items.filter{$0.finished != true}.sorted{$0.due < $1.due} }
    mutating func commit() {
        guard let p = draft, !p.name.isEmpty, p.problem == nil else {return}
        items.removeAll{$0.id == p.id}
        items.insert(p,at:0)
        draft = nil
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    enum Issue:Error { case invalid }
    static func read(_ s:String) throws -> Book {
        let data = Data(s.utf8)
        let decoder = JSONDecoder()
        let b:Book
        if let old = try? decoder.decode([Pour].self,from:data) { b = Book(items:old) }
        else { b = try decoder.decode(Book.self,from:data) }
        guard (b.version ?? 0) <= 1, Set(b.items.map(\.id)).count == b.items.count,
              b.items.allSatisfy({absSafe($0.poured) && $0.problem == nil && !$0.name.isEmpty}),
              absSafe(b.draft?.poured ?? 0) else { throw Issue.invalid }
        return b
    }
    static func absSafe(_ d:Int)->Bool { (-73000...290000).contains(d) }
}

@MainActor final class Ledger:ObservableObject {
    static let shared = Ledger()
    @Published var book = Book()
    @Published var today = Day.number()
    @Published var phase = "Opening"
    @Published var unsaved = false
    private var writing = false
    private var revision = 0
    private let key = "pour-ledger"
    func load() async {
        guard phase == "Opening" || phase == "Unavailable" else {return}
        phase = "Reading"
        do {
            if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
            phase = ""
        } catch {phase = "Unavailable"}
    }
    func change(_ edit:(inout Book)->Void) {
        edit(&book)
        save()
    }
    func save() {
        revision &+= 1
        guard !writing else {return}
        writing = true
        Task {
            defer { writing = false }
            while true {
                let token = revision
                do {
                    let raw = try book.encode()
                    try await DM.storageSet(key,raw)
                    unsaved = false
                } catch { unsaved = true }
                if token == revision {break}
            }
        }
    }
    func snapshot(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> (Book,String) {
        guard preview else {return (book,phase == "Reading" ? "Opening" : phase)}
        if state == .failed {return (Book(),"Unavailable")}
        if state == .loading {return (Book(),"Opening")}
        if state == .empty {return (Book(),"")}
        var b = Book()
        for (i,n) in ["Cedar Fig","Wild Sage","Neroli"].enumerated() {
            var p = Pour()
            p.fields = ["name":n,"count":["6","2","12"][i],"ml":["220","120","350"][i],"factor":"0.86","spill":"5","days":"14","load":"8","waxMax":"10","oilMax":"9","wax":"9","oil":"65","jar":"1.40","wickPrice":"0.15","wick":"Cotton 12"]
            p.poured = today - (example == "Cured" && i == 0 ? 14 : 11-i*3)
            b.items.append(p)
        }
        if example == "Recipe" { b.draft = b.items.first }
        return (b,"")
    }
}
