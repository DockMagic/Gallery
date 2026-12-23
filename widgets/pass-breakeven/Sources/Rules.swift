import Foundation

enum Day {
 static var cal: Calendar { var c = Calendar(identifier:.gregorian); c.firstWeekday = 2; return c }
 // Use the local civil day, preserving the existing ordinal for Jan 1, 1970.
 static let epochDay = 719163
 static func key(_ date: Date) -> Int {
    let localSeconds = date.timeIntervalSince1970 + Double(cal.timeZone.secondsFromGMT(for: date))
    return epochDay + Int(floor(localSeconds / 86400))
 }
 static func date(_ n:Int) -> Date {
    let calendar = cal
    let base = calendar.date(from: DateComponents(year:1970, month:1, day:1, hour:12)) ?? Date(timeIntervalSince1970:43200)
    return calendar.date(byAdding:.day,value:n-epochDay,to:base) ?? base
 }
 static func monday(_ n:Int)->Int { n - (cal.component(.weekday,from:date(n))+5)%7 }
 static func month(_ n:Int,_ shift:Int=0)->Int {
    let d = date(n)
    let first = date(n-cal.component(.day,from:d)+1)
    return key(cal.date(byAdding:.month,value:shift,to:first) ?? first)
 }
 static func label(_ n:Int,_ pattern:String="MMM d, yyyy")->String {
    let f = DateFormatter(); f.locale = Locale(identifier:"en_US"); f.dateFormat = pattern
    return f.string(from:date(n))
 }
}
func money(_ cents:Int)->String {
 let r = cents%100
 return String(cents/100)+(r == 0 ? "" : String(format:".%02d",r))
}
struct Rates: Codable, Equatable {
 var fare:Int
 var price:Int
 var daily:Int?
 var weekly:Int?
 var target:Int { (price-1)/max(1,fare)+1 }
 static func parse(_ raw:String, locale:Locale = .current)->Int? {
    var s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
    guard !s.isEmpty, s.count <= 32 else {return nil}
    let group = locale.groupingSeparator ?? ","
    if s.contains(group), let whole = s.components(separatedBy:locale.decimalSeparator ?? ".").first {
        let chunks = whole.components(separatedBy:group)
        if chunks.count>1, (1...3).contains(chunks[0].count), chunks.dropFirst().allSatisfy({$0.count==3}) {
            s = s.replacingOccurrences(of:group,with:"")
        }
    }
    let p = s.replacingOccurrences(of:",",with:".").components(separatedBy:".")
    guard p.count<=2, p.allSatisfy({$0.allSatisfy{$0.isASCII && $0.isNumber}}),
          let a = Int(p[0].isEmpty ? "0":p[0]), a<=99999999 else{return nil}
    let b = p.count==2 ? p[1]:""
    guard b.count<=2, let frac = Int((b+"00").prefix(2)), a+frac>0 else{return nil}
    return a*100+frac
 }
 var valid:Bool { [fare,price,daily ?? 1,weekly ?? 1].allSatisfy{(1...9999999999).contains($0)} }
}
struct Total {
 var rides=0, cost=0
 func verdict(_ price:Int)->String {
    cost == price ? "Same cost" : (cost>price ? "Pass saves ":"Singles save ")+money(abs(cost-price))
 }
}
struct Book:Codable {
 var anchor = Day.key(Date())
 var length = 30
 var prices:[Int:Rates] = [:]
 var rides:[Int:Int] = [:]
 var plans:Set<Int> = []
 var draft:[String]? = nil
 var proposed:Int? = nil
 var version:Int? = 1
 func start(_ day:Int)->Int {
    day - ((day-anchor)%length+length)%length
 }
 func rate(_ day:Int)->Rates? {
    prices[prices.keys.filter{$0<=start(day)}.max() ?? prices.keys.min() ?? 0]
 }
 func total(_ day:Int, planning:Bool=false)->Total {
    guard let r=rate(day) else{return Total()}
    let first=start(day)
    var sum=Total(), week=0
    let monday=Day.monday(first)
    for d in monday..<(first+length) {
        if (d-monday)%7==0 {week=0}
        let count = planning ? (plans.contains(d) ? 2:0) : (rides[d] ?? 0)
        let current=d<first ? (rate(d) ?? r):r
        let charge=min(count*current.fare,current.daily ?? Int.max,max(0,(current.weekly ?? Int.max)-week))
        week+=charge
        if d>=first {sum.rides+=count; sum.cost+=charge}
    }
    return sum
 }
 func fields(_ day:Int)->[String] {
    let r=rate(day)
    return [r.map{money($0.fare)} ?? "",r.map{money($0.price)} ?? "",r?.daily.map(money) ?? "",r?.weekly.map(money) ?? "",String(length)]
 }
 mutating func apply(_ day:Int)->Bool {
    let f=draft ?? fields(day)
    guard f.count==5, let a=Rates.parse(f[0]),let b=Rates.parse(f[1]),let l=Int(f[4]),(1...3660).contains(l) else{return false}
    let c=Rates.parse(f[2]),w=Rates.parse(f[3])
    guard (f[2].isEmpty || c != nil),(f[3].isEmpty || w != nil) else{return false}
    anchor=proposed ?? anchor; length=l
    prices[start(day)]=Rates(fare:a,price:b,daily:c,weekly:w)
    proposed=nil; draft=nil
    return true
 }
 static func read(_ s:String)throws->Book {
    let b=try JSONDecoder().decode(Book.self,from:Data(s.utf8))
    let days=1...3652059
    guard (b.version ?? 1)==1, days.contains(b.anchor),days.contains(b.proposed ?? b.anchor),
          (1...3660).contains(b.length), b.draft?.count ?? 5 == 5,
          b.prices.allSatisfy({(-3660...3652059).contains($0.key) && $0.value.valid}),
          b.rides.allSatisfy({days.contains($0.key) && (1...100000).contains($0.value)}),
          b.plans.allSatisfy(days.contains) else{throw CocoaError(.fileReadCorruptFile)}
    return b
 }
 func encoded()throws->String {String(decoding:try JSONEncoder().encode(self),as:UTF8.self)}
}

struct PunchCard {
    let rides: Int
    let target: Int
    var punched: Int { min(rides, target) }
    var bonus: Int { max(0, rides - target) }
    var fraction: Double { Double(punched) / Double(max(1, target)) }
    var explanation: String {
        let left = target - punched
        if bonus > 0 { return "\(bonus) bonus punch" + (bonus == 1 ? "" : "es") + " beyond the fare-only target" }
        if left == 0 { return "Break-even target reached (fare only)" }
        return "\(left) more ride" + (left == 1 ? "" : "s") + " to break even (fare only)"
    }
}

extension Total {
    func runningComparison(_ price: Int) -> String {
        if price == cost { return "So far: same cost" }
        return "So far: " + (cost < price ? "singles" : "pass") + " cheaper by " + money(abs(price-cost))
    }
}
