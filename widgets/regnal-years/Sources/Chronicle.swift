import Foundation

enum Civil {
    static let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
    static func days(_ y:Int,_ m:Int)->[Int] {
        guard (1154...1820).contains(y), (1...12).contains(m) else { return [] }
        let leap = y % 4 == 0 && (y < 1752 || y % 100 != 0 || y % 400 == 0)
        let count = [31,leap ? 29 : 28,31,30,31,30,31,31,30,31,30,31][m-1]
        return (1...count).filter { !(y == 1752 && m == 9 && (3...13).contains($0)) }
    }
    static func valid(_ d:Int)->Bool { days(d/10000,d/100%100).contains(d%100) }
    static func show(_ d:Int)->String {
        guard valid(d) else { return "Invalid date" }
        return "\(d%100) \(months[d/100%100-1]) \(d/10000)"
    }
    static func before(_ d:Int)->Int {
        guard valid(d) else { return 0 }
        if d == 17520914 { return 17520902 }
        if d%100 > 1 { return d-1 }
        let y = d/10000 - (d%10000 == 101 ? 1 : 0)
        let m = d%10000 == 101 ? 12 : d/100%100-1
        return y*10000+m*100+(days(y,m).last ?? 31)
    }
    static func ascension(_ y:Int)->Int {
        let moon = (19*(y%19)+15)%30
        let sunday = (2*(y%4)+4*(y%7)-moon+34)%7
        let may = moon+sunday
        return y*10000 + (may > 31 ? 569+may : 500+may)
    }
    static func position(_ d:Int)->Double {
        guard valid(d) else { return 0 }
        let y = d/10000
        let elapsed = (1..<(d/100%100)).reduce(0){ $0+days(y,$1).count } + (days(y,d/100%100).firstIndex(of:d%100) ?? 0)
        return Double(y-1154)+Double(elapsed)/Double(y == 1752 ? 355 : 337+days(y,2).count)
    }
}
struct Span: Identifiable {
    let name:String
    let number:String
    let start:Int
    let end:Int
    let note:String
    var id:String { name+number }
    var title:String { number+" "+name }
    var range:String { Civil.show(start)+" – "+Civil.show(end) }
}
struct Reign: Identifiable {
    let name:String
    let start:Int
    let end:Int
    let note:String
    var id:Int { start }
    init(_ name:String,_ start:Int,_ end:Int,_ note:String = "") {
        self.name=name
        self.start=start
        self.end=end
        self.note=note
    }
    var spans:[Span] {
        var result:[Span]=[]
        var date=start
        while date <= end {
            let y=date/10000
            var n=String(y-start/10000+1)
            var next=(y+1)*10000+start%10000
            switch name {
            case "John": next=Civil.ascension(y+1)
            case "William III":
                // The royal style changed in December, the anniversary did not.
                n=String(y-1689+1)
                next=(y+1)*10000+213
            case "Henry VI" where start == 14701009: n="49"
            case "Philip & Mary":
                let july=date%10000 == 706
                n="\(y-1553-(july ? 1 : 0)) & \(y-1552)"
                next=july ? y*10000+725 : (y+1)*10000+706
            case "George II" where y>=1752: next=(y+1)*10000+622
            default: break
            }
            result.append(Span(name:name,number:n,start:date,end:next>end ? end : Civil.before(next),note:note))
            date=next
        }
        return result
    }
}
enum Rolls {
    static let kings:[Reign]=[
        .init("Henry II",11541219,11890706,"Counted from coronation."),
        .init("Richard I",11890903,11990406,"Counted from coronation."),
        .init("John",11990527,12161019,"Approximate · Years begin on Ascension Day, a movable feast."),
        .init("Henry III",12161028,12721116,"Counted from coronation. Louis disputed the crown until 1217."),
        .init("Edward I",12721120,13070707),
        .init("Edward II",13070708,13270120,"Deposed in January 1327."),
        .init("Edward III",13270125,13770621),
        .init("Richard II",13770622,13990929,"Deposed in September 1399."),
        .init("Henry IV",13990930,14130320,"Disputed succession after Richard II’s deposition."),
        .init("Henry V",14130321,14220831),
        .init("Henry VI",14220901,14610304,"Interrupted · Restored in 1470 as year 49."),
        .init("Edward IV",14610304,14830409,"Interrupted in 1470–71 · Official numbering continues."),
        .init("Henry VI",14701009,14710411,"Restored · Year 49 is also year 1 of the restoration."),
        .init("Edward V",14830409,14830625,"Disputed · Deposed before coronation."),
        .init("Richard III",14830626,14850822,"Disputed succession after Edward V."),
        .init("Henry VII",14850822,15090421,"Disputed · Bosworth accession."),
        .init("Henry VIII",15090422,15470128),
        .init("Edward VI",15470128,15530706),
        .init("Jane Grey",15530710,15530719,"Disputed · Proclaimed 10 July. Mary’s official years overlap."),
        .init("Mary I",15530706,15540724,"Disputed by Jane Grey. Joint rule begins 25 July 1554."),
        .init("Philip & Mary",15540725,15581117,"Philip first, Mary second · Mary counts from 6 Jul 1553."),
        .init("Elizabeth I",15581117,16030324),
        .init("James I",16030324,16250327),
        .init("Charles I",16250327,16490130,"Civil war · Executed 30 Jan 1649."),
        .init("Charles II",16490130,16850206,"Interregnum until 29 May 1660 · Earlier years retrospective."),
        .init("James II",16850206,16881211,"Disputed end · Flight taken as abdication."),
        .init("William III & Mary II",16890213,16941227,"Joint rule · William continues alone in year 6."),
        .init("William III",16941228,17020308,"Sole rule · Year 6 continues. Each new year begins on 13 February."),
        .init("Anne",17020308,17140801),
        .init("George I",17140801,17270611),
        .init("George II",17270611,17601025,"Calendar reform · Anniversary shifts to 22 June from 1753."),
        .init("George III",17601025,18200129)
    ]
    static let all=kings.flatMap(\.spans)
    static func matches(_ date:Int)->[Span] {
        guard Civil.valid(date) else { return [] }
        return all.reversed().filter { ($0.start...$0.end).contains(date) }
    }
    static func find(_ name:String,_ number:String)->Span? {
        all.first { $0.name == name && $0.number == number }
    }
}
struct Lookup: Codable, Equatable {
    var day:Int
    var choice:String?
    var span:Span? {
        let list=Rolls.matches(day)
        return list.first { $0.id == choice } ?? list.first
    }
    func encode()->String? {
        guard let data=try? JSONEncoder().encode(self) else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw:String)->Lookup? {
        let item=(try? JSONDecoder().decode(Self.self,from:Data(raw.utf8))) ?? Lookup(day:Int(raw) ?? 0)
        return Civil.valid(item.day) ? item : nil
    }
}
