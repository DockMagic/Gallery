import Foundation
import SwiftUI
import DockMagicKit

struct City: Codable, Identifiable {
    let id:Int, name:String, latitude:Double, longitude:Double
    let admin1:String?, country_code:String?
    var label:String { [name,admin1,country_code].compactMap{$0}.joined(separator:", ") }
    static func search(_ name:String)->String {
        var url = URLComponents(string:"https://geocoding-api.open-meteo.com/v1/search")!
        url.queryItems = [URLQueryItem(name:"name",value:name.trimmingCharacters(in:.whitespacesAndNewlines)),URLQueryItem(name:"count",value:"5"),URLQueryItem(name:"language",value:"en")]
        return url.string!.replacingOccurrences(of:"+",with:"%2B")
    }
    var url:String {
        let fields = "temperature_2m,apparent_temperature,weather_code,is_day"
        return "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&timezone=auto&forecast_days=1&current=\(fields)&hourly=\(fields)"
    }
}
struct Results:Decodable { let results:[City]? }
struct Reading:Codable {
    let temp:Double, feels:Double, code:Int, day:Bool
    var degrees:String { "\(Int(temp.rounded()))°" }
    var wet:Bool { code >= 51 && !(71...77).contains(code) && !(85...86).contains(code) }
    func outfit(_ bias:Double)->Outfit {
        let t = feels + min(1,max(-1,bias))*5
        return Outfit(layer:t < 12 ? 2 : t < 21 ? 1 : 0, scarf:t < 9, hat:t < 5, shades:day && code <= 1 && t >= 5)
    }
}
struct Outfit:Equatable {
    let layer:Int, scarf:Bool, hat:Bool, shades:Bool
    var label:String { hat ? "Coat + hat" : scarf ? "Coat + scarf" : ["T-shirt","Sweater","Coat"][layer] }
}
struct Forecast:Decodable {
    struct Values<T:Decodable,U:Decodable,V:Decodable>:Decodable {
        let time:T, temperature_2m:U, apparent_temperature:U, weather_code:V, is_day:V
    }
    let timezone:String?
    let current:Values<String,Double,Int>, hourly:Values<[String],[Double?],[Int?]>
    func snapshot(_ city:City) throws -> Snapshot {
        let c = current, h = hourly
        let date = String(c.time.prefix(10))
        let parser = ISO8601DateFormatter()
        guard c.time.count == 16, parser.date(from:c.time+":00Z") != nil,
              abs(c.temperature_2m)<120, abs(c.apparent_temperature)<160 else { throw URLError(.cannotParseResponse) }
        let slots = try ["08","14","19"].map { hour -> Reading in
            guard let i = h.time.firstIndex(of:date+"T"+hour+":00"),
                  i < h.temperature_2m.count, i < h.apparent_temperature.count, i < h.weather_code.count, i < h.is_day.count,
                  let t = h.temperature_2m[i], abs(t)<120, let f = h.apparent_temperature[i],abs(f)<160,
                  let w = h.weather_code[i], let d = h.is_day[i] else { throw URLError(.cannotParseResponse) }
            return Reading(temp:t,feels:f,code:w,day:d==1)
        }
        return Snapshot(city:city,time:c.time,now:Reading(temp:c.temperature_2m,feels:c.apparent_temperature,code:c.weather_code,day:c.is_day==1),slots:slots,zone:timezone)
    }
}
struct Snapshot:Codable {
    let city:City,time:String,now:Reading,slots:[Reading]
    var zone:String? = nil
    var fetched = Date()
    func stale(at date:Date)->Bool {
        if abs(date.timeIntervalSince(fetched)) > 4200 { return true }
        guard let zone, let tz = TimeZone(identifier:zone) else {return false}
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.timeZone = tz
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from:date) != String(time.prefix(10))
    }
    func tip(_ bias:Double)->String {
        let hour = Int(time.dropFirst(11).prefix(2)) ?? 0
        let future = zip([8,14,19],slots).filter{$0.0 > hour}.map{$0.1}
        let rest = [now]+future
        if rest.contains(where:{$0.wet}) { return "Keep a rain jacket handy." }
        let outfits = rest.map{$0.outfit(bias)}
        if !outfits[0].hat && outfits.contains(where:{$0.hat}) { return "Pack a hat and scarf for later." }
        if outfits.contains(where:{$0.hat}) { return "Bundle up with a hat and scarf." }
        if outfits.contains(where:{$0.scarf}) { return "Tuck a scarf into your bag." }
        if let warmest = outfits.map({$0.layer}).max(), warmest > outfits[0].layer {
            return warmest == 2 ? "Bring a coat for later." : "Pack a sweater for later."
        }
        if outfits.contains(where:{$0.layer < outfits[0].layer}) { return "Wear layers you can peel off later." }
        if outfits.contains(where:{$0.shades}) { return "Take sunglasses for the sunshine." }
        return ["Keep it light with a T-shirt.","A sweater should keep you comfortable.","Wear a coat to keep out the chill."][outfits[0].layer]
    }
    static let frost = Snapshot(city:demo.city,time:"2026-01-06T07:15",now:Reading(temp:-18,feels:-22,code:71,day:true),slots:[-18,-11,-16].map{ Reading(temp:$0,feels:$0-3,code:71,day:true) })
    static let demo = Snapshot(city:City(id:1,name:"Portland",latitude:45,longitude:-122,admin1:"Oregon",country_code:"US"),time:"2026-04-06T09:15",now:Reading(temp:16,feels:15,code:2,day:true),slots:[Reading(temp:14,feels:13,code:2,day:true),Reading(temp:24,feels:23,code:0,day:true),Reading(temp:8,feels:4,code:3,day:false)])
}
struct Preferences:Codable {
    var draft = "", bias = 0.0
    var city:City?, data:Snapshot?
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func restore(_ string:String)->Self {
        guard var p = try? JSONDecoder().decode(Self.self,from:Data(string.utf8)) else {return Self()}
        p.bias = max(-1,min(1,p.bias))
        if p.data?.slots.count != 3 || p.data?.city.id != p.city?.id { p.data = nil }
        return p
    }
}
@MainActor final class Coach:ObservableObject {
    static let shared = Coach()
    @Published var prefs = Preferences() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var busy = false
    @Published var failed = false
    @Published var searching = false
    @Published var choices:[City] = []
    @Published var message = ""
    @Published var saveError = false
    private var saving = false, starting = false
    private func save() {
        guard !saving else {return}
        saving = true
        Task {
            while true {
                let value = prefs.encoded
                do { try await DM.storageSet("layers",value); saveError = false }
                catch { saveError = true }
                if value == prefs.encoded { break }
            }
            saving = false
        }
    }
    func start() async {
        guard !starting else {return}
        starting = true
        if !ready {
            prefs = Preferences.restore((try? await DM.storageGet("layers")) ?? "")
            ready = true
        }
        await refresh()
        starting = false
    }
    func fetch<T:Decodable>(_ url:String) async throws -> T {
        let response = try await DM.http(url)
        guard response.status == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self,from:Data(response.text.utf8))
    }
    func search() {
        guard !searching else {return}
        let query = prefs.draft
        searching = true
        choices = []
        message = ""
        Task {
            defer { searching = false }
            do {
                let result:Results = try await fetch(City.search(query))
                guard prefs.draft == query else {return}
                choices = result.results ?? []
                if choices.isEmpty { message = "No cities found. Try another spelling." }
            } catch { message = "City search unavailable. Check network access." }
        }
    }
    func choose(_ city:City) {
        prefs = Preferences(draft:"",bias:prefs.bias,city:city)
        choices = []
        failed = false
        Task { await refresh() }
    }
    func refresh() async {
        guard let city = prefs.city, !busy else {return}
        busy = true
        defer {busy = false}
        do {
            let forecast:Forecast = try await fetch(city.url)
            prefs.data = try forecast.snapshot(city)
            failed = false
        } catch { failed = true; DM.retryRefresh("layer-coach") }
    }
}
