import SwiftUI
import DockMagicKit

struct Quake: Codable, Identifiable, Equatable {
    let id: String
    let place: String
    let mag, depth, time: Double
    var label: String { String(format:"M%.1f",mag) }
    var url: String { "https://earthquake.usgs.gov/earthquakes/eventpage/" + id }
    var clock: String {
        let d = Calendar(identifier:.gregorian).dateComponents(in:.current, from:Date(timeIntervalSince1970:time))
        return String(format:"%02d:%02d",d.hour ?? 0,d.minute ?? 0)
    }

    static func parse(_ data: Data) throws -> [Quake] {
        struct Feed: Decodable {
            struct Feature: Decodable {
                struct Properties: Decodable {
                    let mag, time: Double?
                    let type, place: String?
                }
                struct Geometry: Decodable { let coordinates: [Double?] }
                let id: String?
                let properties: Properties
                let geometry: Geometry?
            }
            let features: [Feature]
        }
        let feed = try JSONDecoder().decode(Feed.self, from:data)
        var seen = Set<String>()
        return feed.features.compactMap { f -> Quake? in
            let p = f.properties
            guard p.type == "earthquake", let id = f.id, !id.isEmpty,
                  id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }),
                  let m = p.mag, let t = p.time, t > 0,
                  let coords = f.geometry?.coordinates, coords.count >= 3,
                  let z = coords[2], seen.insert(id).inserted else { return nil }
            return Quake(id:id,place:p.place ?? "Unknown location",mag:m,depth:z,time:t/1000)
        }.sorted { $0.time > $1.time }
    }
}

struct Filters: Codable {
    var minimum: Int? = nil
    var query = ""
    func apply(_ items:[Quake], now:Double) -> [Quake] {
        let term = query.trimmingCharacters(in:.whitespacesAndNewlines)
        return items.filter {
            $0.time <= now && $0.time >= now-86400 &&
            $0.mag >= Double(minimum ?? -100) &&
            (term.isEmpty || $0.place.range(of:term, options:[.caseInsensitive,.diacriticInsensitive]) != nil)
        }
    }
}

struct Record: Codable {
    var day = [Quake]()
    var latest: Quake?
    var dayStamp = 0.0
    var sigStamp = 0.0
    mutating func replace(_ events:[Quake], now:Double) -> Double? {
        let known = Set(day.map(\.id))
        let peak = dayStamp == 0 ? nil : events.filter { !known.contains($0.id) && $0.time >= now-86400 && $0.time <= now }.map(\.mag).max()
        day = events
        dayStamp = now
        return peak
    }
    static var example: Record {
        let names = ["18 km SE of Hilo, Hawaii","South of the Fiji Islands","8 km N of Ridgecrest, CA","Off the coast of Honshu, Japan","42 km W of Coquimbo, Chile","Iceland region","12 km E of Anchorage, Alaska"]
        var r = Record()
        r.dayStamp = 1797955620
        r.sigStamp = r.dayStamp
        for i in 0..<89 {
            let m = i == 3 ? 6.2 : Double((i*37+24)%49)/10+0.5
            let age = Double(i*965+420)+sin(Double(i)*12.83)*390
            r.day.append(Quake(id:String(i),place:names[i%7],mag:m,depth:Double(i*31%144)+8.3,time:r.dayStamp-age))
        }
        r.latest = r.day[3]
        return r
    }
}

@MainActor final class Recorder: ObservableObject {
    static let shared = Recorder()
    @Published var record = Record()
    @Published var filters = Filters() { didSet { if ready { save(filters,key:"drum.filters") } } }
    @Published var ready = false
    @Published var busy = false
    @Published var failed = false
    var started = Date()
    var roll = DrumRoll()
    @Published var rolling = false
    private var writes: Task<Void,Never>?
    private var settle: Task<Void,Never>?

    func save<T:Encodable>(_ value:T,key:String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        let previous = writes
        let string = String(decoding:data,as:UTF8.self)
        writes = Task {
            await previous?.value
            try? await DM.storageSet(key,string)
        }
    }
    func read<T:Decodable>(_ key:String) async -> T? {
        guard let s = try? await DM.storageGet(key) else { return nil }
        return try? JSONDecoder().decode(T.self,from:Data(s.utf8))
    }
    func fetch(_ kind:String) async -> [Quake]? {
        guard let r = try? await DM.http("https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/\(kind).geojson"),
              r.status == 200, !r.truncated else { return nil }
        return try? Quake.parse(Data(r.text.utf8))
    }
    func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if !ready {
            record = await read("drum.record") ?? Record()
            filters = await read("drum.filters") ?? Filters()
            ready = true
        }
        let day = await fetch("all_day")
        let significant = await fetch("significant_month")
        let now = Date().timeIntervalSince1970
        if let day, let magnitude = record.replace(day,now:now) {
            started = Date()
            roll.begin(magnitude)
            rolling = true
            settle?.cancel()
            settle = Task {
                try? await Task.sleep(nanoseconds:UInt64(DrumRoll.duration * 1_000_000_000))
                if !Task.isCancelled { rolling = false }
            }
        }
        if let significant {
            record.latest = significant.first
            record.sigStamp = now
        }
        if day != nil || significant != nil { save(record,key:"drum.record") }
        failed = day == nil || significant == nil
        if failed { DM.retryRefresh("quake-drum") }
    }
}
