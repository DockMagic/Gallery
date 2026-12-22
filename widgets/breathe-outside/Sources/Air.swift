import Foundation
import SwiftUI
import DockMagicKit

struct City: Codable, Identifiable {
    let id: Int
    let name: String
    let latitude, longitude: Double
    let timezone: String?
    let admin1, country: String?
    var label: String { [name,admin1 == name ? nil : admin1,country].compactMap{$0}.joined(separator:", ") }
    var zone: TimeZone { timezone.flatMap(TimeZone.init(identifier:)) ?? .gmt }
    var url: String {
        "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=\(latitude)&longitude=\(longitude)&current=us_aqi,pm2_5,pm10,ozone,nitrogen_dioxide&hourly=us_aqi&forecast_days=3&timeformat=unixtime"
    }
    func stamp(_ seconds:Int, _ format:String = "HH:mm") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = format
        return f.string(from:Date(timeIntervalSince1970:Double(seconds)))
    }
}
struct Matches: Decodable {
    let results:[City]?
    static func url(_ name:String) -> String {
        let query = name.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? ""
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(query)&count=5&language=en"
    }
}
func band(_ q:Int) -> Int { [50,100,150,200,300].filter{q > $0}.count }
let grades = ["Good","Moderate","Unhealthy for sensitive groups","Unhealthy","Very unhealthy","Hazardous"]
let advice = ["Good air for a run","Take it easy if sensitive","Sensitive runners should ease up","Avoid hard runs outside","Move your run indoors","Avoid outdoor activity"]

struct Reading:Codable {
    let time:Int
    let us_aqi:Int
    let pm2_5,pm10,ozone,nitrogen_dioxide:Double?
    var levels:[Double?] { [pm2_5,pm10,ozone,nitrogen_dioxide].map{ v in v.flatMap{$0 >= 0 ? $0 : nil} } }
}
struct Hours:Codable {
    let time:[Int]
    let us_aqi:[Int?]
    func next(_ now:Int) -> [Int?] {
        let start = ((now+3599)/3600)*3600
        var slots = [Int?](repeating:nil,count:24)
        for (t,v) in zip(time,us_aqi) where t >= start && t < start+86400 && t % 3600 == 0 {
            if let v, (0...999).contains(v) { slots[(t-start)/3600] = v }
        }
        return slots
    }
    static func best(_ values:[Int?]) -> Int? {
        var winner:(Int,Int,Int)?
        for i in values.indices.dropLast() {
            guard let a = values[i], let b = values[i+1] else {continue}
            let score = (max(a,b),a+b,i)
            if winner == nil || score < winner! { winner = score }
        }
        return winner?.2
    }
}
struct Report:Codable {
    let current:Reading
    let hourly:Hours
    var valid:Bool { (0...999).contains(current.us_aqi) && current.time > 0 && current.time < 10000000000 }
}
struct Record:Codable {
    var city:City?
    var report:Report?
    var draft = ""
    var editing = false
    var saved:String { (try? String(decoding:JSONEncoder().encode(self),as:UTF8.self)) ?? "" }
    static func read(_ text:String)->Record {
        guard var r = try? JSONDecoder().decode(Self.self,from:Data(text.utf8)) else {return Record()}
        if r.city == nil || r.report?.valid != true {r.report = nil}
        return r
    }
    static func demo(_ state:PreviewState, _ dirty:Bool)->Record {
        if state == .empty {return Record()}
        let city = City(id:1,name:"Portland",latitude:45,longitude:-122,timezone:"America/Los_Angeles",admin1:"Oregon",country:"United States")
        if state == .loading || state == .failed {return Record(city:city)}
        let t = 1797951600
        let q = dirty ? 162 : 42
        let current = Reading(time:t,us_aqi:q,pm2_5:dirty ? 74:8.4,pm10:dirty ? 120:19,ozone:68,nitrogen_dioxide:26)
        let vals = [45,52,61,73,85,82,67,54,41,34,26,28,39,43,48,56,64,72,76,69,59,49,40,37]
        return Record(city:city,report:Report(current:current,hourly:Hours(time:(1...24).map{t+$0*3600},us_aqi:vals.map{$0+(dirty ? 90:0)})))
    }
}
@MainActor final class AirModel:ObservableObject {
    static let shared = AirModel()
    @Published var data = Record()
    @Published var ready = false
    @Published var busy = false
    @Published var message = ""
    @Published var choices:[City] = []
    @Published var failed = false
    private var started = false
    private var writer:Task<Void,Never>?
    func save() {
        let previous = writer
        let value = data.saved
        writer = Task {
            await previous?.value
            do {try await DM.storageSet("air",value)}
            catch {message = "Could not save changes."}
        }
    }
    func tick() async {
        if !started {
            started = true
            data = Record.read((try? await DM.storageGet("air")) ?? "")
            ready = true
        }
        if ready && !busy {await fetch()}
    }
    func get<T:Decodable>(_ url:String) async throws -> T {
        let r = try await DM.http(url)
        guard r.status == 200 else {throw URLError(.badServerResponse)}
        return try JSONDecoder().decode(T.self,from:Data(r.text.utf8))
    }
    func search() async {
        guard !busy else {return}
        busy = true
        defer {busy = false}
        choices = []
        message = ""
        do {
            let result:Matches = try await get(Matches.url(data.draft.trimmingCharacters(in:.whitespacesAndNewlines)))
            choices = result.results ?? []
            if choices.isEmpty {message = "No matches. Try another spelling."}
        } catch {message = "City search failed. Check your connection and try again."}
    }
    func choose(_ city:City) {
        data = Record(city:city)
        failed = false
        choices = []
        message = ""
        save()
        Task {await fetch()}
    }
    func fetch() async {
        guard let city = data.city,!busy else {return}
        busy = true
        defer {busy = false}
        do {
            let report:Report = try await get(city.url)
            guard report.valid else {throw URLError(.cannotParseResponse)}
            data.report = report
            failed = false
            save()
        } catch {
            failed = true
            DM.retryRefresh("breathe-outside")
        }
    }
}
