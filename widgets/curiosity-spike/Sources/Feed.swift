import Foundation
import Combine
import DockMagicKit

enum Edition: String, Codable, CaseIterable {
    case en, es, fr, de
    var title: String {
        switch self {
        case .en: "English"
        case .es: "Spanish"
        case .fr: "French"
        case .de: "German"
        }
    }
}

struct Topic: Codable {
    let article: String
    let views: Int
    var history: [Int?] = []
    var title: String { article.replacingOccurrences(of: "_", with: " ") }
    var path: String {
        article.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? ""
    }
    var change: Double? {
        guard history.count == 7, let prior = history[5], prior > 0 else { return nil }
        return 100 * Double(views - prior) / Double(prior)
    }
    var delta: String {
        guard let change else { return "—" }
        if change > 9999 { return ">9999%" }
        if abs(change) < 0.5 && change != 0 { return change > 0 ? "+<1%" : "−<1%" }
        return (change > 0 ? "+" : "") + String(Int(change.rounded())) + "%"
    }
}

struct Chart: Codable {
    let edition: Edition
    let day: String
    var rows: [Topic]
    var leaders: Set<Int> {
        let gains = rows.indices.filter { (rows[$0].change ?? 0) > 0 }
        return Set(gains.sorted { rows[$0].change! > rows[$1].change! }.prefix(3))
    }
    static func days(_ now: Date) -> [String] {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyyMMdd"
        return (1...7).reversed().map { f.string(from: now.addingTimeInterval(-86400 * Double($0))) }
    }
    static func eligible(_ name: String) -> Bool {
        let n = name.lowercased().replacingOccurrences(of: "_", with: " ")
        if ["", "-", ".", "..", "main page", "undefined", "null", "404.php"].contains(n) { return false }
        guard let colon = n.firstIndex(of: ":") else { return true }
        let ignored = "special|especial|spécial|spezial|wikipedia|wikipédia|help|hilfe|ayuda|aide|portal|portail|file|image|datei|archivo|fichier|talk|discussion|diskussion|discusión|category|categoría|catégorie|kategorie|user|usuario|utilisateur|benutzer|template|modèle|plantilla|vorlage|mediawiki|module|modul|módulo|media|project|draft|annexe|anexo|book|timedtext"
        let prefix = n[..<colon]
        return !ignored.split(separator:"|").contains(prefix) && !prefix.hasSuffix(" talk") && !prefix.hasPrefix("discussion ") && !prefix.hasSuffix(" diskussion") && !prefix.hasSuffix(" discusión")
    }
    struct Top: Decodable {
        struct Item: Decodable { let articles: [Entry] }
        struct Entry: Decodable { let article: String; let views: Int; let rank: Int }
        let items: [Item]
    }
    static func parse(_ text: String) throws -> [Topic] {
        let feed = try JSONDecoder().decode(Top.self, from: Data(text.utf8))
        var seen = Set<String>()
        var result = [Topic]()
        for item in (feed.items.first?.articles ?? []).sorted(by: { $0.rank < $1.rank }) {
            if item.views > 0 && eligible(item.article) && seen.insert(item.article).inserted {
                result.append(Topic(article: item.article, views: item.views))
                if result.count == 10 { break }
            }
        }
        guard !result.isEmpty else { throw BadFeed.unavailable }
        return result
    }
    struct Week: Decodable {
        struct Day: Decodable { let timestamp: String; let views: Int }
        let items: [Day]
    }
    static func series(_ text: String, days: [String], last: Int) throws -> [Int?] {
        let feed = try JSONDecoder().decode(Week.self, from: Data(text.utf8))
        var values = [String:Int]()
        for item in feed.items where item.views >= 0 {
            values[item.timestamp] = item.views
        }
        return days.dropLast().map { values[$0 + "00"] } + [last]
    }
    var encoded: String? { (try? JSONEncoder().encode(self)).map { String(decoding:$0, as: UTF8.self) } }
    static func restore(_ text: String?, _ edition: Edition) -> Chart? {
        guard let text, let chart = try? JSONDecoder().decode(Self.self, from: Data(text.utf8)),
              chart.edition == edition, chart.day.count == 8, !chart.rows.isEmpty,
              chart.rows.count <= 10, chart.rows.allSatisfy({ $0.views > 0 && eligible($0.article) && $0.history.count == 7 && $0.history.compactMap({$0}).allSatisfy({$0 >= 0}) }) else { return nil }
        return chart
    }
    static var sample: Chart {
        let titles = ["Solar eclipse","Great Barrier Reef","Challenger Deep","Aurora","Blue moon","Mount Everest","Giant Pacific octopus","Halley’s Comet","Voyager 1","Northern Hemisphere"]
        let counts = [824510,593802,461910,387403,347302,295301,266811,210570,190120,153297]
        let patterns = [[7,25,15,39,29,44,100],[65,78,44,58,99,115,100],[12,13,38,22,13,25,100],[50,75,41,100,62,94,100],[17,32,14,48,20,62,100],[135,93,141,125,98,132,100],[35,72,60,88,62,89,100],[22,18,31,8,17,14,100],[120,11,65,38,42,105,100],[78,55,69,112,90,83,100]]
        return Chart(edition:.en,day:"20260812",rows: titles.indices.map { i in
            Topic(article:titles[i], views:counts[i], history:patterns[i].map { counts[i] * $0 / 100 })
        })
    }
}
enum BadFeed: Error { case unavailable }
@MainActor final class SpikeModel: ObservableObject {
    static let shared = SpikeModel()
    @Published var edition = Edition.en
    @Published var chart: Chart?
    @Published var busy = false
    @Published var error: String?
    @Published var linkFailed = false
    private var initialized = false
    private var lastSuccess: Date?
    private func fetch(_ path: String) async throws -> String {
        let r = try await DM.http("https://wikimedia.org/api/rest_v1/metrics/pageviews/" + path, headers:["User-Agent":"CuriositySpike/1.0 (desktop pageview reader)"])
        guard r.status == 200 else { throw BadFeed.unavailable }
        return r.text
    }
    func refresh(_ selected: Edition? = nil) async {
        guard !busy else { return }
        if selected == nil, error == nil, let lastSuccess,
           Date().timeIntervalSince(lastSuccess) < 300,
           chart?.day == Chart.days(Date()).last { return }
        busy = true
        defer { busy = false }
        error = nil
        linkFailed = false
        if let selected {
            edition = selected
            chart = nil
            try? await DM.storageSet("edition", selected.rawValue)
        } else if !initialized {
            edition = Edition(rawValue:(try? await DM.storageGet("edition")) ?? "") ?? .en
        }
        initialized = true
        let key = "chart-" + edition.rawValue
        if chart == nil { chart = Chart.restore(try? await DM.storageGet(key), edition) }
        let days = Chart.days(Date())
        let day = days[6]
        let date = day.prefix(4) + "/" + day.dropFirst(4).prefix(2) + "/" + day.suffix(2)
        let project = edition.rawValue + ".wikipedia/all-access/"
        do {
            var rows = try Chart.parse(await fetch("top/" + project + date))
            var partial = false
            for i in rows.indices {
                do {
                    let path = "per-article/" + project + "user/" + rows[i].path + "/daily/" + days[0] + "/" + day
                    rows[i].history = try Chart.series(await fetch(path), days:days, last:rows[i].views)
                } catch {
                    partial = true
                    if chart?.day == day, let old = chart?.rows.first(where:{$0.article == rows[i].article}) {
                        rows[i].history = old.history
                    } else {
                        rows[i].history = [nil,nil,nil,nil,nil,nil,rows[i].views]
                    }
                }
            }
            let fresh = Chart(edition:edition,day:day,rows:rows)
            chart = fresh
            lastSuccess = Date()
            if let text = fresh.encoded { try? await DM.storageSet(key,text) }
            if partial { error = "Some trends unavailable" }
        } catch DMError.permissionDenied { error = "Allow network access to load rankings" }
        catch DMError.offline { error = "Offline" }
        catch { self.error = "Yesterday’s feed is unavailable" }
        if error != nil { DM.retryRefresh("curiosity-spike") }
    }
}
