import SwiftUI
import DockMagicKit

struct Town: Codable, Identifiable {
    let id: Int
    let name, timezone: String
    let admin1, country: String?
    let latitude, longitude: Double
    var title: String { [name, admin1, country].compactMap{$0}.joined(separator: ", ") }
    var coords: String { "latitude=\(latitude)&longitude=\(longitude)" }
    static func search(_ s:String) -> String {
        var u = URLComponents(string:"https://geocoding-api.open-meteo.com/v1/search")!
        u.queryItems = [.init(name:"name",value:s),.init(name:"count",value:"10"),.init(name:"language",value:"en")]
        return u.string!.replacingOccurrences(of:"+",with:"%2B")
    }
}
struct Matches: Decodable { let results: [Town]? }
struct Air: Decodable {
    struct Reading: Decodable { let temperature_2m: Double? }
    let current: Reading
}
struct Marine: Decodable {
    struct Reading: Decodable { let sea_surface_temperature, wave_height: Double? }
    struct Hours: Decodable { let time:[String], sea_surface_temperature:[Double?] }
    let current: Reading
    let hourly: Hours
    let latitude,longitude:Double
    func nearby(_ t:Town)->Bool {
        let dx = min(abs(longitude-t.longitude),360-abs(longitude-t.longitude))*cos(t.latitude * .pi/180)
        return hypot(dx,latitude-t.latitude)*111 < 30
    }
    var noon:[String:Double] {
        var days = [String:Double]()
        for (key,v) in zip(hourly.time,hourly.sea_surface_temperature) where key.hasSuffix("T12:00") {
            days[String(key.prefix(10))] = v
        }
        return days
    }
}
struct Report: Codable {
    let town:Town
    let water:Double
    let air,waves:Double?
    let days:[String:Double]
    let fetched:Date
    func week(_ date:Date)->[(String,Double?)] {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = TimeZone(identifier:town.timezone) ?? .gmt
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return (-3...3).map { i in
            let d = cal.date(byAdding:.day,value:i,to:date)!
            return (i == 0 ? "Today" : f.shortWeekdaySymbols[cal.component(.weekday,from:d)-1],days[f.string(from:d)])
        }
    }
}
struct Club: Codable {
    var query = ""
    var nice = 16, lovely = 22
    var report:Report?
    func mood(_ value:Double)->String {
        value < Double(nice) ? "Brr" : value < Double(lovely) ? "Nice" : "Lovely"
    }
    func json() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ s:String)->Club {
        guard let v = try? JSONDecoder().decode(Club.self,from:Data(s.utf8)),
              v.nice >= 0,v.nice < v.lovely,v.lovely <= 35 else {return Club()}
        return v
    }
}
enum DipError:Error { case unavailable, inland }
@MainActor final class DipModel:ObservableObject {
    static let shared = DipModel()
    @Published var club = Club() { didSet { save() } }
    @Published var matches = [Town]()
    @Published var busy = false
    @Published var ready = false
    @Published var stale = false
    @Published var message = ""
    private var writing = false
    private var pendingSave = false
    private func save() {
        guard ready else {return}
        pendingSave = true
        guard !writing else {return}
        writing = true
        Task {
            defer { writing = false }
            while pendingSave {
                pendingSave = false
                do {
                    let snapshot = try club.json()
                    try await DM.storageSet("club", snapshot)
                } catch {
                    message = "Couldn’t save changes."
                }
            }
        }
    }
    func get<T:Decodable>(_ url:String) async throws -> T {
        let r = try await DM.http(url)
        guard r.status == 200,!r.truncated else {throw DipError.unavailable}
        return try JSONDecoder().decode(T.self,from:Data(r.text.utf8))
    }
    func refresh() async {
        guard !busy else {return}
        if !ready {
            busy = true
            do { club = Club.read(try await DM.storageGet("club") ?? "") }
            catch { busy = false; message = "Couldn’t load settings."; DM.retryRefresh("sea-dip"); return }
            ready = true
            busy = false
        }
        if let t = club.report?.town { await load(t,automatic:true) }
    }
    func search() async {
        guard !busy else {return}
        let s = club.query.trimmingCharacters(in:.whitespacesAndNewlines)
        matches = []
        message = ""
        guard s.count >= 2 else {message = "Enter at least two letters."; return}
        busy = true
        defer {busy = false}
        do {
            let list:Matches = try await get(Town.search(s))
            matches = list.results ?? []
            if matches.isEmpty {message = "No match. Try another coastal town."}
        } catch {message = "Town search failed. Try again."}
    }
    func load(_ t:Town,automatic:Bool = false) async {
        guard !busy else {return}
        busy = true
        defer {busy = false}
        if !automatic {matches = []; message = ""}
        do {
            let sea:Marine = try await get("https://marine-api.open-meteo.com/v1/marine?\(t.coords)&current=sea_surface_temperature,wave_height&hourly=sea_surface_temperature&past_days=3&forecast_days=4&timezone=\(t.timezone)")
            guard sea.nearby(t),let water = sea.current.sea_surface_temperature else {throw DipError.inland}
            let air:Air? = try? await get("https://api.open-meteo.com/v1/forecast?\(t.coords)&current=temperature_2m")
            club.report = Report(town:t,water:water,air:air?.current.temperature_2m,waves:sea.current.wave_height,days:sea.noon,fetched:Date())
            stale = false
            if air?.current.temperature_2m == nil { DM.retryRefresh("sea-dip") }
        } catch {
            if club.report?.town.id == t.id { stale = true; DM.retryRefresh("sea-dip") }
            if !automatic {message = error as? DipError == .inland ? "No nearby sea data. Try another town." : "Couldn’t reach the sea forecast. Try again."}
        }
    }
}
