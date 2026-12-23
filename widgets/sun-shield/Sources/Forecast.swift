import Foundation
import Combine
import DockMagicKit

struct Place: Codable {
    var name: String
    var latitude, longitude: Double
    var admin1, country_code: String?
    var label: String { [name, admin1, country_code].compactMap{$0}.joined(separator: ", ") }
    static func search(_ query: String) -> String {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(term)&count=4&language=en"
    }
    var url: String {
        "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&hourly=uv_index&daily=sunrise,sunset&timezone=auto&timeformat=unixtime&forecast_days=2"
    }
}
struct Matches: Decodable { let results: [Place]? }

struct Forecast: Codable {
    struct Hours: Codable { let time: [Double]; let uv_index: [Double?] }
    struct Days: Codable { let time: [Double]; let sunrise, sunset: [Double?] }
    let timezone: String
    let hourly: Hours
    let daily: Days

    func day(_ now: Date) -> Daylight? {
        guard let zone = TimeZone(identifier: timezone) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        guard let i = daily.time.firstIndex(where:{cal.isDate(Date(timeIntervalSince1970:$0), inSameDayAs:now)}),
              daily.sunrise.indices.contains(i), daily.sunset.indices.contains(i),
              hourly.time.count == hourly.uv_index.count,
              let interval = cal.dateInterval(of:.day,for:now) else { return nil }
        let start = interval.start.timeIntervalSince1970, end = interval.end.timeIntervalSince1970
        let a = daily.sunrise[i] ?? 0, b = daily.sunset[i] ?? 0
        let normal = a >= start && b > a && b <= end
        let rise = normal ? a : start, set = normal ? b : end
        var points = [PointUV(rise,0)]
        for (t,v) in zip(hourly.time,hourly.uv_index) where t >= rise && t < set {
            guard let v, (0...100).contains(v), t >= points.last!.t, t - points.last!.t <= 5400 else { return nil }
            if t == rise { points.removeLast() }
            points.append(PointUV(t,v))
        }
        guard points.count >= 2, set - points.last!.t <= 5400 else { return nil }
        points.append(PointUV(set,normal ? 0 : points.last!.v))
        return Daylight(zone:zone,points:points,normal:normal)
    }
}
struct PointUV {
    let t,v: Double
    init(_ t:Double,_ v:Double){self.t=t; self.v=v}
}
struct Daylight {
    let zone: TimeZone
    let points: [PointUV]
    var normal = true
    var rise: Double { points.first!.t }
    var set: Double { points.last!.t }
    var peak: PointUV { points.max{$0.v < $1.v}! }
    func uv(_ t:Double) -> Double {
        guard t >= rise, let i = points.firstIndex(where:{$0.t > t}), i > 0 else { return 0 }
        let a = points[i-1], b = points[i]
        return a.v + (b.v-a.v)*(t-a.t)/(b.t-a.t)
    }
    func clock(_ t:Double) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "HH:mm"
        return f.string(from:Date(timeIntervalSince1970:t))
    }
    static let demo = Daylight(zone:TimeZone(secondsFromGMT:0)!,points:
        [0,0.4,1.6,3.7,6.2,8.6,9.5,8.8,7.1,4.6,3.6,1.4,0.4,0].enumerated().map{PointUV(Double($0.offset+6)*3600,$0.element)})
}
struct Exposure {
    // Approximate minimal erythema doses in J/m², types I–VI.
    // https://www.sciencedirect.com/science/article/pii/S1011134420303444
    static let doses = [200.0, 250, 300, 450, 600, 1000]
    let burn: Double?
    init(skin: Int?, uv: Double?) {
        guard let skin, Self.doses.indices.contains(skin), let uv, uv.isFinite, uv > 0 else {
            burn = nil
            return
        }
        // One UV index unit is 0.025 W/m². Assume constant exposure.
        burn = Self.doses[skin] / (1.5 * uv)
    }
    var interval: Int { max(1, Int(min(120, burn ?? 120))) }
    var label: String {
        guard let burn else { return "Unavailable" }
        return burn >= 360 ? "6+ hours" : "~\(max(1,Int(burn))) min"
    }
}
struct ShieldState: Codable {
    var draft = ""
    var place: Place?
    var forecast: Forecast?
    var fetched: Date?
    var skin: Int?
    var applied: Date?
    func reminder(_ now: Date, uv: Double?) -> String {
        if uv == 0 { return "No reminder at UV 0" }
        guard let left = remaining(now, uv: uv) else {
            return "Reapply every ~\(Exposure(skin: skin, uv: uv).interval) min"
        }
        return left == 0 ? "Reapply now" : "Reapply in ~\(left) min"
    }
    func remaining(_ now:Date, uv:Double? = nil) -> Int? {
        guard let applied, now >= applied else { return nil }
        let interval = Exposure(skin:skin,uv:uv).interval
        return Int(ceil(max(0,Double(interval)-now.timeIntervalSince(applied)/60)))
    }
    var json: String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func restore(_ raw:String) -> Self {
        var value = (try? JSONDecoder().decode(Self.self,from:Data(raw.utf8))) ?? Self()
        if !(0..<6).contains(value.skin ?? -1) { value.skin=nil }
        return value
    }
}
@MainActor final class ShieldModel: ObservableObject {
    static let shared = ShieldModel()
    @Published var state = ShieldState() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var editing = false
    @Published var matches = [Place]()
    @Published var message = ""
    @Published var busy = false
    @Published var failed = false
    @Published var storageError = false
    private var saving: Task<Void,Never>?
    private func save(){
        let previous = saving, raw = state.json
        saving = Task {
            await previous?.value
            do { try await DM.storageSet("sun-shield",raw); storageError=false }
            catch { storageError=true }
        }
    }
    func request<T:Decodable>(_ url:String) async throws -> T {
        let r = try await DM.http(url)
        guard r.status == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self,from:Data(r.text.utf8))
    }
    func search() async {
        guard !busy else { return }
        busy=true; defer {busy=false}
        matches=[]; message=""
        do {
            let response:Matches = try await request(Place.search(state.draft))
            matches=response.results ?? []
            if matches.isEmpty { message="No matches. Try a nearby city." }
        } catch { message="City search unavailable. Check access and retry." }
    }
    func choose(_ place:Place) {
        guard !busy else { return }
        state = ShieldState(place:place,skin:state.skin,applied:state.applied)
        matches=[]; editing=false; failed=false
        Task { await refresh() }
    }
    func refresh() async {
        guard !busy else { return }
        busy=true; defer {busy=false}
        if !ready {
            do { state = .restore(try await DM.storageGet("sun-shield") ?? ""); ready=true }
            catch { storageError=true; return }
        }
        guard let place=state.place else { return }
        do {
            let forecast:Forecast = try await request(place.url)
            guard forecast.day(.now) != nil else { throw URLError(.cannotParseResponse) }
            var update=state
            update.forecast=forecast; update.fetched = .now
            state=update; failed=false
        } catch { failed=true; DM.retryRefresh("sun-shield") }
    }
}
