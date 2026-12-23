import Foundation
import SwiftUI
import DockMagicKit

struct Day: Equatable {
    let year, month, day: Int
    init?(_ y:Int,_ m:Int,_ d:Int) {
        guard (1...9999).contains(y), (1...12).contains(m), (1...Self.length(y,m)).contains(d) else { return nil }
        year=y
        month=m
        day=d
    }
    static func length(_ y:Int,_ m:Int)->Int {
        switch m {
        case 2: return y%4 == 0 && (y%100 != 0 || y%400 == 0) ? 29 : 28
        case 4,6,9,11: return 30
        default: return 31
        }
    }
    static func before(_ y:Int)->Int {
        let n=y-1
        return n*365+n/4-n/100+n/400
    }
    var ordinal:Int {
        (1..<month).reduce(Self.before(year)+day){ $0+Self.length(year,$1) }
    }
    static func from(_ number:Int)->Day? {
        guard number>0, number<=before(10000) else { return nil }
        var y=min(9999,1+number/365)
        while before(y)>=number { y-=1 }
        var d=number-before(y), m=1
        while d>length(y,m) { d-=length(y,m); m+=1 }
        return Day(y,m,d)
    }
    func back(_ years:Int,_ months:Int,_ days:Int)->Day? {
        guard (0..<year).contains(years), (0...11).contains(months), (0...31).contains(days) else { return nil }
        let y=year-years
        let d=min(day,Self.length(y,month))
        let target=y-(month<=months ? 1 : 0)
        let m=(month+11-months)%12+1
        guard let shifted=Day(target,m,min(d,Self.length(target,m))) else { return nil }
        return Self.from(shifted.ordinal-days)
    }
    var weekday:String { ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"][ordinal%7] }
    var short:String { "\(day) " + ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][month-1] }
    var label:String { "\(short) \(year)" }
}

struct Entry: Codable, Equatable {
    var census=false
    var day="", month="", year="", years="", months="", days="", name="", source=""
    static func number(_ s:String)->Int? {
        let t=s.trimmingCharacters(in:.whitespacesAndNewlines)
        guard t.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(t)
    }
    var event:Day? { Day(Self.number(year) ?? 0,Self.number(month) ?? 0,Self.number(day) ?? 0) }
    var steps:(years:Day,months:Day,days:Day)? {
        guard let y=event?.back(Self.number(years) ?? -1,0,0),
              let m=y.back(0,census || months.isEmpty ? 0 : Self.number(months) ?? -1,0),
              let d=m.back(0,0,census || days.isEmpty ? 0 : Self.number(days) ?? -1)
        else { return nil }
        return (y,m,d)
    }
    var birth:Day? { steps?.days }
    var valid:Bool { guard let birth else { return false }; return !census || birth.year>1 }
    var result:String {
        guard let birth, valid else { return "" }
        return census ? "\(birth.year-1) or \(birth.year)" : birth.label
    }
    var kind:String { census ? "Census" : "Headstone" }
    var problem:String {
        if event == nil { return "Enter a valid day, month and year (1–9999)." }
        if Self.number(years) == nil { return "Enter age in whole years, including zero." }
        if !valid { return "Use 0–11 months, 0–31 days and birth years after 0." }
        return ""
    }
    var named:Bool { [name,source].allSatisfy{ !$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty } }
}
struct Book: Codable, Equatable {
    var draft=Entry()
    var latest:Entry?
    var rows=[Entry]()
    static func read(_ data:Data)throws->Book {
        let decoder=JSONDecoder()
        if let old=try? decoder.decode([Entry].self,from:data) { return Book(latest:old.first,rows:old) }
        return try decoder.decode(Book.self,from:data)
    }
    func encoded()throws->Data { try JSONEncoder().encode(self) }
    static func quote(_ s:String)->String {
        let risky=s.trimmingCharacters(in:.whitespacesAndNewlines).first.map{"=+-@".contains($0)} ?? false
        return "\"" + (risky ? "'" : "") + s.replacingOccurrences(of:"\"",with:"\"\"") + "\""
    }
    var csv:String {
        var lines=["Ancestor,Source,Record,Record date,Years,Months,Days,Likely birth,Weekday"]
        for r in rows {
            let fields=[r.name,r.source,r.kind,r.event?.label ?? "\(r.day)/\(r.month)/\(r.year)",r.years,r.census ? "" : (r.months.isEmpty ? "0" : r.months),r.census ? "" : (r.days.isEmpty ? "0" : r.days),r.result,r.census ? "" : r.birth?.weekday ?? ""]
            lines.append(fields.map(Self.quote).joined(separator:","))
        }
        return lines.joined(separator:"\r\n")+"\r\n"
    }
}

@MainActor final class Ledger: ObservableObject {
    static let shared=Ledger()
    @Published var book=Book() { didSet { if ready { persist() } } }
    @Published var ready=false
    @Published var fault=""
    @Published var notice=""
    @Published var frame: Day?
    private var motion:Task<Void,Never>?
    private var writing=false, dirty=false, reading=false
    private let key="epitaph.json"
    func load() async {
        guard !ready,!reading else { return }
        reading=true
        defer { reading=false }
        fault=""
        do {
            if let data=try await DM.dataGet(key) { book=try Book.read(data) }
            ready=true
        } catch { fault="Couldn’t open the notebook. Original kept." }
    }
    func persist() {
        dirty=true
        guard !writing else { return }
        writing=true
        Task {
            defer { writing=false }
            while dirty {
                dirty=false
                do {
                    try await DM.dataSet(key,book.encoded())
                    fault=""
                } catch { fault="Changes unsaved. Check storage or export." }
            }
        }
    }
    func calculate(_ reduce:Bool) {
        let r=book.draft
        guard r.valid,let start=r.event,let end=r.birth else { notice=r.problem; return }
        motion?.cancel()
        frame=nil
        book.latest=r
        notice=""
        let span=start.ordinal-end.ordinal
        guard !reduce,span>0 else { return }
        motion=Task {
            let steps=min(span,10)
            for i in 0..<steps {
                guard !Task.isCancelled else { return }
                frame=Day.from(start.ordinal-span*i/steps)
                do { try await Task.sleep(for:.milliseconds(65)) } catch { return }
            }
            frame=nil
        }
    }
    func add(_ reduce:Bool) {
        let r=book.draft
        guard r.valid,r.named,!book.rows.contains(r) else { return }
        if book.latest != r { calculate(reduce) }
        book.rows.insert(r,at:0)
        book.draft=Entry(census:r.census)
        notice="Added to the notebook."
    }
    func export() async {
        do { _ = try await DM.saveFile(name:"Ancestors.csv",data:Data(book.csv.utf8)) }
        catch { notice="CSV wasn’t saved. Try exporting again." }
    }
}
