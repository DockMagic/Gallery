import Foundation
import DockMagicKit
import SwiftUI

let ceilingCents = 999_999_999_999_999
func cents(_ input:String, locale:Locale = .current) -> Int? {
    var s = input.trimmingCharacters(in:.whitespacesAndNewlines)
    guard !s.isEmpty, s.count <= 32 else {return nil}
    let decimal = locale.decimalSeparator ?? "."
    let group = locale.groupingSeparator ?? ","
    if !group.isEmpty && group != decimal && s.contains(group) {
        let parts = s.components(separatedBy:decimal)
        let groups = (parts.first ?? "").components(separatedBy:group)
        guard (1...3).contains(groups.first?.count ?? 0), groups.dropFirst().allSatisfy({$0.count == 3}),
              !parts.dropFirst().contains(where:{$0.contains(group)}) else {return nil}
        s = s.replacingOccurrences(of:group,with:"")
    }
    let a = s.components(separatedBy:decimal)
    guard a.count <= 2, a.allSatisfy({$0.utf8.allSatisfy{(48...57).contains($0)}}),
          let whole = Int(a.first ?? ""), whole <= ceilingCents/100 else {return nil}
    let tail = a.count == 2 ? a[1] : ""
    guard tail.count <= 2, let fraction = Int((tail+"00").prefix(2)) else {return nil}
    return whole*100+fraction
}
func amount(_ n:Int)->String {
    String(n/100)+(Locale.current.decimalSeparator ?? ".")+String(format:"%02d",n%100)
}
func money(_ n:Int)->String {"$"+amount(n)}
let days = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
var calendar:Calendar {
    var c = Calendar(identifier:.gregorian)
    c.locale = Locale(identifier:"en_US")
    c.timeZone = TimeZone(secondsFromGMT:0) ?? .current
    return c
}
func dateOf(_ day:Int)->Date {Date(timeIntervalSince1970:Double(day)*86400)}
func today(_ date:Date = Date())->Int {Int(floor((date.timeIntervalSince1970+Double(TimeZone.current.secondsFromGMT(for:date)))/86400))}
func weekday(_ day:Int)->Int {((day%7+11)%7)}
func stamp(_ day:Int)->String {
    let d = calendar.dateComponents([.day,.month,.year],from:dateOf(day))
    return String(format:"%02d %@ %04d",d.day ?? 1,calendar.shortMonthSymbols[(d.month ?? 1)-1],d.year ?? 1)
}
struct Policy:Codable,Equatable {
    var day:Int, weekly:Int, weekdayIndex:Int, rate:Int
}
struct Entry:Codable,Equatable,Identifiable {
    var id = UUID()
    var day:Int, delta:Int, note:String
}
struct Line:Identifiable {
    var id:String, day:Int, note:String, delta:Int, balance:Int
    var manual:UUID?
}
enum BankIssue:Error,LocalizedError {
    case invalid, negative, overflow
    var errorDescription:String? {
        switch self {
        case .negative:return "That would put the account below zero."
        case .overflow:return "Balance exceeds the supported range."
        case .invalid:return "Check the saved dates and amounts."
        }
    }
}
struct Book:Codable,Equatable,Identifiable {
    var id = UUID()
    var name:String, policies:[Policy], entries:[Entry] = []
    // All transactions append in calendar order. Edits retain their position.
    var seen:Int?
    func pending(in lines:[Line]) -> ArraySlice<Line> {
        lines.dropFirst(max(0,seen ?? 0))
    }
    mutating func acknowledge(_ id:String,in lines:[Line]) {
        guard pending(in:lines).first?.id == id else {return}
        seen=max(0,seen ?? 0)+1
    }
    mutating func removeEntry(_ id:UUID,in lines:[Line]) {
        if let i=lines.firstIndex(where:{$0.manual==id}), i < (seen ?? 0) {
            seen=(seen ?? 1)-1
        }
        entries.removeAll{$0.id==id}
    }
    func policy(_ day:Int)->Policy {policies.last(where:{$0.day<=day}) ?? Policy(day:day,weekly:0,weekdayIndex:0,rate:0)}
    func due(_ day:Int)->Int {
        for i in 1...7 where weekday(day+i)==policy(day+i).weekdayIndex {return i}
        return 7
    }
    func ledger(_ end:Int, forecastFrom:Int? = nil, save:Int = 100) throws -> [Line] {
        guard let start = policies.first?.day, (-100000...200000).contains(start),end>=start,end<=start+50000,
              (0...100).contains(save),!name.isEmpty,
              policies.allSatisfy({(start...end+1).contains($0.day) && (1...ceilingCents).contains($0.weekly) && (0...6).contains($0.weekdayIndex) && (0...10000).contains($0.rate)}),
              policies.map(\.day)==policies.map(\.day).sorted(),
              entries.allSatisfy({(start...end).contains($0.day) && (-ceilingCents...ceilingCents).contains($0.delta)}),
              Set(entries.map(\.id)).count==entries.count else {throw BankIssue.invalid}
        let indexed = Dictionary(grouping:entries,by: \.day)
        var lines:[Line]=[], balance=0, low=0, index=0
        for day in start...end {
            func post(_ note:String,_ delta:Int,_ manual:UUID?=nil) throws {
                balance += delta
                guard balance>=0 else {throw BankIssue.negative}
                guard balance<=ceilingCents else {throw BankIssue.overflow}
                low=min(low,balance)
                lines.append(Line(id:manual?.uuidString ?? "\(day)"+note,day:day,note:note,delta:delta,balance:balance,manual:manual))
            }
            if day>start && calendar.component(.day,from:dateOf(day))==1 {
                let rate=policies[index].rate
                let credit=(low/10000)*rate + ((low%10000)*rate+5000)/10000
                if rate>0 {try post("Interest · "+amount(rate)+"%",credit)}
                low=balance
            }
            while index+1<policies.count && policies[index+1].day<=day {index+=1}
            let p=policies[index]
            if weekday(day)==p.weekdayIndex {
                try post("Pocket money",p.weekly)
                if let from=forecastFrom, day>from && save<100 {
                    try post("Spending",-((p.weekly*(100-save)+50)/100))
                }
            }
            for e in indexed[day] ?? [] {try post(e.note,e.delta,e.id)}
        }
        return lines
    }
    func projection(_ day:Int,_ save:Int)throws->Int {
        guard let next=calendar.date(byAdding:.year,value:1,to:dateOf(day)) else {throw BankIssue.invalid}
        return try ledger(Int(next.timeIntervalSince1970/86400),forecastFrom:day,save:save).last?.balance ?? 0
    }
}
struct Shelf:Codable,Equatable {
    var books:[Book]=[], selected:UUID?, through:Int=0
    var active:Book? {books.first{$0.id==selected} ?? books.first}
    mutating func prepareBookmarks(on day:Int) throws {
        for i in books.indices {
            let lines=try books[i].ledger(day)
            // Older saves only recorded the last day processed by the bank.
            let prior=books[i].seen ?? lines.prefix{$0.day<=through}.count
            books[i].seen=min(lines.count,max(0,prior))
        }
    }
    func encoded()throws->String {
        let data=try JSONEncoder().encode(self)
        guard data.count<500000 else {throw BankIssue.overflow}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String?)throws->Shelf {
        guard let raw else {return Shelf()}
        let data=Data(raw.utf8)
        let result:Shelf
        if let legacy=try? JSONDecoder().decode([Book].self,from:data) {result=Shelf(books:legacy)}
        else {result=try JSONDecoder().decode(Self.self,from:data)}
        guard Set(result.books.map(\.id)).count==result.books.count else {throw BankIssue.invalid}
        return result
    }
}

final class Bank:ObservableObject {
    static let shared=Bank()
    @Published var shelf=Shelf()
    @Published var rows:[Line]=[]
    @Published var ready=false; @Published var busy=false; @Published var failure=false
    @Published var warning=""
    @Published var printing:String?
    @Published var draft:Draft?
    private var bookmarkWrite:Task<Void,Never>?
    @MainActor func markShown(child:UUID,line:String,all:Bool) {
        guard ready,!busy,child==shelf.active?.id,
              let i=shelf.books.firstIndex(where:{$0.id==child}),
              shelf.books[i].pending(in:rows).first?.id==line else {return}
        if all {shelf.books[i].seen=rows.count}
        else {shelf.books[i].acknowledge(line,in:rows)}
        let previous=bookmarkWrite
        let snapshot=shelf
        bookmarkWrite=Task {
            await previous?.value
            do {try await DM.storageSet("passbooks",try snapshot.encoded())}
            catch {warning="Couldn’t save your place. Some lines may replay."}
        }
    }
    private var job:Task<Void,Never>?
    var day:Int {shelf.through}
    var balance:Int {rows.last?.balance ?? 0}
    static func example(_ state:PreviewState?)->Bank {
        let b=Bank()
        b.failure=state == .failed
        b.ready=state != .loading && !b.failure
        if state == .empty || !b.ready {return b}
        let d=20640
        let child=Book(name:"Ivy",policies:[Policy(day:d-42,weekly:1000,weekdayIndex:weekday(d+3),rate:200)],entries:[Entry(day:d-16,delta:2000,note:"Birthday gift"),Entry(day:d-1,delta:-475,note:"Sketchbook")])
        b.shelf=Shelf(books:[child],selected:child.id,through:d)
        b.rows=(try? child.ledger(d)) ?? []
        return b
    }
    @MainActor func load() async {
        guard !busy,!ready else {return}
        busy=true
        failure=false
        do {
            var saved=try Shelf.read(try await DM.storageGet("passbooks"))
            let day=max(saved.through,today())
            try saved.prepareBookmarks(on:day)
            shelf=saved
            rows=try saved.active?.ledger(day) ?? []
            ready=true
            busy=false
            await commit(saved,opening:true)
        } catch {failure=true;busy=false}
    }
    @MainActor func refresh() async {
        if !ready {if !failure {await load()}}
        else if today()>day {await commit(shelf)}
    }
    @MainActor func commit(_ next:Shelf,opening:Bool=false) async {
        guard ready,!busy else {return}
        busy=true
        defer {busy=false}
        var copy=next
        copy.through=max(today(),shelf.through)
        do {
            let lines=try copy.active?.ledger(copy.through) ?? []
            let changed=copy.active?.id != shelf.active?.id
            let old=Set(rows.map(\.id))
            let newChild=changed && !shelf.books.contains(where:{$0.id==copy.selected})
            let additions=lines.filter { line in
                if opening {return line.day>shelf.through}
                return newChild || (!changed && !old.contains(line.id))
            }
            await bookmarkWrite?.value
            if copy != shelf {try await DM.storageSet("passbooks",try copy.encoded())}
            shelf=copy
            rows=lines
            warning=""
            job?.cancel()
            printing=nil
            if !additions.isEmpty && !MotionPreference.reduced {
                printing=additions.first?.id
                job=Task {
                    for row in additions {
                        if Task.isCancelled {return}
                        if MotionPreference.reduced {printing=nil;return}
                        printing=row.id
                        do {try await Task.sleep(for:.milliseconds(680))} catch {return}
                    }
                    printing=nil
                }
            }
        } catch {
            warning=(error as? BankIssue)?.errorDescription ?? "Couldn’t save. Please retry."
            if opening {failure=true;ready=false}
        }
    }
}
enum MotionPreference { @MainActor static var reduced=false }
struct Draft {
    var child:Bool, editing=false, spending=false, entry:UUID? = nil
    var label="",value="",rate="0",week=5
}
