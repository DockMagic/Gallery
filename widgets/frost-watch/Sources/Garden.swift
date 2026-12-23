import Foundation
import Combine
import DockMagicKit

enum Problem: Error { case invalid }
struct Town: Codable, Equatable {
    let name:String
    let latitude, longitude:Double
    let timezone:String
    var admin1:String?
    var country:String?
    var label:String { [name,admin1,country].compactMap{$0}.joined(separator:", ") }
    var valid:Bool { !name.isEmpty && abs(latitude)<=90 && abs(longitude)<=180 && TimeZone(identifier:timezone) != nil }
    struct Matches: Decodable { var results:[Town]? }
    static func matches(_ text:String) throws -> [Town] {
        try JSONDecoder().decode(Matches.self,from:Data(text.utf8)).results?.filter{$0.valid} ?? []
    }
    var calendar:Calendar {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = TimeZone(identifier:timezone) ?? .current
        return c
    }
    func night(_ date:Date, offset:Int = 0)->Date {
        let c = calendar
        let days = offset - (c.component(.hour,from:date)<9 ? 1 : 0)
        return c.date(byAdding:.day,value:days,to:c.startOfDay(for:date)) ?? date
    }
    func format(_ date:Date,_ pattern:String)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_GB")
        f.timeZone = calendar.timeZone
        f.dateFormat = pattern
        return f.string(from:date)
    }
    struct Report:Decodable {
        struct Hours:Decodable { let time:[Double]; let temperature_2m:[Double?] }
        let hourly:Hours
        let hourly_units:[String:String]
    }
    func parse(_ text:String, now:Date) throws -> [Night] {
        let r = try JSONDecoder().decode(Report.self,from:Data(text.utf8))
        let h = r.hourly
        guard r.hourly_units["temperature_2m"]=="°C",h.time.count==h.temperature_2m.count,
              h.time.allSatisfy({abs($0)<1e11}),zip(h.time,h.time.dropFirst()).allSatisfy({$1-$0==3600}) else {throw Problem.invalid}
        let c = calendar
        return try (0..<7).map { i in
            let day = night(now,offset:i)
            guard let start = c.date(bySettingHour:18,minute:0,second:0,of:day),
                  let end = c.date(bySettingHour:9,minute:0,second:0,of:night(now,offset:i+1)) else {throw Problem.invalid}
            let lows = h.time.indices.filter { start.timeIntervalSince1970 <= h.time[$0] && h.time[$0]<end.timeIntervalSince1970 }.compactMap{h.temperature_2m[$0]}
            guard lows.count == Int(ceil(end.timeIntervalSince(start)/3600)),lows.allSatisfy({abs($0)<=100}),let low = lows.min() else {throw Problem.invalid}
            return Night(day:day,low:low)
        }
    }
}
func degrees(_ n:Double)->String {
    let rounded = (n*10).rounded()/10
    return String(format:rounded.rounded()==rounded ? "%.0f°":"%.1f°",rounded==0 ? 0 : rounded).replacingOccurrences(of:"-",with:"−")
}
struct Night:Codable,Equatable {
    let day:Date
    let low:Double
    var hard:Bool { low < -2 }
    func risk(_ line:Int)->Bool { hard || low <= Double(line) }
}
struct Plant:Codable,Equatable,Identifiable {
    var id = UUID()
    var name:String
    var covered:Date?
}
struct Garden:Codable,Equatable {
    var town:Town?
    var nights:[Night] = []
    var fetched:Date?
    var plants:[Plant] = []
    var line = 2
    var alerts = false
    var notified:Date?
    var query = ""
    var draft = ""
    var editing:UUID?
    var version = 1
    init(){}
    enum CodingKeys:String,CodingKey { case town,nights,fetched,plants,line,alerts,notified,query,draft,editing,version }
    init(from decoder:Decoder)throws {
        let box = try decoder.container(keyedBy:CodingKeys.self)
        func read<T:Decodable>(_ key:CodingKeys,_ fallback:T)throws->T {try box.decodeIfPresent(T.self,forKey:key) ?? fallback}
        version = try read(.version,1)
        guard version==1,box.contains(.plants) else {throw Problem.invalid}
        town = try box.decodeIfPresent(Town.self,forKey:.town)
        plants = try box.decode([Plant].self,forKey:.plants)
        guard town?.valid != false,Set(plants.map(\.id)).count==plants.count else { throw Problem.invalid }
        line = min(20,max(-2,try read(.line,2)))
        alerts = try read(.alerts,false)
        notified = try box.decodeIfPresent(Date.self,forKey:.notified)
        query = try read(.query,"")
        draft = try read(.draft,"")
        editing = try box.decodeIfPresent(UUID.self,forKey:.editing)
        nights = try read(.nights,[])
        fetched = try box.decodeIfPresent(Date.self,forKey:.fetched)
        guard nights.allSatisfy({abs($0.low)<=100 && abs($0.day.timeIntervalSince1970)<1e11}), abs(fetched?.timeIntervalSince1970 ?? 0)<1e11 else {throw Problem.invalid}
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func restore(_ raw:String?)throws->Garden {
        guard let raw else {return Garden()}
        return try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
    }
    func week(_ now:Date)->[Night?] {
        guard let town else {return []}
        return (0..<7).map { i in
            let d = town.night(now,offset:i)
            return nights.first{$0.day==d}
        }
    }
    mutating func choose(_ new:Town?) {
        town = new
        nights = []
        fetched = nil
        notified = nil
        query = ""
        for i in plants.indices { plants[i].covered = nil }
    }
    mutating func commit() {
        let name = draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty else {return}
        if let editing {
            guard let i = plants.firstIndex(where:{$0.id==editing}) else {return}
            plants[i].name = name
        } else {plants.append(Plant(name:name))}
        editing = nil
        draft = ""
    }
    func age(_ now:Date)->String {
        guard let fetched else {return ""}
        let m = Int(max(0,min(1e9,now.timeIntervalSince(fetched)/60)))
        return m==0 ? "Just now" : m<60 ? "\(m) min ago" : m<1440 ? "\(m/60) hr ago" : "\(m/1440) d ago"
    }
}
@MainActor final class Plot:ObservableObject {
    static let shared = Plot()
    @Published private(set) var g = Garden()
    @Published var ready = false; @Published var busy = false; @Published var searching = false
    @Published var error = ""; @Published var storage = ""; @Published var message = ""; @Published var alertError = ""
    @Published var matches:[Town] = []
    @Published var now = Date()
    private var reading = false, writing = false, dirty = false, sending = false
    private var revision = UUID(), searchID = UUID()
    private let key = "garden"
    func start() async {
        guard !ready,!reading else {return}
        reading = true
        defer {reading = false}
        do {
            g = try Garden.restore(try await DM.storageGet(key))
            ready = true
            storage = ""
            now = Date()
        } catch {storage = "Couldn’t read your garden. Changes paused."}
    }
    func change(_ update:(inout Garden)->Void) {
        guard ready else {return}
        var next = g
        update(&next)
        guard let data = try? next.encoded(),data.utf8.count<490000 else {storage = "Storage full. Shorten an entry.";return}
        g = next
        dirty = true
        Task {await save()}
    }
    func save() async {
        guard ready,!writing else {return}
        writing = true
        defer {writing = false}
        while dirty {
            dirty = false
            do {try await DM.storageSet(key,try g.encoded());storage = ""}
            catch { dirty = true;storage = "Changes unsaved. Retry saving.";return }
        }
    }
    func request(_ url:String) async throws->String {
        let r = try await DM.http(url)
        guard r.status==200,!r.truncated else {throw Problem.invalid}
        return r.text
    }
    func failure(_ e:Error)->String {
        switch e {
        case DMError.offline:return "Offline"
        case DMError.permissionDenied:return "Network access denied"
        default:return "Update failed"
        }
    }
    func resetSearch(){
        searchID = UUID()
        matches = []
        searching = false
        message = ""
    }
    func search() async {
        resetSearch()
        let id = searchID
        let q = g.query.trimmingCharacters(in:.whitespacesAndNewlines)
        guard q.count>=2,q.utf8.count<=300,let value = q.addingPercentEncoding(withAllowedCharacters:.alphanumerics) else {message = "Enter 2 or more letters and a shorter town name.";return}
        searching = true
        defer {if id==searchID { searching = false }}
        do {
            let raw = try await request("https://geocoding-api.open-meteo.com/v1/search?name=\(value)&count=10&language=en")
            guard id==searchID else {return}
            matches = try Town.matches(raw)
            if matches.isEmpty {message = "No matches. Try another spelling."}
        } catch {if id==searchID {message = failure(error)+". Try again."}}
    }
    func select(_ town:Town?) {
        resetSearch()
        revision = UUID()
        busy = false
        error = ""
        change{$0.choose(town)}
        if town != nil {Task {await refresh()}}
    }
    func refresh() async {
        await start()
        guard let t = g.town,!busy else {return}
        let id = revision
        busy = true
        defer {if id==revision {busy = false}}
        do {
            let raw = try await request("https://api.open-meteo.com/v1/forecast?latitude=\(t.latitude)&longitude=\(t.longitude)&hourly=temperature_2m&past_days=2&forecast_days=10&timeformat=unixtime")
            guard id==revision else {return}
            now = Date()
            let week = try t.parse(raw,now:now)
            change{$0.nights = week;$0.fetched = now}
            error = ""
            await notify()
        } catch {
            guard id==revision else {return}
            self.error = failure(error)
            DM.retryRefresh("frost-watch")
        }
    }
    func notify() async {
        guard g.alerts,!sending,let town = g.town,town.calendar.component(.hour,from:Date())>=9,
              let n = g.nights.first(where:{$0.day==town.night(Date())}),n.risk(g.line),g.notified != n.day else {return}
        sending = true
        defer {sending = false}
        do {
            try await DM.notify(title:"Frost Watch",body:"\(town.name) tonight · \(degrees(n.low))C. Cover tender plants.",sound:false)
            if town==g.town {change{$0.notified = n.day}}
        } catch {change{$0.alerts = false};alertError = "Alerts off. Check notification access."}
    }
}
