import Foundation
import DockMagicKit
import Combine

func stamp(_ date: Date, _ zone: String, _ format: String) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.timeZone = TimeZone(identifier:zone) ?? .gmt
    f.dateFormat = format
    return f.string(from:date)
}
func whole(_ x: Double) -> String {
    guard x.isFinite, abs(x)<1000000 else {return "—"}
    return String(Int(x.rounded()))
}
func cm(_ x: Double) -> String { x > 0 && x < 0.5 ? "<1" : whole(x) }
struct Place: Codable, Identifiable {
    let id:Int, name:String, latitude:Double, longitude:Double
    var country:String?, admin1:String?, elevation:Double?
    var valid:Bool { abs(latitude)<=90 && abs(longitude)<=180 && !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
    var detail:String { [admin1,country,elevation.map{whole($0)+" m"}].compactMap{$0}.joined(separator:" · ") }
}
struct Matches:Decodable {let results:[Place]?}
struct Day:Codable,Identifiable {
    let id:String, label:String, snow:Double?, temp:Double?, wind:Double?
    var weekend:Bool {label=="Sat" || label=="Sun"}
    func tooWindy(_ limit:Int)->Bool {wind.map{$0>=Double(limit)} ?? false}

    static func tileDays(_ days:[Day])->[Day] {
        // Keep both weekend dates even when Sunday starts the forecast.
        let weekend=days.filter{$0.weekend}
        let other=days.filter{!$0.weekend}
        let extra=other.filter{$0.label=="Fri"}+other.filter{$0.label != "Fri"}
        if weekend.isEmpty {return Array(days.prefix(3))}
        let chosen=Set((weekend+extra).prefix(3).map(\.id))
        return days.filter{chosen.contains($0.id)}
    }
    static func best(_ days:[Day],_ limit:Int)->Day? {
        days.filter{ ($0.snow ?? 0)>0 && $0.wind != nil && !$0.tooWindy(limit) }.max{ ($0.snow ?? 0)<($1.snow ?? 0) }
    }
}
struct Report:Codable {
    var timezone:String
    struct Daily:Codable {
        let time:[String], snowfall_sum:[Double?], temperature_2m_max:[Double?], wind_speed_10m_max:[Double?]
    }
    struct Hourly:Codable {let time:[String], snow_depth:[Double?]}
    let daily:Daily, hourly:Hourly
    var fetched:Date?
    func days(_ now:Date)->[Day] {
        let today=stamp(now,timezone,"yyyy-MM-dd")
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_US_POSIX")
        f.timeZone = .gmt
        f.dateFormat="yyyy-MM-dd"
        func value(_ a:[Double?],_ i:Int,_ range:ClosedRange<Double>)->Double? {
            guard a.indices.contains(i),let v=a[i],range.contains(v) else{return nil}
            return v
        }
        return daily.time.indices.prefix(7).compactMap{ i in
            let key=daily.time[i]
            guard key>=today,let date=f.date(from:key), f.string(from:date)==key else{return nil}
            return Day(id:key,label:stamp(date,"GMT","EEE"),snow:value(daily.snowfall_sum,i,0...999),temp:value(daily.temperature_2m_max,i,-120...80),wind:value(daily.wind_speed_10m_max,i,0...600))
        }
    }
    func depth(_ now:Date)->Double? {
        guard let i=hourly.time.firstIndex(of:stamp(now,timezone,"yyyy-MM-dd'T'HH':00'")), hourly.snow_depth.indices.contains(i),let v=hourly.snow_depth[i],(0...100).contains(v) else{return nil}
        return v*100
    }
}
struct Book:Codable {
    var spots:[Place]?=[]
    var pin:Int?
    var limit:Int?=35
    var reports:[String:Report]?=[:]
    var draft:String?=""
    var places:[Place] {
        var seen=Set<Int>()
        return Array((spots ?? []).filter{$0.valid && seen.insert($0.id).inserted}.prefix(4))
    }
    var selected:Place? {places.first{$0.id==pin} ?? places.first}
    var wind:Int {min(300,max(1,limit ?? 35))}
    mutating func add(_ p:Place) {
        guard p.valid,places.count<4,!places.contains(where:{$0.id==p.id}) else{return}
        spots=places+[p]
        pin=p.id
        draft=""
    }
    mutating func remove(_ id:Int) {
        spots=places.filter{$0.id != id}
        reports?[String(id)]=nil
        pin=selected?.id
    }
    func report(_ p:Place?)->Report? {guard let p else{return nil};return reports?[String(p.id)]}
}

@MainActor final class Watch:ObservableObject {
    static let shared=Watch()
    @Published var book=Book(){didSet{save(); scheduleDisplayChange()}}
    @Published var ready=false; @Published var busy=false; @Published var searching=false; @Published var storageError=false
    @Published var failures=Set<Int>(); @Published var results=[Place]()
    @Published var message=""
    @Published private(set) var pulse:Date?
    private var endSnow:Task<Void,Never>?
    private var nextChange:Task<Void,Never>?
    private var scheduledDate:Date?
    private var saving=false,dirty=false, again=false
    private let key="powder.book"
    var startup:Task<Void,Never>?
    init(preview:Bool=false) {
        if preview{return}
        startup=Task {await restore()}
    }
    func restore() async {
        do {
            if let raw=try await DM.storageGet(key), !raw.isEmpty {
                book=try JSONDecoder().decode(Book.self,from:Data(raw.utf8))
            }
            storageError=false
            ready=true
        } catch {storageError=true}
    }
    func save(){
        guard ready else{return}
        dirty=true
        guard !saving else{return}
        saving=true
        Task {
            while dirty {
                dirty=false
                do {
                    let data=try JSONEncoder().encode(book)
                    try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                    storageError=false
                } catch {storageError=true}
            }
            saving=false
        }
    }
    static func read<T:Decodable>(_ url:String) async throws ->T {
        let r=try await DM.http(url)
        guard r.status==200,!r.truncated else{throw URLError(.badServerResponse)}
        return try JSONDecoder().decode(T.self,from:Data(r.text.utf8))
    }
    func search() {
        let raw=book.draft ?? ""
        let q=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !searching else{return}
        guard q.count>=2,q.utf8.count<=500,let encoded=q.addingPercentEncoding(withAllowedCharacters:.alphanumerics) else{message="Enter a place name of 2 to 500 bytes.";return}
        searching=true
        results=[]
        message=""
        Task {
            defer{searching=false}
            do {
                let m:Matches=try await Self.read("https://geocoding-api.open-meteo.com/v1/search?language=en&count=10&name="+encoded)
                guard raw==book.draft else{return}
                results=(m.results ?? []).filter{$0.valid}
                if results.isEmpty{message="No matches. Try a nearby town."}
            } catch {if raw==book.draft{message="Search unavailable. Check your connection and try again."}}
        }
    }
    func refresh() async {
        guard ready,!book.places.isEmpty else{return}
        if busy {again=true;return}
        busy=true
        repeat {
            again=false
            var success=false
            for p in book.places {
                do {
                    var r:Report=try await Self.read("https://api.open-meteo.com/v1/forecast?latitude=\(p.latitude)&longitude=\(p.longitude)&hourly=snow_depth&daily=snowfall_sum,temperature_2m_max,wind_speed_10m_max&timezone=auto&forecast_days=7")
                    guard TimeZone(identifier:r.timezone) != nil,r.days(.now).contains(where:{$0.snow != nil}) else{throw URLError(.cannotParseResponse)}
                    guard book.places.contains(where:{$0.id==p.id}) else{continue}
                    r.fetched=Date()
                    var cache=book.reports ?? [:]
                    cache[String(p.id)]=r
                    book.reports=cache
                    failures.remove(p.id)
                    success=true
                } catch {failures.insert(p.id)}
            }
            if success{startSnow()}
        } while again
        busy=false
        if !failures.isEmpty {DM.retryRefresh("powder-watch")}
    }
}

extension Watch {
    private func startSnow() {
        endSnow?.cancel()
        pulse=Date()
        endSnow=Task { [weak self] in
            do {try await Task.sleep(for:.seconds(2))} catch {return}
            self?.pulse=nil
        }
    }

    // Sleep until the pinned mountain changes hour or the cache becomes stale.
    private func scheduleDisplayChange() {
        let now=Date()
        let target=book.report(book.selected)?.nextDisplayChange(after:now)
        guard target != scheduledDate else{return}
        nextChange?.cancel()
        scheduledDate=target
        guard let target else{return}
        nextChange=Task { [weak self] in
            do {try await Task.sleep(for:.seconds(max(0,target.timeIntervalSinceNow)))} catch {return}
            guard let self,!Task.isCancelled else{return}
            scheduledDate=nil
            objectWillChange.send()
            scheduleDisplayChange()
        }
    }
}

extension Report {
    func nextDisplayChange(after now:Date)->Date? {
        guard let zone=TimeZone(identifier:timezone) else{return nil}
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=zone
        let stale=fetched?.addingTimeInterval(10800)
        let hour=calendar.dateInterval(of:.hour,for:now)?.end
        let hasForecast = !days(now).isEmpty || depth(now) != nil
        return [stale,hasForecast ? hour : nil].compactMap{$0}.filter{$0>now}.min()
    }
}
