import Foundation
import DockMagicKit
import Combine

struct PointLL: Codable, Equatable {
    var lat, lon: Double
    init(_ lat: Double, _ lon: Double) { self.lat = lat; self.lon = lon }
    var valid: Bool { (-90...90).contains(lat) && (-180...180).contains(lon) }
    var label: String {
        String(format: "%.2f°%@  %.2f°%@", abs(lat),lat < 0 ? "S":"N",abs(lon),lon < 0 ? "W":"E")
    }
    func distance(_ other: Self) -> Double {
        let r = Double.pi/180
        let a = pow(sin((lat-other.lat)*r/2),2) + cos(lat*r)*cos(other.lat*r)*pow(sin((lon-other.lon)*r/2),2)
        return 12742 * asin(sqrt(min(1,max(0,a))))
    }
    func moved(dx:Double,dy:Double,radius:Double) -> Self {
        let scale=70/max(1,radius)
        let b=(lon-dx*scale).truncatingRemainder(dividingBy:360)
        return PointLL(max(-89,min(89,lat+dy*scale)),b>180 ? b-360 : b < -180 ? b+360 : b)
    }
    var ocean: String {
        if lat > 66 { return "Arctic" }
        if lat < -60 { return "Southern" }
        if lon >= -6 && lon < 36 && lat > 30 && lat < 46 { return "Mediterranean" }
        if lon >= 27 && lon <= 42 && lat >= 40 && lat < 48 { return "Black Sea" }
        if lon >= 46 && lon <= 55 && lat > 36 && lat < 48 { return "Caspian Sea" }
        if lon > 32 && lon < 44 && lat > 12 && lat < 30 { return "Red Sea" }
        if lon > -89 && lon < -60 && lat >= 9 && lat < 22 { return "Caribbean" }
        if lat > 21 && lat < 31 && lon > -98 && lon < -81 { return "Gulf of Mexico" }
        if lon >= 20 && lon < (lat < -10 ? 147 : lat < -6 ? 115 : 104) && lat < 31 { return "Indian" }
        if lon >= 104 && lon < 120 && lat > 0 && lat < 23 { return "South China Sea" }
        // Approximate the continental divide only for points the service marks as water.
        let west = [(-60.0,-67.0),(-52,-70),(-35,-70),(-18,-69),(-5,-78),(7,-77),(9,-80),(12,-85),(15,-89),(20,-98),(23,-103),(32,-111),(49,-119),(60,-135),(90,-140)]
        var divide = -140.0
        for (a,b) in zip(west,west.dropFirst()) where lat >= a.0 && lat <= b.0 {
            divide = a.1 + (lat-a.0)/(b.0-a.0)*(b.1-a.1)
        }
        if lon < divide || lon >= 104 { return "Pacific" }
        return "Atlantic"
    }
}

struct Fix: Codable {
    let id: Int
    let latitude, longitude, altitude, velocity: Double
    let visibility: String
    let timestamp: Int
    let units: String
    var point: PointLL { PointLL(latitude,longitude) }
    var valid: Bool {
        id == 25544 && point.valid && (100...1000).contains(altitude) &&
        (20000...32000).contains(velocity) && units == "kilometers" && (1...4102444800).contains(timestamp)
    }
    var light: String {
        switch visibility {
        case "daylight": return "Sunlight"
        case "eclipsed": return "Shadow"
        default: return "Unknown"
        }
    }
}
struct Track: Codable {
    var fixes: [Fix]
    var code: String?
    var latest: Fix { fixes[fixes.count-1] }
    var valid: Bool {
        (1...10).contains(fixes.count) && fixes.allSatisfy(\.valid) &&
        zip(fixes, fixes.dropFirst()).allSatisfy { $1.timestamp > $0.timestamp && $1.timestamp-$0.timestamp <= 180 }
    }
    static let base = "https://api.wheretheiss.at/v1/"
    static func url(_ epoch: Int) -> String {
        base + "satellites/25544/positions?timestamps=" + (0..<10).reversed().map { String(epoch-120*$0) }.joined(separator:",")
    }
    var coordinateURL: String { Self.base + String(format:"coordinates/%.5f,%.5f",latest.latitude, latest.longitude) }
    static func parse(_ data: Data, at epoch: Int) -> Self? {
        guard let fixes = try? JSONDecoder().decode([Fix].self,from:data) else { return nil }
        let result = Track(fixes:fixes)
        guard result.valid, abs(Double(result.latest.timestamp)-Double(epoch)) <= 5 else { return nil }
        return result
    }
    static func country(_ data: Data) -> String? {
        struct Place: Decodable { let country_code: String }
        guard let value = try? JSONDecoder().decode(Place.self,from:data).country_code else {return nil}
        return value == "??" || Locale.Region.isoRegions.contains(Locale.Region(value)) ? value : nil
    }
    var place: String {
        guard let code else {return "ISS"}
        if code == "??" { return latest.point.ocean }
        return Locale(identifier:"en_US").localizedString(forRegionCode:code) ?? code
    }
    var short: String {
        if place.count <= 8 { return place }
        if code != "??" { return code ?? "ISS" }
        return ["Mediterranean":"Med Sea","Caribbean":"Carib.","Gulf of Mexico":"Gulf","South China Sea":"S. China","Caspian Sea":"Caspian","Black Sea":"Black Sea"][place] ?? place
    }
    var title: String {
        if ["Pacific","Atlantic","Indian","Arctic","Southern"].contains(place) { return place + " Ocean" }
        return code == nil ? "Station position" : place
    }
    func age(_ now: Int) -> Int { max(0,now-latest.timestamp) }
    func isOld(_ now: Int) -> Bool { age(now) > 240 || latest.timestamp > now+10 }
    func ageLabel(_ now: Int) -> String {
        let t = age(now)
        if latest.timestamp > now+10 { return "Check clock" }
        if t < 60 { return "\(t)s ago" }
        if t < 3600 { return "\(t/60)m ago" }
        if t < 86400 {return "\(t/3600)h ago"}
        return "\(t/86400)d ago"
    }
    static let sampleTime = 1797955980
    static var example: Self {
        let pairs = [(-37.49,80.12),(-32.42,86.76),(-27,92.61),(-21.3,97.87),(-15.42,102.70),(-9.41,107.23),(-3.33,111.6),(2.78,115.9),(8.87,120.26),(14.89,124.78)]
        return Track(fixes:pairs.enumerated().map { i,p in
            Fix(id:25544,latitude:p.0,longitude:p.1,altitude:420.32,velocity:27574.82,visibility:"eclipsed",timestamp:sampleTime-(9-i)*120,units:"kilometers")
        }, code:"??")
    }
}

struct City: Codable, Equatable {
    let name: String
    let point: PointLL
    var valid: Bool { !name.isEmpty && name.count <= 80 && point.valid }
    static let all = parse(DMResources.data("Cities.json") ?? Data())
    static func parse(_ data:Data) -> [Self] {
        return ((try? JSONDecoder().decode([String].self,from:data)) ?? []).compactMap { line in
            let a=line.split(separator:"\t")
            guard a.count==4, let x=Double(a[2]), let y=Double(a[3]) else {return nil}
            return City(name:"\(a[0]), \(a[1])",point:PointLL(x,y))
        }
    }
    static func key(_ s:String) -> String {
        s.folding(options:[.diacriticInsensitive,.caseInsensitive],locale:Locale(identifier:"en")).replacingOccurrences(of:"đ",with:"d").filter { $0.isLetter || $0.isNumber }
    }
    static let keys = all.map { key($0.name) }
    static func search(_ query:String, in cities:[City] = all, index:[String] = keys) -> [Self] {
        let fields = query.components(separatedBy:",").map { $0.trimmingCharacters(in:.whitespaces) }
        if fields.count == 2, let lat=Double(fields[0]),let lon=Double(fields[1]) {
            let p=PointLL(lat,lon)
            return p.valid ? [City(name:p.label,point:p)] : []
        }
        let raw = key(query)
        guard !raw.isEmpty else {return []}
        let k = ["nyc":"newyork","sf":"sanfrancisco","saigon":"hochiminh","hcmc":"hochiminh","la":"losangeles", "saigonvn":"hochiminhcityvn"][raw] ?? raw
        let matches=index.indices.filter {index[$0].hasPrefix(k)}
        return matches.sorted { index[$0].count < index[$1].count }.prefix(3).map {cities[$0]}
    }
}
struct Saved: Codable {
    var track: Track?
    var home: City?
    var draft = ""
    var editing = false
    static func read(_ text: String) -> Self {
        guard var value = try? JSONDecoder().decode(Self.self,from:Data(text.utf8)) else {return Saved()}
        if value.track?.valid != true { value.track = nil }
        if value.home?.valid != true { value.home = nil }
        value.draft = String(value.draft.prefix(80))
        return value
    }
    var json: String? { (try? JSONEncoder().encode(self)).map {String(decoding:$0,as:UTF8.self)} }
}
final class Monitor: ObservableObject {
    static let shared = Monitor()
    @Published var state = Saved()
    @Published var failure: String?
    @Published var ready = false
    @Published var busy = false
    @Published var saveIssue = false
    private var bag = Set<AnyCancellable>()
    private var lastAttempt: Int?
    private var writer: Task<Void,Never>?
    private var starting = false
    var open = false
    static var now: Int { Int(Date().timeIntervalSince1970) }
    static func due(last: Int?, now:Int, open:Bool) -> Bool {
        guard let last, now >= last else {return true}
        return now-last >= (open ? 25 : 165)
    }
    private init() {
        DM.refreshes.filter { $0 == "station-tracker" }.receive(on:RunLoop.main)
            .sink { _ in Task { @MainActor in await self.refresh() } }.store(in:&bag)
    }
    @MainActor func start() async {
        guard !starting, !ready else {return}
        starting = true
        defer { starting = false }
        do {
            state = Saved.read(try await DM.storageGet("station.v1") ?? "")
            ready = true
        } catch {failure = "Storage unavailable"; return}
        await refresh()
    }
    @MainActor func save() {
        guard ready,let text=state.json else {return}
        let prior = writer
        writer = Task {
            await prior?.value
            do { try await DM.storageSet("station.v1",text); saveIssue = false }
            catch { saveIssue = true }
        }
    }
    @MainActor func refresh(force:Bool = false) async {
        guard ready else { await start(); return }
        let epoch=Self.now
        guard !busy, Self.due(last:lastAttempt,now:epoch,open:open) || (force && epoch-(lastAttempt ?? 0) >= 3) else {return}
        busy=true
        lastAttempt=epoch
        defer {busy=false}
        do {
            let r = try await DM.http(Track.url(epoch))
            guard r.status == 200, var next = Track.parse(r.body,at:epoch) else { throw URLError(.badServerResponse) }
            // Publish both pieces together so the place label stays steady.
            var newCode: String?
            // Leave space between calls to the same rate-limited host.
            try? await Task.sleep(nanoseconds:1_050_000_000)
            if !Task.isCancelled, let location = try? await DM.http(next.coordinateURL), location.status == 200 {
                newCode=Track.country(location.body)
            }
            failure = newCode == nil ? "Place unavailable":nil
            if newCode == nil {DM.retryRefresh("station-tracker")}
            next.code=newCode
            state.track=next
            save()
        } catch {
            if case DMError.permissionDenied = error {failure="Allow network access"}
            else if case DMError.offline = error {failure="Offline"}
            else {failure="Update failed"}
            DM.retryRefresh("station-tracker")
        }
    }
}
