import Foundation

struct Day: Equatable {
    let y,m,d:Int
    static let months = "January February March April May June July August September October November December".components(separatedBy:" ")
    static func length(_ y:Int,_ m:Int)->Int {
        switch m {
        case 2: return y%4 == 0 && (y%100 != 0 || y%400 == 0) ? 29 : 28
        case 4,6,9,11:return 30
        default:return 31
        }
    }
    init(_ year:Int,_ month:Int,_ day:Int){
        y=min(9999,max(1,year))
        m=min(12,max(1,month))
        d=min(Self.length(y,m),max(1,day))
    }
    static func today(_ time:Date = Date())->Day{
        let c=Calendar(identifier:.gregorian).dateComponents([.year,.month,.day],from:time)
        return Day(c.year ?? 1,c.month ?? 1,c.day ?? 1)
    }
    var start:Int {
        let a=y-1
        return (365*a+a/4-a/100+a/400+(1..<m).reduce(0){$0+Self.length(y,$1)})%7
    }
    var month:String { Self.months[m-1] }
    var title:String { "\(d) \(month) \(y)" }
    var auc:Int { y+753 }
    var nones:Int { [3,5,7,10].contains(m) ? 7 : 5 }
    var ides:Int { nones+8 }
    var next:Bool { d>ides }
    var target:Int { next ? m%12+1 : m }
    var point:Int { d==1 || next ? 0 : d<=nones ? 1 : 2 }
    var bis:Bool { m==2 && Self.length(y,m)==29 && d==24 }
    var count:Int {
        if next { return Self.length(y,m)+2-d-(m==2 && Self.length(y,m)==29 && d<=24 ? 1:0) }
        return [1,nones,ides][point]-d+1
    }
    var anchor:String { ["Kalends","Nones","Ides"][point] }
    var prefix:String {
        if count==1 {return ""}
        if count==2 {return "pridie"}
        let numeral="0 I II III IV V VI VII VIII IX X XI XII XIII XIV XV XVI XVII XVIII XIX".components(separatedBy:" ")[count]
        return "a.d. "+(bis ? "bis ":"")+numeral
    }
    var glyphLines:[String] {
        let mark = ["Kal.","Non.","Id."][point]
        if count == 1 { return [mark, String(suffix.dropFirst(mark.count + 1))] }
        return [count == 2 ? "prid." : String(prefix.dropFirst(5)), mark]
    }
    func landmark(_ number:Int) -> String? {
        switch number {
        case 1: return "K"
        case nones: return "N"
        case ides: return "Id"
        default: return nil
        }
    }
    var weeks:Int { (start + Self.length(y,m) + 6) / 7 }
    var suffix:String {
        ["Kal.","Non.","Id."][point]+" "+"Ian. Feb. Mart. Apr. Mai. Iun. Iul. Aug. Sept. Oct. Nov. Dec.".components(separatedBy:" ")[target-1]
    }
    var short:String { prefix.isEmpty ? suffix : prefix+" "+suffix }
    var full:String {
        let stem="Ianuari Februari Marti April Mai Iuni Iuli August Septembr Octobr Novembr Decembr".components(separatedBy:" ")[target-1]
        let third=target==4 || target>=9
        if count==1 {return ["Kalendis","Nonis","Idibus"][point]+" "+stem+(third ? "ibus":"is")}
        let word="_ _ _ tertium quartum quintum sextum septimum octavum nonum decimum undecimum duodecimum tertium_decimum quartum_decimum quintum_decimum sextum_decimum septimum_decimum duodevicesimum undevicesimum".components(separatedBy:" ")[count].replacingOccurrences(of:"_",with:" ")
        let pre=count==2 ? "pridie" : "ante diem "+(bis ? "bis ":"")+word
        return pre+" "+["Kalendas","Nonas","Idus"][point]+" "+stem+(third ? "es":"as")
    }
    var explanation:String {
        let mark="the \(anchor) of \(Self.months[target-1]) (\([1,nones,ides][point]) \(Self.months[target-1]))"
        if count==1 {return "This is \(mark). On the named day itself, use the ablative without a countdown."}
        if count==2 {return "This is the day before \(mark). Counting both days gives two, so use pridie."}
        if m==2 && Self.length(y,m)==29 && d>=14 && d<=25 {
            return "Count both ends through 1 March. In leap years 24 and 25 February share day six. Bis marks 24 February. This date counts as day \(count)."
        }
        return "Count from \(d) \(month) through \(mark). Including both dates gives \(count) days."
    }
}

struct Record {
    var best:Int?
    init(_ raw:String?){
        if let raw, let n=Int(raw.hasPrefix("v1:") ? String(raw.dropFirst(3)):raw), (0...5).contains(n){best=n}
    }
    mutating func finish(_ score:Int){
        if (0...5).contains(score){ best=max(best ?? 0,score) }
    }
    var saved:String { best.map{"v1:\($0)"} ?? "" }
}
struct Question {
    let day:Day
    let options:[String]
    init(_ day:Day){
        self.day=day
        let others=(1...Day.length(day.y,day.m)).filter{$0 != day.d}.sorted{abs($0-day.d)<abs($1-day.d)}
        options=([day.short]+others.prefix(2).map{Day(day.y,day.m,$0).short}).shuffled()
    }
    static func round()->[Question]{
        let m=Int.random(in:1...12)
        return [Day(2026,m,1),Day(2026,m,Day(2026,m,31).ides-1),Day(2028,2,Int.random(in:24...25)),Day(2026,[3,5,7,10].randomElement() ?? 3,Int.random(in:8...13)),Day(2026,m,Int.random(in:16...28))].shuffled().map{Question($0)}
    }
}
