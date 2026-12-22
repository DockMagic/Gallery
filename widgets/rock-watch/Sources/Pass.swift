import Foundation
import DockMagicKit
import Combine

struct Pass: Codable {
    let name: String
    let date: Date
    let moons: Double
    let speed: Double
    let meters: Double?

    static func days(_ interval: Double) -> String {
        interval < 86400 ? "<1d" : "\(Int(interval / 86400))d"
    }

    var comparison: String {
        guard let m = meters else { return "Size unknown" }
        let (length, unit, plural) = m < 65 ? (12.0,"bus","buses") :
            m < 600 ? (200.0,"stadium","stadiums") : (1000.0,"mountain","mountains")
        let n = (m / length * 10).rounded() / 10
        let count = n == 0 ? "<0.1" : String(format: n == n.rounded() ? "%.0f" : "%.1f", n)
        return String(format:"≈%.0f m · ",max(1,m)) + count + " " + (n == 1 ? unit : plural)
    }
}

struct Almanac: Codable {
    let updated: Date
    let passes: [Pass]
    func upcoming(_ now: Date) -> [Pass] { passes.filter { $0.date > now } }
    static func parse(_ data: Data, now: Date) throws -> Almanac {
        struct Feed: Decodable {
            let count: Int
            let fields: [String]?
            let data: [[String?]]?
        }
        let feed = try JSONDecoder().decode(Feed.self, from:data)
        let bad = URLError(.cannotParseResponse)
        guard feed.count == (feed.data?.count ?? 0) else { throw bad }
        let rows = try (feed.data ?? []).map { row -> Pass in
            func value(_ key: String) -> String? {
                guard let i = feed.fields?.firstIndex(of:key), i < row.count else { return nil }
                return row[i]?.trimmingCharacters(in:.whitespaces)
            }
            func number(_ key: String) -> Double? { value(key).flatMap(Double.init) }
            guard let name = value("des"), !name.isEmpty,
                  let jd = number("jd"), (2400000...2800000).contains(jd),
                  let dist = number("dist"), (0...0.05).contains(dist),
                  let speed = number("v_rel"), (0...200).contains(speed) else { throw bad }
            // Current approximate TDB minus UTC in seconds.
            let date = Date(timeIntervalSince1970:(jd - 2440587.5)*86400 - 69.184)
            var meters: Double?
            if let d = number("diameter"), d > 0, d < 1000 { meters = d * 1000 }
            else if let h = number("h"), (0...40).contains(h) {
                meters = 1329000 * pow(10,-h/5) / sqrt(0.15)
            }
            return Pass(name:name,date:date,moons:dist*149597870.7/384400,speed:speed,meters:meters)
        }
        return Almanac(updated:now, passes:rows.sorted { $0.date < $1.date })
    }

    static let sampleBook = Almanac(updated:Date(timeIntervalSince1970:1797897600),passes:
        [("2026 XB3",3.2,34.0),("2026 XW4",12.7,195),("2026 XT6",7.1,12),("2026 YO1",17.9,1050),("2026 XA",0.8,72),("2026 YA",2.4,38)].enumerated().map { i,x in
            Pass(name:x.0,date:Date(timeIntervalSince1970:1798097600+Double(i)*72340),moons:x.1,speed:11.23+Double(i)*1.73,meters:x.2)
        })
}

final class WatchStore: ObservableObject {
    static let shared = WatchStore()
    @Published var book: Almanac?
    @Published var failed = false
    private var busy = false
    private let key = "rock-watch-v1"
    @MainActor func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if book == nil, let saved = try? await DM.storageGet(key) {
            book = try? JSONDecoder().decode(Almanac.self,from:Data(saved.utf8))
        }
        if let last = book?.updated, (0..<21600).contains(Date().timeIntervalSince(last)) { return }
        do {
            let response = try await DM.http("https://ssd-api.jpl.nasa.gov/cad.api?date-min=now&date-max=%2B30&dist-max=0.05&kind=a&diameter=true&sort=date")
            guard response.status == 200, !response.truncated else { throw URLError(.badServerResponse) }
            let result = try Almanac.parse(response.body,now:Date())
            book = result
            failed = false
            if let bytes = try? JSONEncoder().encode(result) {
                try? await DM.storageSet(key,String(decoding:bytes,as:UTF8.self))
            }
        } catch {
            failed = true
            DM.retryRefresh("rock-watch")
        }
    }
}
