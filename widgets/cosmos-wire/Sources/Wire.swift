import Foundation
import SwiftUI
import DockMagicKit

struct Story: Identifiable, Codable, Equatable {
    let id: Int
    let title, source, link: String
    let date: Date

    static func parse(_ data: Data) throws -> [Story] {
        let json = try JSONSerialization.jsonObject(with: data) as? [String:Any]
        guard let rows = json?["results"] as? [Any] else { throw CocoaError(.coderReadCorrupt) }
        let normal = ISO8601DateFormatter(), fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
        var ids = Set<Int>()
        let items = rows.compactMap { element -> Story? in
            guard let row = element as? [String:Any], let id = row["id"] as? Int, id > 0,
                  let title = (row["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
                  let source = (row["news_site"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !source.isEmpty,
                  let link = row["url"] as? String, let url = URL(string: link),
                  url.scheme == "https", url.host?.isEmpty == false, url.user == nil,
                  let raw = row["published_at"] as? String,
                  let date = normal.date(from: raw) ?? fractional.date(from: raw),
                  ids.insert(id).inserted else { return nil }
            return Story(id:id,title:title,source:source,link:link,date:date)
        }
        if items.isEmpty && !rows.isEmpty { throw CocoaError(.coderReadCorrupt) }
        return items.sorted { $0.date > $1.date }
    }
}

func elapsed(_ date: Date, _ now: Date) -> String {
    let minutes = max(0,Int(now.timeIntervalSince(date)/60))
    switch minutes {
    case 0: return "just now"
    case 1..<60: return "\(minutes)m ago"
    case 60..<1440: return "\(minutes/60)h ago"
    default: return "\(minutes/1440)d ago"
    }
}

struct Roll: Codable, Equatable {
    var stories = [Story]()
    var sound = true
    var muted = Set<String>()
    var read = Set<Int>()
    var printed = Set<Int>()
    var checked: Date?
    var lastTop: Int?
    var visible: [Story] { stories.filter { !muted.contains($0.source) } }
    var unread: Int { visible.filter { !read.contains($0.id) }.count }
    var sources: [String] { muted.union(stories.map(\.source)).sorted() }
    mutating func markAll() { read.formUnion(stories.map(\.id)) }
    mutating func replace(_ fresh: [Story], at date: Date) {
        stories = Array(fresh.prefix(40))
        checked = date
        let ids = stories.map(\.id)
        read.formIntersection(ids)
        if printed.count > 2000 { printed.formIntersection(ids) }
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func decode(_ string: String) throws -> Roll { try JSONDecoder().decode(Self.self,from:Data(string.utf8)) }
}

@MainActor final class Wire: ObservableObject {
    static let shared = Wire()
    @Published var roll = Roll()
    @Published var failed = false
    @Published var busy = false
    @Published var warning = ""
    private var restored = false
    private var saving = false
    private let key = "cosmos.v1"

    func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if !restored {
            if let saved = try? await DM.storageGet(key), let cached = try? Roll.decode(saved) { roll = cached }
            restored = true
        }
        do {
            let response = try await DM.http("https://api.spaceflightnewsapi.net/v4/articles/?limit=40&ordering=-published_at")
            guard response.status == 200, !response.truncated else { throw URLError(.badServerResponse) }
            roll.replace(try Story.parse(response.body),at:Date())
            failed = false
            save()
        } catch {
            failed = true
            DM.retryRefresh("cosmos-wire")
        }
    }
    func save() {
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while true {
                let snapshot = roll
                do { try await DM.storageSet(key, snapshot.encoded()) }
                catch { warning = "Couldn’t save changes."; return }
                if snapshot == roll { return }
            }
        }
    }
    func open(_ item: Story) async {
        do {
            try await DM.openURL(item.link)
            roll.read.insert(item.id)
            save()
        } catch {
        }
    }
}
