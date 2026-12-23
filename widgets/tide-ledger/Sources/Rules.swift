import SwiftUI
import DockMagicKit

let ports = [("9414290","San Francisco"),("9447130","Seattle"),("9410170","San Diego"),("8443970","Boston"),("8518750","The Battery"),("8724580","Key West"),("1612340","Honolulu")]
func fmt(_ pattern:String)->DateFormatter {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.timeZone = TimeZone(secondsFromGMT:0)
    f.dateFormat = pattern
    return f
}
let clockFace = fmt("HH:mm"), dayFace = fmt("EEE d"), stamp = fmt("yyyy-MM-dd HH:mm"), queryDate = fmt("yyyyMMdd")
func station(_ s:String)->String? {
    let x = s.trimmingCharacters(in:.whitespacesAndNewlines)
    return x.count == 7 && x.utf8.allSatisfy{(48...57).contains($0)} ? x : nil
}
func number(_ n:Double)->String {
    String(format:"%.2f",abs(n)<0.005 ? 0:n)
}
struct Turn:Codable {
    var utc:Date
    var local:Date // wall clock represented on a neutral calendar
    var m:Double
    var high:Bool
    var time:String { clockFace.string(from:local) }
    var kind:String { high ? "High":"Low" }
    var trend:String { high ? "Rising":"Falling" }
    func window(_ limit:Double)->Bool {
        !high && m < limit && time >= "06:00" && time <= "20:00"
    }
    var valid:Bool {
        abs(m)<=50 && abs(utc.timeIntervalSince1970)<1e10 && abs(local.timeIntervalSince(utc))<=50400
    }
}
enum TideError:Error { case invalid }
struct Feed:Decodable {
    struct Line:Decodable { let t,v,type:String }
    let predictions:[Line]
    static func parse(_ s:String)throws->[Turn] {
        let rows = try JSONDecoder().decode(Self.self,from:Data(s.utf8)).predictions
        guard !rows.isEmpty, rows.count<=150 else {throw TideError.invalid}
        return try rows.map { r in
            guard let t = stamp.date(from:r.t),stamp.string(from:t)==r.t,
                  let m = Double(r.v),abs(m)<=50,["H","L"].contains(r.type) else {throw TideError.invalid}
            return Turn(utc:t,local:t,m:m,high:r.type=="H")
        }
    }
    static func pair(_ g:[Turn],_ l:[Turn])throws->[Turn] {
        // Match consecutive extrema, allowing the two requests to start on different tides.
        var best = [Turn]()
        for shift in -10...10 {
            var run = [Turn]()
            for (i,a) in g.enumerated() where l.indices.contains(i+shift) {
                let b = l[i+shift], delta = b.local.timeIntervalSince(a.utc)
                guard a.high==b.high,a.m==b.m,abs(delta)<=50400,delta.truncatingRemainder(dividingBy:900)==0,
                      run.last.map({a.utc > $0.utc && abs(delta-$0.local.timeIntervalSince($0.utc))<=3600}) ?? true
                else {run=[];continue}
                run.append(Turn(utc:a.utc,local:b.local,m:a.m,high:a.high))
                if run.count>best.count { best=run }
            }
        }
        guard best.count>=2 else {throw TideError.invalid}
        return best
    }
}
struct Book:Codable {
    var id:String = ""
    var draft = ""
    var feet = true
    var limit = "1.00" { didSet { original=nil; exact=nil } }
    var original:String?
    var exact:Double?
    var turns = [Turn]()
    var fetched:Date?
    var unit:String { feet ? "ft":"m" }
    var factor:Double { feet ? 0.3048:1 }
    func height(_ t:Turn)->String { number(t.m/factor) }
    var threshold:Double? {
        let x = limit.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        guard let n=Double(x),abs(n*factor)<=50,x.allSatisfy({"0123456789.-+".contains($0)}) else {return nil}
        if let exact,abs(exact)<=50,number(exact/factor)==x {return exact}
        return n*factor
    }
    mutating func switchUnits(){
        let old=threshold, prior=original, typed=limit
        feet.toggle()
        if let old {
            limit=prior ?? number(old/factor)
            if prior == nil {original=typed; exact=old}
        }
    }
    func next(_ now:Date)->Turn? { turns.first{$0.utc>now} }
    func wallTime(_ now:Date)->Date {
        let t = turns.last{$0.utc<=now} ?? turns.first
        return now.addingTimeInterval(t.map{$0.local.timeIntervalSince($0.utc)} ?? 0)
    }
    func chartChange(_ now:Date)->Date? {
        guard let event=nextChange(now,tile:false) else {return nil}
        // Twenty minutes moves the marker about one point on the weekly plot.
        let next=(floor(now.timeIntervalSince1970/1200)+1)*1200
        return min(event,Date(timeIntervalSince1970:next))
    }
    func today(_ now:Date)->Date {
        let local=wallTime(now)
        return Date(timeIntervalSince1970:floor(local.timeIntervalSince1970/86400)*86400)
    }
    func level(_ now:Date)->Double {
        guard let a=turns.last(where:{$0.utc<=now}),let b=next(now) else {return 0.5}
        let phase = now.timeIntervalSince(a.utc)/max(1,b.utc.timeIntervalSince(a.utc))
        let h = a.m+(b.m-a.m)*(1-cos(.pi*phase))/2
        let heights=turns.map(\.m), lo=heights.min() ?? 0
        return (h-lo)/max(0.001,(heights.max() ?? 1)-lo)
    }
    // The table only changes at a turn or at midnight on the station clock.
    func nextChange(_ now: Date, tile: Bool) -> Date? {
        guard let end = next(now) else { return nil }
        var deadline = end.utc
        let previous = turns.last { $0.utc <= now }
        if !tile {
            let anchor = previous ?? end
            let offset = anchor.local.timeIntervalSince(anchor.utc)
            return min(deadline, today(now).addingTimeInterval(86400 - offset))
        }
        if let expiry = fetched?.addingTimeInterval(86400), expiry > now {
            deadline = min(deadline, expiry)
        }
        // Invert the cosine interpolation to wake after a visible change in level.
        guard let start = previous, end.m != start.m else { return deadline }
        let range = max(0.001, (turns.map(\.m).max() ?? 1) - (turns.map(\.m).min() ?? 0))
        let duration = end.utc.timeIntervalSince(start.utc)
        let phase = now.timeIntervalSince(start.utc) / duration
        let target = (1 - cos(.pi * phase)) / 2 + range / (64 * abs(end.m - start.m))
        guard target < 1 else { return deadline }
        let crossing = start.utc.addingTimeInterval(duration * acos(1 - 2 * target) / .pi)
        return min(deadline, crossing)
    }
    func encode()->String? { (try? JSONEncoder().encode(self)).flatMap{String(data:$0,encoding:.utf8)} }
    static func restore(_ raw:String)->Book {
        let data=Data(raw.utf8)
        if let b=try? JSONDecoder().decode(Book.self,from:data),b.turns.count<=150,b.turns.allSatisfy(\.valid),
           zip(b.turns,b.turns.dropFirst()).allSatisfy({$0.utc<$1.utc}),station(b.id) != nil || (b.id.isEmpty && b.turns.isEmpty),
           abs(b.fetched?.timeIntervalSince1970 ?? 0)<1e10 {return b}
        let d=try? JSONSerialization.jsonObject(with:data) as? [String:Any]
        var b=Book()
        b.id=station(d?["id"] as? String ?? d?["station"] as? String ?? "") ?? ""
        b.draft=d?["draft"] as? String ?? b.id
        b.feet=d?["feet"] as? Bool ?? true
        b.limit=d?["limit"] as? String ?? "1.00"
        return b
    }
}

@MainActor final class Ledger:ObservableObject {
    static let shared=Ledger()
    @Published var book=Book()
    @Published var message=""
    @Published var busy=false
    @Published var loaded=false
    private var writing=false
    private var dirty=false
    func save(){
        dirty=true
        guard loaded,!writing else{return}
        writing=true
        Task {
            while dirty {
                dirty=false
                do {
                    guard let s=book.encode() else {throw TideError.invalid}
                    try await DM.storageSet("ledger",s)
                } catch {message="Could not save changes.";break}
            }
            writing=false
        }
    }
    func start() async {
        if !loaded {
            do {
                let s=try await DM.storageGet("ledger")
                guard !loaded else{return}
                book=Book.restore(s ?? "")
                loaded=true
            } catch {message="Could not read settings. Retry.";return}
        }
        if !book.id.isEmpty {await fetch(book.id)}
    }
    func choose(_ s:String){
        guard let id=station(s) else {message="Enter a seven-digit station number.";return}
        book.draft=id
        save()
        Task {await fetch(id)}
    }
    func fetch(_ id:String) async {
        guard loaded,!busy,station(id) != nil else{return}
        busy=true
        defer {busy=false}
        message=""
        let now=Date()
        func get(_ zone:String) async throws -> [Turn] {
            let from=queryDate.string(from:now.addingTimeInterval(-172800))
            let to=queryDate.string(from:now.addingTimeInterval(864000))
            let r=try await DM.http("https://api.tidesandcurrents.noaa.gov/api/prod/datagetter?begin_date=\(from)&end_date=\(to)&station=\(id)&product=predictions&datum=MLLW&time_zone=\(zone)&units=metric&interval=hilo&format=json")
            guard r.status==200 else {throw TideError.invalid}
            return try Feed.parse(r.text)
        }
        do {
            let g=try await get("gmt")
            let a=try await Feed.pair(g,get("lst_ldt"))
            guard let first=a.first,first.utc<now,let last=a.last,last.utc>now.addingTimeInterval(7*86400) else {throw TideError.invalid}
            book.id=id
            book.turns=a
            book.fetched=now
            save()
        } catch DMError.offline {message="Offline. Reconnect and retry."; DM.retryRefresh("tide-ledger")}
        catch DMError.permissionDenied {message="Allow NOAA network access and retry."}
        catch {message="No usable predictions for \(id). Check the number or retry.";DM.retryRefresh("tide-ledger")}
    }
}

struct ChartScale {
    let low,step,factor: Double
    init(_ b:Book) {
        let values = b.turns.map{$0.m/b.factor} + [ (b.threshold ?? 0)/b.factor ]
        let a=values.min() ?? 0, z=values.max() ?? 1
        let interval=max(0.01,ceil((z-a)*25)/100)
        let base=floor(a*100)/100
        low=base
        step=max(interval,ceil((z-base)*25)/100)
        factor=b.factor
    }
    func fraction(_ m:Double)->Double { (m/factor-low)/(4*step) }
}
