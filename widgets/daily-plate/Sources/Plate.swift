import DockMagicKit
import SwiftUI
import Combine

struct Plate: Codable {
    var date: String
    var caption: String
    var credit: String
    var page: String
    var source: String?
    var bytes: Data?
    var article: Bool { source == nil }

    static func day(_ offset: Int, now: Date = Date(), zone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let d = cal.date(byAdding: .day, value: -offset, to: now) ?? now
        let p = cal.dateComponents([.year,.month,.day], from:d)
        return String(format:"%04d/%02d/%02d",p.year!,p.month!,p.day!)
    }
    static func label(_ date:String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "yyyy/MM/dd"
        guard let d = f.date(from:date) else { return date }
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:d)
    }
    static func parse(_ data:Data, date:String) -> Plate? {
        typealias Object = [String:Any]
        guard let root = try? JSONSerialization.jsonObject(with:data) as? Object else { return nil }
        func get(_ obj:Object,_ path:String...) -> String? {
            var value:Any = obj
            for k in path {
                guard let v = (value as? Object)?[k] else { return nil }
                value = v
            }
            guard let s = (value as? String)?.trimmingCharacters(in:.whitespacesAndNewlines), !s.isEmpty else { return nil }
            return s
        }
        if let i = root["image"] as? Object,
           let raw = get(i,"thumbnail","source") ?? get(i,"image","source"),
           let url = URL(string:raw), url.scheme == "https",
           ["thumb.wikimedia.org","upload.wikimedia.org"].contains(url.host ?? ""),
           let page = get(i,"file_page"), page.hasPrefix("https://commons.wikimedia.org/wiki/") || page.hasPrefix("https://en.wikipedia.org/wiki/") {
            let src = raw.components(separatedBy:"?")[0].replacingOccurrences(of:"https://thumb.wikimedia.org/",with:"https://upload.wikimedia.org/")
            let author = get(i,"artist","text") ?? get(i,"artist","name") ?? get(i,"credit","text") ?? "Artist unknown"
            let credit = [author,get(i,"license","type")].compactMap{$0}.joined(separator:"  ·  ")
            let caption = get(i,"description","text") ?? get(i,"title")?.replacingOccurrences(of:"File:",with:"") ?? "Picture of the day"
            return Plate(date:date,caption:caption,credit:credit,page:page,source:src)
        }
        guard let t = root["tfa"] as? Object, let page = get(t,"content_urls","desktop","page"),
              page.hasPrefix("https://en.wikipedia.org/wiki/"), let title = get(t,"normalizedtitle") ?? get(t,"title"),
              let body = get(t,"extract") ?? get(t,"description") else { return nil }
        return Plate(date:date,caption:body,credit:title,page:page)
    }
    static func restore(_ data:Data, date:String) -> Plate? {
        guard let p = try? JSONDecoder().decode(Plate.self,from:data), p.date == date,
              p.article || p.bytes.flatMap({NSImage(data:$0)}) != nil else { return nil }
        return p
    }
}

@MainActor final class Gallery: ObservableObject {
    static let shared = Gallery()
    @Published var today = Plate.day(0)
    @Published var entries = [String:Plate]()
    @Published var failures = Set<String>()
    var images = [String:NSImage]()
    private var pending = Set<String>()
    private var ticks:AnyCancellable?
    init() {
        ticks = DM.refreshes.filter{$0 == "daily-plate"}.sink { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
    }
    func refresh() async {
        let day = Plate.day(0)
        if today != day {
            today = day
            let week = Set((0...7).map{Plate.day($0)})
            entries = entries.filter{week.contains($0.key)}
            images = images.filter{week.contains($0.key)}
            failures.formIntersection(week)
        }
        await load(day)
    }
    func install(_ plate:Plate) {
        if let data = plate.bytes { images[plate.date] = NSImage(data:data) }
        entries[plate.date] = plate
    }
    func load(_ date:String) async {
        guard entries[date] == nil, pending.insert(date).inserted else { return }
        defer { pending.remove(date) }
        failures.remove(date)
        let key = "plate-" + date.replacingOccurrences(of:"/",with:"-")
        if let data = try? await DM.dataGet(key), let saved = Plate.restore(data,date:date) {
            install(saved)
            return
        }
        do {
            let r = try await DM.http("https://en.wikipedia.org/api/rest_v1/feed/featured/" + date)
            guard r.status == 200, var plate = Plate.parse(r.body,date:date) else { throw URLError(.badServerResponse) }
            if let src = plate.source {
                let small = src.replacingOccurrences(of:"/[0-9]+px-",with:"/500px-",options:.regularExpression)
                for path in src == small ? [src] : [src,small] {
                    if let photo = try? await DM.http(path), photo.status == 200, !photo.truncated, NSImage(data:photo.body) != nil {
                        plate.bytes = photo.body
                        break
                    }
                }
                guard plate.bytes != nil else { throw URLError(.cannotDecodeContentData) }
            }
            install(plate)
            if let data = try? JSONEncoder().encode(plate) { try? await DM.dataSet(key,data) }
            if let names = try? await DM.dataNames() {
                let cutoff = "plate-" + Plate.day(7).replacingOccurrences(of:"/",with:"-")
                for name in names where name.hasPrefix("plate-") && name < cutoff { try? await DM.dataSet(name,nil) }
            }
        } catch {
            failures.insert(date)
            if date == today {
                if let names = try? await DM.dataNames(), let last = names.filter({$0.hasPrefix("plate-") && $0 < key}).max(),
                   let data = try? await DM.dataGet(last), let old = Plate.restore(data,date:String(last.dropFirst(6)).replacingOccurrences(of:"-",with:"/")) {
                    install(old)
                }
                DM.retryRefresh("daily-plate")
            }
        }
    }
}
