import Foundation
import SwiftUI
import DockMagicKit

func clean(_ s:String)->String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
func number(_ s:String)->Double? {
    let t = clean(s).replacingOccurrences(of:",",with:".")
    guard t.count <= 18, t.allSatisfy({ "0123456789.-".contains($0) }),
          let n = Double(t), n.isFinite else { return nil }
    return n
}
func grams(_ n:Double)->String {
    String(format:"%.2f",n).replacingOccurrences(of:"\\.?0+$",with:"",options:.regularExpression)+" g"
}
func stamp(_ date:Date)->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "MMM d"
    return f.string(from:date)
}
func shifted(_ date:Date,_ days:Int, calendar:Calendar = .current)->Date {
    calendar.date(byAdding:.day,value:days,to:calendar.startOfDay(for:date)) ?? date
}
struct Recipe: Codable, Equatable {
    var name = "", brine = false, weight = "", percent = "2", temperature = "", ingredients = ""
    var base:String { brine ? "Water" : "Vegetables" }
    var mode:String { brine ? "Brine" : "Dry salting" }
    var salt:Double? {
        guard let w = number(weight), (0.01...1000000).contains(w),
              let p = number(percent), (0.01...100).contains(p), w*p >= 0.5 else {return nil}
        return w*p/100
    }
    var valid:Bool {
        guard !clean(name).isEmpty, salt != nil else {return false}
        return clean(temperature).isEmpty || (-100...100).contains(number(temperature) ?? 101)
    }
}
struct Jar: Codable, Identifiable {
    var id = UUID(); var recipe:Recipe; var start = Date()
    var end:Date?, press:Date?, taste:Date?, notes:String?
    func day(_ now:Date, calendar:Calendar = .current)->Int {
        let n = calendar.dateComponents([.day],from:calendar.startOfDay(for:start),to:calendar.startOfDay(for:end ?? now)).day ?? 0
        return max(0,n)+1
    }
    mutating func finish(_ now:Date) { end = now; press = nil; taste = nil }
}
struct Book: Codable {
    var jars:[Jar] = []
    var draft:Recipe?
    var active:[Jar] { jars.filter{$0.end == nil}.sorted{$0.start < $1.start} }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 490000 else {throw CocoaError(.fileWriteOutOfSpace)}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String)throws->Book {
        let d = Data(raw.utf8)
        let decoder = JSONDecoder()
        let b:Book
        if let old = try? decoder.decode([Jar].self,from:d) { b = Book(jars:old) }
        else { b = try decoder.decode(Book.self,from:d) }
        guard Set(b.jars.map(\.id)).count == b.jars.count,
              b.jars.allSatisfy({ j in [j.start,j.end,j.press,j.taste].compactMap{$0}.allSatisfy{abs($0.timeIntervalSince1970)<253402300800} })
        else { throw CocoaError(.fileReadCorruptFile) }
        return b
    }
}
@MainActor final class Pantry: ObservableObject {
    static let shared = Pantry()
    @Published var book = Book() {didSet {if ready && !preview {save()}}}
    @Published var ready = false; @Published var failed = false; @Published var unsaved = false; @Published var busy = false
    @Published var warning = ""
    let preview:Bool
    var writing = false, dirty = false
    init(_ c:PopupContext? = nil) {
        preview = c != nil
        if let c {
            failed = c.previewState == .failed
            ready = !failed && c.previewState != .loading
            if c.previewState != .empty {book = Self.example; if c.previewExample != "New batch" {book.draft = nil}}
        } else {load()}
    }
    static var example:Book {
        let now = Date()
        let a = Recipe(name:"Caraway kraut",weight:"850",temperature:"19",ingredients:"Green cabbage, caraway seeds")
        let b = Recipe(name:"Dill carrots",brine:true,weight:"500",percent:"3",temperature:"21",ingredients:"Carrots, fresh dill")
        return Book(jars:[Jar(recipe:a,start:shifted(now,-7),press:shifted(now,0),taste:shifted(now,2),notes:"Still crisp, lightly tangy."),Jar(recipe:b,start:shifted(now,-2),taste:shifted(now,4)),Jar(recipe:b,start:shifted(now,-25),end:shifted(now,-8))],draft:b)
    }
    func load() {
        failed = false
        Task {
            do {
                if let raw = try await DM.storageGet("pantry") {book = try Book.read(raw)}
                ready = true
            } catch {failed = true}
        }
    }
    func save() {
        dirty = true
        guard !writing else {return}
        writing = true
        Task {
            while dirty {
                dirty = false
                do {try await DM.storageSet("pantry",try book.encoded()); unsaved = false}
                catch {unsaved = true}
            }
            writing = false
        }
    }
    func change(_ jar:Jar, press:Bool, days:Int?, finish:Bool = false) {
        guard !busy, !preview else {return}
        busy = true
        warning = ""
        Task {
            defer { busy = false }
            for kind in finish ? [true,false] : [press] {
                let key = jar.id.uuidString + (kind ? "-press":"-taste")
                var date:Date?
                do {
                    if let days {
                        let target = Calendar.current.date(bySettingHour:10,minute:0,second:0,of:shifted(Date(),days)) ?? Date()
                        try await DM.scheduleNotification(id:key,title:kind ? "Press down" : "Taste",body:String(jar.recipe.name.prefix(80)),at:target)
                        date = target
                    } else if (kind ? jar.press : jar.taste) != nil {
                        try await DM.cancelNotification(id:key)
                    }
                } catch {warning = "Couldn’t change reminders. Check notifications and retry."; return}
                guard let i = book.jars.firstIndex(where:{$0.id == jar.id}) else {return}
                if kind {book.jars[i].press = date} else {book.jars[i].taste = date}
            }
            if finish, let i = book.jars.firstIndex(where:{$0.id == jar.id}) {book.jars[i].finish(Date())}
        }
    }
}
