import Foundation

struct Place: Codable, Equatable {
    var name:String
    var latitude, longitude:Double
    var admin1:String?
    var country:String?
    var title:String { [name,admin1,country].compactMap{$0}.joined(separator:", ") }
    var valid:Bool { !name.isEmpty && abs(latitude)<=90 && abs(longitude)<=180 }
    var url:String { "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&hourly=temperature_2m&timezone=auto&forecast_days=9&past_days=1&timeformat=unixtime" }
    static func search(_ text:String)->String? {
        let q=text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard q.count>=2, q.utf8.count<=300, let s=q.addingPercentEncoding(withAllowedCharacters:.alphanumerics) else{return nil}
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(s)&count=5&language=en"
    }
}
struct Matches:Decodable { var results:[Place]? }
func degrees(_ value:Double)->String {
    guard value.isFinite, abs(value)<=100 else{return "—"}
    let n=(value*10).rounded()
    let s=n==0 ? "0" : String(format:n.truncatingRemainder(dividingBy:10)==0 ? "%.0f":"%.1f",n/10)
    return s.replacingOccurrences(of:"-",with:"−")+"°"
}
struct Night:Codable {
    var start,end:Date
    var low:Double
    var hours:Int
    var valid:Bool { abs(low)<=100 && (0...14).contains(hours) && (36000...50400).contains(end.timeIntervalSince(start)) && abs(start.timeIntervalSince1970)<1e11 }
}
struct Weather:Decodable {
    struct Hours:Decodable { var time:[Double]; var temperature_2m:[Double?] }
    var timezone:String
    var hourly:Hours
    func nights(now:Date,count:Int=8)->[Night] {
        guard let zone=TimeZone(identifier:timezone), hourly.time.count==hourly.temperature_2m.count, (1...8).contains(count) else{return []}
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=zone
        let offset=cal.component(.hour,from:now)<6 ? -1:0
        var output=[Night]()
        for i in offset..<(offset+count) {
            guard let day=cal.date(byAdding:.day,value:i,to:now),
                  let start=cal.date(bySettingHour:18,minute:0,second:0,of:day),
                  let end=cal.nextDate(after:start,matching:DateComponents(hour:6,minute:0),matchingPolicy:.nextTime) else{return []}
            var values=[Double]()
            var unique=Set<Double>()
            for (stamp,t) in zip(hourly.time,hourly.temperature_2m) where stamp>=start.timeIntervalSince1970 && stamp<end.timeIntervalSince1970 {
                guard let t, abs(t)<=100, unique.insert(stamp).inserted else{return []}
                values.append(t)
            }
            guard let low=values.min(), Double(values.count)==(end.timeIntervalSince(start)/3600).rounded() else{return []}
            output.append(Night(start:start,end:end,low:low,hours:values.filter{$0<0}.count))
        }
        return output
    }
}
struct Chore:Codable,Identifiable {
    var id=UUID()
    var text:String
    var done=false
}
struct Cottage:Codable {
    var place:Place?
    var limit = -2
    var chores=[Chore]()
    var query="",draft=""
    var nights=[Night]()
    var zone="UTC"
    var fetched:Date?
    var spell:DateInterval?
    var failed=false
    init(){}
    enum Key:String,CodingKey {case place,limit,chores,query,draft,nights,zone,fetched,spell,failed}
    init(from decoder:Decoder)throws {
        let d=try decoder.container(keyedBy:Key.self)
        place=try d.decodeIfPresent(Place.self,forKey:.place)
        limit=min(10,max(-40,(try? d.decode(Int.self,forKey:.limit)) ?? -2))
        chores=try d.decodeIfPresent([Chore].self,forKey:.chores) ?? []
        query=(try? d.decode(String.self,forKey:.query)) ?? ""
        draft=(try? d.decode(String.self,forKey:.draft)) ?? ""
        zone=(try? d.decode(String.self,forKey:.zone)) ?? "UTC"
        fetched=try? d.decode(Date.self,forKey:.fetched)
        failed=(try? d.decode(Bool.self,forKey:.failed)) ?? false
        spell=try? d.decode(DateInterval.self,forKey:.spell)
        let saved=(try? d.decode([Night].self,forKey:.nights)) ?? []
        if place?.valid != true {place=nil}
        if place != nil, saved.allSatisfy({$0.valid}), TimeZone(identifier:zone) != nil {nights=saved}
    }
    func label(_ date:Date,_ format:String)->String {
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_GB")
        f.timeZone=TimeZone(identifier:zone)
        f.dateFormat=format
        return f.string(from:date)
    }
    func week(_ now:Date)->[Night] {
        let future=nights.filter{$0.end>now}
        return Array((future.count>=7 ? future:nights).prefix(7))
    }
    static let freshFor:TimeInterval = 3 * 3600

    func nextChange(after now:Date) -> Date? {
        guard let fetched, !nights.isEmpty else { return nil }
        var deadlines = [Date]()
        if !old(now) { deadlines.append(fetched.addingTimeInterval(Self.freshFor)) }
        // Only the first two rollovers can change a seven-night slice of eight.
        if nights.count == 8 {
            deadlines += nights.prefix(2).map { $0.end }
        }
        return deadlines.filter { $0 > now }.min()
    }

    func old(_ now:Date)->Bool {
        failed || now.timeIntervalSince(fetched ?? .distantPast)>=Self.freshFor || nights.filter{$0.end>now}.count<7
    }
    mutating func prepare(_ now:Date){
        guard !old(now) else{return}
        let run=week(now).drop(while:{$0.low>=Double(limit)}).prefix(while:{$0.low<Double(limit)})
        guard let first=run.first,let last=run.last else{return}
        let next=DateInterval(start:first.start,end:last.end)
        if spell?.intersects(next) != true {
            for i in chores.indices {chores[i].done=false}
        }
        spell=next
    }
    mutating func add(){
        let s=draft.trimmingCharacters(in:.whitespacesAndNewlines)
        if !s.isEmpty {chores.append(Chore(text:s));draft=""}
    }
}

extension Cottage {
    var suggestions:[String] {
        ["Drain outside tap","Lag loft pipes","Leave heating low"].filter { title in
            !chores.contains { $0.text.caseInsensitiveCompare(title) == .orderedSame }
        }
    }
    mutating func suggest(_ title:String) {
        guard suggestions.contains(title) else { return }
        chores.append(Chore(text:title))
    }
}
