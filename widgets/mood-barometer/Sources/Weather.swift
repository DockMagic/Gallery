import SwiftUI
import DockMagicKit

struct Reading: Codable, Equatable {
    let day: Int
    let score: Int
    let label: String
    static let labels = ["Extreme Fear","Fear","Neutral","Greed","Extreme Greed"]
    var rank: Int { Self.labels.firstIndex(of: label) ?? 2 }
    var icon: String { ["cloud.bolt.rain.fill","cloud.rain.fill","cloud.fill","cloud.sun.fill","sun.max.fill"][rank] }
    var angle: Double { Double(score - 50) * 1.36 }
    static func today(_ date: Date = .now) -> Int { Int(floor(date.timeIntervalSince1970 / 86400)) }
    static func date(_ day: Int, year: Bool = false) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT:0)
        f.dateFormat = year ? "MMM d, yyyy" : "MMM d"
        return f.string(from:Date(timeIntervalSince1970:Double(day)*86400))
    }
    static func parse(_ data: Data, today: Int = today()) -> [Reading] {
        guard let json = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let rows = json["data"] as? [[String:Any]] else { return [] }
        var days = [Int:Reading]()
        for row in rows {
            guard let stamp = row["timestamp"] as? String, let seconds = Int(stamp),
                  seconds >= 1514764800, seconds/86400 <= today,
                  let value = row["value"] as? String, let score = Int(value), (0...100).contains(score),
                  let label = row["value_classification"] as? String, labels.contains(label) else { continue }
            let day = seconds/86400
            days[day] = Reading(day:day,score:score,label:label)
        }
        return days.values.sorted { $0.day > $1.day }.prefix(30).map { $0 }
    }
    static let demo: [Reading] = [72,65,60,51,52,58,74,78,79,65,48,46,41,35,22,19,28,31,37,48,50,57,62,56,46,38,29,20,24,30].enumerated().map { i,s in
        Reading(day:today()-i,score:s,label:labels[s<25 ? 0 : s<45 ? 1 : s<56 ? 2 : s<75 ? 3 : 4])
    }
}

struct Logbook: Codable {
    var readings: [Reading] = []
    var checked: Date = .distantPast
    var status = "Loading"
    var latest: Reading? { readings.first }
    var old: Bool { status != "" || (latest?.day ?? 0) < Reading.today() }
    func due(_ now: Date) -> Bool {
        let age = now.timeIntervalSince(checked)
        return age < 0 || age >= 14400
    }
    var encoded: String? { (try? JSONEncoder().encode(self)).map { String(decoding:$0,as:UTF8.self) } }
    static func restore(_ raw: String) -> Logbook? {
        guard let book = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
              book.latest != nil, book.readings.allSatisfy({ (0...100).contains($0.score) && (17000...Reading.today()).contains($0.day) && Reading.labels.contains($0.label) }) else { return nil }
        return book
    }
    static func preview(_ state: PreviewState?, _ example: String?) -> Logbook {
        if example == "Upper limit" {
            return Logbook(readings:[Reading(day:Reading.today()-2,score:100,label:"Extreme Greed")],status:"Offline")
        }
        switch state {
        case .loading: return Logbook()
        case .empty: return Logbook(status:"No data")
        case .failed: return Logbook(status:"Offline")
        default: return Logbook(readings:Reading.demo,checked:.now,status:"")
        }
    }
}
final class Station: ObservableObject {
    static let shared = Station()
    @Published var book = Logbook()
    private var busy = false
    private let key = "mood.weather.v1"
    @MainActor func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if book.latest == nil, let raw = try? await DM.storageGet(key), let saved = Logbook.restore(raw) { book = saved }
        guard book.due(.now) else { return }
        do {
            let r = try await DM.http("https://api.alternative.me/fng/?limit=30")
            guard r.status == 200, !r.truncated else { throw URLError(.badServerResponse) }
            let list = Reading.parse(r.body)
            if let first = list.first, first.day >= (book.latest?.day ?? 0) {
                book = Logbook(readings:list,checked:.now,status:"")
                if let raw = book.encoded { try? await DM.storageSet(key,raw) }
                return
            }
            book.status = "No data"
        } catch DMError.permissionDenied { book.status = "Access denied" }
          catch DMError.offline { book.status = "Offline" }
          catch { book.status = "Unavailable" }
        DM.retryRefresh("mood-barometer")
    }
}
