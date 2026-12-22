import Foundation
import Combine
import DockMagicKit

struct Selection: Codable, Equatable {
    static let limit = 12
    private(set) var ids: [String] = []
    var pinned: String?
    var cities: [City] { ids.compactMap { City.byID[$0] } }

    mutating func add(_ id: String) {
        guard ids.count < Self.limit, City.byID[id] != nil, !ids.contains(id) else { return }
        ids.append(id)
        if pinned == nil { pinned = id }
    }

    mutating func remove(_ id: String) {
        ids.removeAll { $0 == id }
        if pinned == id { pinned = ids.first }
    }

    init(_ codes: [String] = [], pin: String? = nil) {
        for id in codes { add(id) }
        if let pin, ids.contains(pin) { pinned = pin }
    }

    static func parse(_ text: String?) throws -> Self {
        guard let text else { return Self() }
        let value = try JSONDecoder().decode(Self.self, from: Data(text.utf8))
        return Self(value.ids, pin: value.pinned)
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
}

final class Atlas: ObservableObject {
    static let shared = Atlas()
    @Published private(set) var selection = Selection()
    @Published private(set) var ready = false
    @Published private(set) var error: String?
    private let key = "orbit.cities.v1"
    private var writing = false
    private var loading = false

    @MainActor func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            selection = try Selection.parse(try await DM.storageGet(key))
            ready = true
            error = nil
        } catch {
            self.error = "Couldn’t load cities"
        }
    }

    @MainActor func update(_ value: Selection) {
        guard ready else { return }
        selection = value
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            // Coalesce rapid edits without letting an older write land last.
            while true {
                let snapshot = selection
                do {
                    try await DM.storageSet(key, snapshot.encoded())
                    error = nil
                } catch {
                    self.error = "Cities not saved"
                }
                if snapshot == selection { break }
            }
        }
    }
}

enum Clock {
    static let turn = 2 * Double.pi
    static let degree = Double.pi / 180
    static let sample = Date(timeIntervalSince1970: 1751379300)
    static func preview(_ example: String?) -> Date {
        example == "Winter" ? Date(timeIntervalSince1970: 1767249900) : sample
    }
    static func minute(_ date: Date) -> Date {
        Date(timeIntervalSince1970: floor(date.timeIntervalSince1970 / 60) * 60)
    }
    static func angle(_ minutes: Int) -> Double {
        (Double(minutes) / 1440 - 0.5) * turn
    }
    static func delta(_ from: Double, _ to: Double) -> Double {
        (to - from).remainder(dividingBy: turn)
    }
    static func shift(_ date: Date, steps: Int) -> Date {
        let q = date.timeIntervalSince1970 / 900
        let base = steps > 0 ? floor(q) : ceil(q)
        return Date(timeIntervalSince1970: (base + Double(steps)) * 900)
    }
    static func scrub(_ date: Date, rotation: Double) -> Date {
        let q = date.timeIntervalSince1970 / 900 + rotation / turn * 96
        return Date(timeIntervalSince1970: q.rounded() * 900)
    }
    static func meeting(_ cities: [City], at date: Date) -> String {
        cities.map {
            let d = Civil(date, zone: $0.zone)
            return "\($0.name) \(d.day), \(d.year) \(d.time) (\(d.offset))"
        }.joined(separator: "  •  ")
    }
}

struct Civil {
    let minutes: Int
    let time: String
    let day: String
    let year: Int
    let offset: String
    static let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
    static let weekdays = ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"]
    init(_ date: Date, zone: TimeZone = .gmt) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let d = calendar.dateComponents([.year,.month,.day,.weekday,.hour,.minute], from: date)
        minutes = d.hour! * 60 + d.minute!
        time = String(format: "%02d:%02d", d.hour!, d.minute!)
        year = d.year!
        day = "\(Self.weekdays[d.weekday! - 1]), \(d.day!) \(Self.months[d.month! - 1])"
        let m = zone.secondsFromGMT(for: date) / 60
        let fraction = abs(m) % 60 == 0 ? "" : String(format: ":%02d", abs(m) % 60)
        offset = m == 0 ? "UTC" : "UTC\(m < 0 ? "−" : "+")\(abs(m) / 60)\(fraction)"
    }
}

// Solar declination and the Sun's hour angle at Greenwich, in radians.
struct Sun {
    let declination: Double
    let greenwich: Double
    init(_ date: Date) {
        let n = date.timeIntervalSince1970 / 86400 - 10957.5
        let rad = Clock.degree
        let anomaly = (357.528 + 0.9856003 * n) * rad
        let mean = 280.460 + 0.9856474 * n
        let longitude = (mean + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly)) * rad
        let tilt = (23.439 - 0.0000004 * n) * rad
        declination = asin(sin(tilt) * sin(longitude))
        let ascension = atan2(cos(tilt) * sin(longitude), cos(longitude))
        greenwich = ((mean + 360 * n) * rad - ascension).remainder(dividingBy: Clock.turn)
    }
    func isDay(_ city: City) -> Bool {
        let phi = city.latitude * Clock.degree
        let h = greenwich + city.longitude * Clock.degree
        return sin(phi) * sin(declination) + cos(phi) * cos(declination) * cos(h) >= 0
    }
    func shadowRadius(at angle: Double) -> Double {
        // The day/night boundary crosses each meridian at most once.
        let t = tan(declination)
        let latitude = atan(-cos(angle) / (t == 0 ? 1e-12 : t))
        return min(1, max(0, (.pi / 2 - latitude) / (130 * Clock.degree)))
    }
}

struct Reading: Identifiable {
    let city: City
    let local: Civil
    let day: Bool
    var id: String { city.id }
    var angle: Double { Clock.angle(local.minutes) }
    init(_ city: City, _ date: Date, _ sun: Sun) {
        self.city = city
        local = Civil(date, zone: city.zone)
        day = sun.isDay(city)
    }

    // Split at the widest gap, then pool adjacent overlapping labels.
    // Their pointer tips stay on the exact civil times, even for ties.
    static func placed(_ readings: [Reading]) -> [(Reading, Double)] {
        let sorted = readings.sorted { $0.local.minutes < $1.local.minutes }
        let n = sorted.count
        guard n > 0 else { return [] }
        let gap = 0.285
        var start = 0
        var widest = -1.0
        for i in sorted.indices {
            let prev = i == 0 ? sorted[n-1].angle - Clock.turn : sorted[i-1].angle
            if sorted[i].angle - prev > widest {
                widest = sorted[i].angle - prev
                start = i
            }
        }
        var blocks: [(mean: Double, count: Int)] = []
        for i in 0..<n {
            let j = start + i
            var x = sorted[j % n].angle + (j >= n ? Clock.turn : 0) - gap * Double(i)
            var count = 1
            while let last = blocks.last, x < last.mean {
                blocks.removeLast()
                x = (x * Double(count) + last.mean * Double(last.count)) / Double(count + last.count)
                count += last.count
            }
            blocks.append((x,count))
        }
        var result: [(Reading, Double)] = []
        for block in blocks {
            for _ in 0..<block.count {
                let i = result.count
                result.append((sorted[(start+i) % n], block.mean + gap * Double(i)))
            }
        }
        return result
    }
}
