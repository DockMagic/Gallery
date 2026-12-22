import CoreFoundation
import Foundation

struct Town: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let latitude, longitude: Double
    var admin1: String?
    var country: String?
    var point: Point { Point(lat: latitude, lon: longitude) }
    var region: String {
        [admin1 == name ? nil : admin1, country].compactMap { $0 }.joined(separator: ", ")
    }
    static func search(_ term: String) -> String? {
        var parts = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        parts?.queryItems = [URLQueryItem(name:"name", value: term.trimmingCharacters(in:.whitespacesAndNewlines)),
                             URLQueryItem(name:"count", value:"5"), URLQueryItem(name:"language", value:"en"),
                             URLQueryItem(name:"format", value:"json")]
        return parts?.url?.absoluteString.replacingOccurrences(of:"+", with:"%2B")
    }
    static func parse(_ data: Data) throws -> [Town] {
        struct Result: Decodable { var results: [Town]? }
        return try JSONDecoder().decode(Result.self, from: data).results?.filter { $0.point.valid } ?? []
    }
}

struct Point: Codable, Equatable {
    var lat, lon: Double
    var valid: Bool { abs(lat) <= 90 && abs(lon) <= 180 }
    static let earth = 6371.0088
    static let rad = Double.pi / 180
    // Azimuthal equidistant projection, in km, north up.
    func project(_ p: Point) -> CGPoint {
        let a = lat * Self.rad, b = p.lat * Self.rad, d = (p.lon - lon) * Self.rad
        let east = cos(b) * sin(d)
        let north = cos(a)*sin(b) - sin(a)*cos(b)*cos(d)
        let length = hypot(east, north)
        let distance = Self.earth * atan2(length, sin(a)*sin(b) + cos(a)*cos(b)*cos(d))
        let scale = distance / max(length, 1e-16)
        return CGPoint(x: east * scale, y: -north * scale)
    }

    func requests(radius: Double) -> [String] {
        let span = radius / Self.earth / Self.rad + 0.00001
        let low = max(-90, lat - span), high = min(90, lat + span)
        let width = abs(lat) + span >= 90 ? 180 : asin(sin(span * Self.rad)/cos(lat * Self.rad))/Self.rad
        let left = lon - width, right = lon + width
        let ranges: [(Double,Double)]
        if width == 180 { ranges = [(-180,180)] }
        else if left < -180 { ranges = [(-180,right),(left+360,180)] }
        else if right > 180 { ranges = [(left,180),(-180,right-360)] }
        else { ranges = [(left,right)] }
        return ranges.map { west, east in
            String(format:"https://opensky-network.org/api/states/all?lamin=%.6f&lamax=%.6f&lomin=%.6f&lomax=%.6f",
                   locale: Locale(identifier:"en_US_POSIX"), low, high, west, east)
        }
    }
}

struct Aircraft: Codable, Identifiable {
    let id, call, country: String
    let point: Point
    let time: Double
    let metres, speed, track: Double?
    var distance: Double
    var label: String { call.isEmpty ? id.uppercased() : call }
    var altitude: String { metres.map { "\(Int(($0 / 0.3048).rounded())) ft" } ?? "— ft" }
    var velocity: String { speed.map { "\(Int(($0 * 3.6).rounded())) km/h" } ?? "— km/h" }
    var range: String { distance < 10 ? String(format:"%.1f km", distance) : "\(Int(distance.rounded())) km" }

    func projected(from center: Point, now: Double, radius: Double) -> CGPoint {
        var xy = center.project(point)
        guard let track, let speed else { return xy }
        let travel = speed * min(60, max(0, now - time)) / 1000
        xy.x += sin(track * Point.rad) * travel
        xy.y -= cos(track * Point.rad) * travel
        let factor = radius / max(radius, hypot(xy.x, xy.y))
        return CGPoint(x: xy.x * factor, y: xy.y * factor)
    }
}

enum FeedError: Error { case invalid, limited, http(Int) }
struct Report: Codable {
    var time: Double
    var planes: [Aircraft]
    static func parse(_ data: Data, center: Point, radius: Double) throws -> Report {
        guard let root = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              let time = root["time"] as? Double, time > 0,
              root["states"] is NSNull || root["states"] is [[Any]] else { throw FeedError.invalid }
        var seen = Set<String>()
        var planes: [Aircraft] = []
        for row in root["states"] as? [[Any]] ?? [] {
            func number(_ i: Int) -> Double? {
                guard i < row.count, let n = row[i] as? NSNumber,
                      CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite else { return nil }
                return n.doubleValue
            }
            func string(_ i: Int) -> String {
                (row[i] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard row.count >= 9, row[8] as? Bool == false,
                  let lat = number(6), let lon = number(5), let stamp = number(3),
                  stamp <= time+10, stamp >= time-120 else { continue }
            let id = string(0).lowercased(), point = Point(lat:lat, lon:lon)
            guard id.count == 6, id.allSatisfy({$0.isHexDigit}), point.valid else { continue }
            let delta = center.project(point)
            let distance = hypot(delta.x, delta.y)
            guard distance <= radius, seen.insert(id).inserted else { continue }
            let alt = (number(7) ?? number(13)).flatMap { (-2000...100000).contains($0) ? $0 : nil }
            let speed = number(9).flatMap { (0...2000).contains($0) ? $0 : nil }
            let track = number(10).flatMap { (0...360).contains($0) ? $0 : nil }
            planes.append(Aircraft(id:id, call:string(1), country:string(2), point:point,
                                   time:stamp, metres:alt, speed:speed, track:track, distance:distance))
        }
        return Report(time:time, planes:planes)
    }
    func sorted(highest: Bool) -> [Aircraft] {
        planes.sorted {
            if highest && $0.metres != $1.metres { return ($0.metres ?? -.infinity) > ($1.metres ?? -.infinity) }
            if $0.distance == $1.distance { return $0.id < $1.id }
            return $0.distance < $1.distance
        }
    }
}

struct Sighting: Codable {
    var first, last: Double
}
struct Journal: Codable {
    var town: Town?
    var query = ""
    var radius = 50.0
    var radiusDraft: String?
    static func customRadius(_ input: String) -> Double? {
        guard let km = Int(input.trimmingCharacters(in:.whitespacesAndNewlines)), (1...150).contains(km) else { return nil }
        return Double(km)
    }
    var highest = false
    var following: String?
    var report: Report?
    var trails: [String:[Point]] = [:]
    var countries: [String:Sighting] = [:]
    var issue: String?
    var retryAfter = 0.0
    var lastRequest = 0.0
    func due(now: Double, open: Bool) -> Bool {
        town != nil && now >= retryAfter && (now - lastRequest >= (open ? 58 : 598) || lastRequest > now+60)
    }
    mutating func reset(town: Town?, radius: Double) {
        self.town = town
        self.radius = radius
        report = nil
        trails = [:]
        following = nil
        lastRequest = 0
        if retryAfter == 0 { issue = nil }
    }
    mutating func limit(now: Double) {
        issue = "Anonymous limit reached"
        retryAfter = now + 3600
    }
    mutating func accept(_ next: Report) {
        var paths: [String:[Point]] = [:]
        let continuous = next.time - (report?.time ?? 0) <= 720
        for plane in next.planes {
            var path = continuous ? trails[plane.id] ?? [] : []
            if path.last != plane.point { path.append(plane.point) }
            paths[plane.id] = Array(path.suffix(12))
            let country = plane.country
            if !country.isEmpty && country.lowercased() != "unknown" {
                var entry = countries[country] ?? Sighting(first:next.time,last:next.time)
                entry.last = max(entry.last,next.time)
                countries[country] = entry
            }
        }
        if let following, paths[following] == nil { self.following = nil }
        trails = paths
        report = next
        issue = nil
        retryAfter = 0
    }
    func encoded() throws -> String {
        var copy = self
        var data = try JSONEncoder().encode(copy)
        if data.count > 490000 {
            copy.trails = trails.filter { $0.key == following }
            data = try JSONEncoder().encode(copy)
        }
        if data.count > 490000 {
            copy.report = nil
            copy.lastRequest = 0
            data = try JSONEncoder().encode(copy)
        }
        return String(decoding:data,as:UTF8.self)
    }
    static func decode(_ string: String) throws -> Journal {
        try JSONDecoder().decode(Journal.self,from:Data(string.utf8))
    }
}

func age(_ seconds: Double) -> String {
    if seconds < 60 { return "Just now" }
    if seconds < 3600 { return "\(Int(seconds/60)) min ago" }
    if seconds < 86400 { return "\(Int(seconds/3600)) hr ago" }
    return "\(Int(seconds/86400)) d ago"
}
func localDate(_ time: Double, clock: Bool = false) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = clock ? "HH:mm" : "MMM d, yyyy"
    return f.string(from:Date(timeIntervalSince1970:time))
}
