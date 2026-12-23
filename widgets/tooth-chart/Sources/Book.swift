import Foundation
import DockMagicKit
import SwiftUI

struct Day: Codable, Comparable, Equatable {
    var y:Int, m:Int, d:Int
    static var cal:Calendar {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = TimeZone(secondsFromGMT:0) ?? .current
        return c
    }
    static var today:Day {
        let p = Calendar(identifier:.gregorian).dateComponents([.year,.month,.day], from:Date())
        return Day(y:p.year ?? 2000,m:p.month ?? 1,d:p.day ?? 1)
    }
    static func <(a:Day,b:Day)->Bool { (a.y,a.m,a.d) < (b.y,b.m,b.d) }
    var valid:Bool {
        guard (1...9999).contains(y),(1...12).contains(m),(1...31).contains(d),
              let t = date else {return false}
        return Self.cal.component(.day,from:t)==d
    }
    var date:Date? { Self.cal.date(from:DateComponents(year:y,month:m,day:d)) }
    static let months = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".components(separatedBy:" ")
    var short:String { valid ? "\(Self.months[m-1]) \(d)" : "Unknown" }
    func tileDate(year:Int)->String {
        guard valid else {return "Unknown"}
        return y==year ? short : "\(Self.months[m-1]) \(y)"
    }
    var label:String { "\(short), \(y)" }
    func age(at end:Day)->String {
        guard valid,end.valid,self<=end,let a=date,let b=end.date else{return "Check dates"}
        let p = Self.cal.dateComponents([.year,.month,.day],from:a,to:b)
        let parts = [(p.year ?? 0,"year"),(p.month ?? 0,"month"),(p.day ?? 0,"day")]
        return self==end ? "Birth day" : parts.filter{$0.0>0}.map{ "\($0.0) \($0.1)" + ($0.0==1 ? "" : "s") }.joined(separator:", ")
    }
}
struct Memory: Codable,Equatable {
    var came:Day?
    var fell:Day?
    var gift:String?
}
struct Child:Codable,Equatable,Identifiable {
    var id=UUID()
    var name:String
    var birth:Day
    var teeth:[Int:Memory]=[:]
    static func position(_ i:Int)->String {
        let types=["central incisor","lateral incisor","canine","first molar","second molar"]
        return (i<10 ? "Upper " : "Lower ") + (i%10<5 ? "right " : "left ") + types[i%10<5 ? 4-i%10 : i%10-5]
    }
    var latest:(day:Day,index:Int,out:Bool)? {
        var best:(day:Day,index:Int,out:Bool)?
        for i in 0..<20 {
            if let t=teeth[i],let day=t.fell ?? t.came {
                if let b=best, b.day>day || (b.day==day && b.out) {continue}
                best=(day,i,t.fell != nil)
            }
        }
        return best
    }
    var lost:Int { teeth.values.filter{$0.fell != nil}.count }
    var valid:Bool {
        !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && birth.valid && teeth.allSatisfy { i,t in
            (0..<20).contains(i) && (t.fell != nil || t.gift == nil) &&
            (t.came ?? birth).valid && (t.fell ?? birth).valid &&
            birth <= (t.came ?? birth) && (t.came ?? birth) <= (t.fell ?? t.came ?? birth)
        }
    }
}
struct Book:Codable,Equatable {
    var kids:[Child]=[]
    var draft:String?
    var birthday:Day?
    var editingID:UUID?
    var version:Int?
    var valid:Bool {
        (version ?? 1)==1 && Set(kids.map(\.id)).count==kids.count && kids.allSatisfy(\.valid) && (birthday?.valid ?? true)
    }
    func encode()->String? {
        guard valid,let data=try? JSONEncoder().encode(self),data.count<=480000 else{return nil}
        return String(data:data,encoding:.utf8)
    }
    static func read(_ s:String)->Book? {
        let data=Data(s.utf8)
        let decoder=JSONDecoder()
        let b=(try? decoder.decode(Book.self,from:data)) ?? (try? decoder.decode([Child].self,from:data)).map{Book(kids:$0)}
        return b?.valid==true ? b : nil
    }
    static var sample:Book {
        var kid=Child(name:"Pip",birth:Day(y:2017,m:3,d:10))
        for i in 1...18 where i != 10 {
            kid.teeth[i]=Memory(came:Day(y:2018,m:5,d:i))
        }
        kid.teeth[14]?.fell=Day(y:2023,m:7,d:8)
        kid.teeth[14]?.gift="A shiny coin"
        kid.teeth[5]?.fell=Day(y:2024,m:4,d:18)
        return Book(kids:[kid])
    }
}
struct ChartHistory {
    private var steps:[Book]=[]
    private var group:UUID?
    var isEmpty:Bool { steps.isEmpty }
    var count:Int { steps.count }
    mutating func record(_ previous:Book, edit:UUID?=nil) {
        if edit != nil && group==edit { return }
        group=edit
        var snapshot=previous
        snapshot.draft=nil
        snapshot.birthday=nil
        snapshot.editingID=nil
        steps.append(snapshot)
        if steps.count>30 { steps.removeFirst() }
    }
    mutating func popLast()->Book? {
        group=nil
        return steps.popLast()
    }
}
struct Journey {
    let id=UUID()
    let tooth:Int
    let start=ContinuousClock.now
    static let duration=1.16
    var progress:Double {
        let elapsed=start.duration(to:.now).components
        return min(1,(Double(elapsed.seconds)+Double(elapsed.attoseconds)/1e18)/Self.duration)
    }
}
@MainActor final class Shelf:ObservableObject {
    static let shared=Shelf()
    @Published var book=Book()
    @Published var status="Opening"
    @Published var warning=""
    @Published var history=ChartHistory()
    @Published var flight:Journey?
    var loading=false, writing=false
    var pending:String?
    let key="tooth-chart"
    func load() async {
        guard !loading,!status.isEmpty else{return}
        loading=true
        defer{loading=false}
        do {
            if let raw=try await DM.storageGet(key) {
                guard let saved=Book.read(raw) else{status="Cannot read chart";return}
                book=saved
            }
            status=""
        } catch {status="Cannot open chart"}
    }
    func change(_ b:Book, remember:Bool=true, edit:UUID?=nil, flying:Int?=nil) {
        guard status.isEmpty,b != book else{return}
        guard let data=b.encode() else{warning="Change too large or invalid. Previous chart kept.";return}
        if remember {history.record(book,edit:edit)}
        if let flying {
            let trip=Journey(tooth:flying)
            flight=trip
            Task {
                try? await Task.sleep(for:.seconds(Journey.duration))
                if flight?.id==trip.id { flight=nil }
            }
        } else if edit==nil {flight=nil}
        book=b
        warning=""
        pending=data
        save()
    }
    func save(){
        guard !writing else{return}
        writing=true
        Task {
            defer{writing=false}
            while let raw=pending {
                pending=nil
                do {try await DM.storageSet(key,raw); warning=""}
                catch {pending=pending ?? raw;warning="Changes unsaved";return}
            }
        }
    }
}
