import SwiftUI
import DockMagicKit
import Combine

func stamp(_ date: Date, zone: TimeZone = .current) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = zone
    let d = cal.dateComponents([.year,.month,.day], from: date)
    return String(format:"%04d/%02d/%02d", d.year!, d.month!, d.day!)
}
func label(_ key: String, short: Bool = false) -> String {
    let month = Int(key.dropFirst(5).prefix(2)) ?? 0
    guard (1...12).contains(month) else { return "" }
    let name = "January February March April May June July August September October November December".split(separator:" ")[month-1]
    return short ? name.prefix(3).uppercased() : "\(name) \(Int(key.suffix(2)) ?? 0)"
}
let tabs = ["Events","Births","Holidays"]
struct Story: Codable {
    var text: String
    var year: Int?
    var link: String
    var photo: String?
    var detail: String?
    var date: String { year.map { $0 < 0 ? "\($0.magnitude) BC" : String($0) } ?? "Holiday" }
}
struct Edition: Codable {
    var day: String
    var lists: [[Story]]
    static func parse(_ data: Data, day: String) throws -> Edition {
        let raw = try JSONSerialization.jsonObject(with:data) as? [String:[[String:Any]]] ?? [:]
        func stories(_ category: String) -> [Story] {
            (raw[category] ?? []).compactMap { row in
                guard let text = row["text"] as? String, !text.isEmpty else { return nil }
                let pages = row["pages"] as? [[String:Any]] ?? []
                let page = pages.first
                let title = page?["title"] as? String ?? label(day).replacingOccurrences(of:" ",with:"_")
                let path = title.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn:"_-()."))) ?? ""
                let photos = pages.compactMap { ($0["thumbnail"] as? [String:Any])?["source"] as? String }
                let photo = photos.first { $0.hasPrefix("https://thumb.wikimedia.org/") || $0.hasPrefix("https://upload.wikimedia.org/") }
                let url = photo?.components(separatedBy:"?").first?.replacingOccurrences(of:"https://thumb.wikimedia.org/",with:"https://upload.wikimedia.org/")
                return Story(text:text,year:row["year"] as? Int,link:"https://en.wikipedia.org/wiki/"+path,photo:url,detail:page?["extract"] as? String)
            }
        }
        let events = stories("events")
        let lists = [events.isEmpty ? stories("selected") : events,stories("births"),stories("holidays")]
        guard lists.contains(where:{ !$0.isEmpty }) else { throw URLError(.cannotParseResponse) }
        return Edition(day:day,lists:lists)
    }
}
struct Bookmark: Codable {
    var day = ""
    var tab = 0
    var indices = [0,0,0]
    func restored(_ book: Edition) -> Bookmark {
        guard day == book.day, tabs.indices.contains(tab), indices.count == 3 else { return Bookmark(day:book.day) }
        var b = self
        for i in indices.indices where !book.lists[i].indices.contains(indices[i]) { b.indices[i] = 0 }
        return b
    }
    mutating func advance(_ count:Int) { indices[tab] = count > 0 ? (indices[tab]+1)%count : 0 }
}
@MainActor final class Archive: ObservableObject {
    static let shared = Archive()
    @Published var book: Edition?
    @Published var mark = Bookmark()
    @Published var error = ""
    @Published var busy = false
    var writing: Task<Void,Never>?
    var story: Story? { book?.lists[mark.tab].dropFirst(mark.indices[mark.tab]).first }
    func turn(to tab:Int? = nil) {
        guard let book else {return}
        if let tab { mark.tab = tab } else { mark.advance(book.lists[mark.tab].count) }
        let previous = writing
        let value = mark
        writing = Task {
            await previous?.value
            if let data = try? JSONEncoder().encode(value) {
                try? await DM.storageSet("position",String(decoding:data,as:UTF8.self))
            }
        }
    }
    func load() async {
        let day = stamp(Date())
        guard !busy, book?.day != day else {return}
        busy = true
        defer { busy = false }
        if book == nil, let data = try? await DM.dataGet("edition.json"),
           let saved = try? JSONDecoder().decode(Edition.self,from:data), saved.lists.count == 3 {
            let value = (try? await DM.storageGet("position")) ?? ""
            mark = ((try? JSONDecoder().decode(Bookmark.self,from:Data(value.utf8))) ?? Bookmark()).restored(saved)
            book = saved
        }
        guard book?.day != day else {return}
        do {
            let base = "https://en.wikipedia.org/api/rest_v1/feed/onthisday/"
            func fetch(_ group:String) async throws -> DMResponse {
                let r = try await DM.http(base+group+"/"+day.suffix(5))
                guard r.status == 200 else {throw URLError(.badServerResponse)}
                return r
            }
            let r = try await fetch("all")
            let fresh: Edition
            if r.truncated {
                // Large anniversaries can exceed the host's response limit.
                var lists = [[Story]]()
                for i in tabs.indices {
                    let part = try await fetch(tabs[i].lowercased())
                    lists.append(try Edition.parse(part.body,day:day).lists[i])
                }
                fresh = Edition(day:day,lists:lists)
            } else { fresh = try Edition.parse(r.body,day:day) }
            mark = Bookmark(day:day)
            book = fresh
            error = ""
            try? await DM.dataSet("edition.json",JSONEncoder().encode(fresh))
        } catch {
            self.error = (error as? DMError).map { e in
                switch e {
                case .permissionDenied: return "Allow network access to load today’s stories."
                case .offline: return "You’re offline. Reconnect to load today’s stories."
                default: return "Today’s edition is unavailable."
                }
            } ?? "Today’s edition is unavailable."
            DM.retryRefresh("on-this-date")
        }
    }
}
