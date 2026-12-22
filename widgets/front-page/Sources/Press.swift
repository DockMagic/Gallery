import SwiftUI
import DockMagicKit
import Combine

enum SectionName: String, CaseIterable, Codable {
    case top = "Top", best = "Best", ask = "Ask", show = "Show", saved = "Saved"
    var path: String { rawValue.lowercased() + "stories" }
}

struct Story: Codable, Identifiable {
    let id: Int
    let title: String
    let score: Int
    let comments: Int
    var link: String? = nil
    var discussion: String { "https://news.ycombinator.com/item?id=\(id)" }
    struct Item: Decodable {
        let id: Int
        let title, url, type: String?
        let score, descendants: Int?
        let deleted, dead: Bool?
    }
    static func parse(_ data: Data) -> Story? {
        guard let item = try? JSONDecoder().decode(Item.self, from: data),
              item.id > 0, item.type == "story", item.dead != true, item.deleted != true,
              let title = item.title?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty, let points = item.score, points >= 0 else { return nil }
        var story = Story(id: item.id, title: title, score: points, comments: max(0,item.descendants ?? 0))
        if let s = item.url, let u = URL(string:s), ["http","https"].contains(u.scheme?.lowercased()),
           u.host?.isEmpty == false, u.user == nil, u.password == nil { story.link = u.absoluteString }
        return story
    }
    var points: String { score >= 10000 ? "\(score/1000)k" : String(score) }
}

struct Edition: Codable {
    let stories: [Story]
    let date: Date
    func due(_ now: Date) -> Bool { now < date || now.timeIntervalSince(date) >= 900 }
    func stamp(_ format: String, zone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = format
        return formatter.string(from:date)
    }
    static func ids(_ data: Data) throws -> [Int] {
        var seen = Set<Int>()
        return Array(try JSONDecoder().decode([Int].self,from:data).filter { $0 > 0 && seen.insert($0).inserted }.prefix(9))
    }
    static func fetch(_ path: String) async throws -> Data {
        let r = try await DM.http("https://hacker-news.firebaseio.com/v0/" + path + ".json")
        guard r.status == 200, !r.truncated else { throw URLError(.badServerResponse) }
        return r.body
    }
    static func read(_ section: SectionName) async throws -> Edition {
        let order = try ids(await fetch(section.path))
        var found = [Int:Story]()
        try await withThrowingTaskGroup(of: Story?.self) { group in
            for id in order {
                group.addTask {
                    let data = try await fetch("item/\(id)")
                    return Story.parse(data)
                }
            }
            for try await story in group {
                if let story { found[story.id] = story }
            }
        }
        let stories = order.compactMap { found[$0] }
        guard !stories.isEmpty else { throw URLError(.cannotParseResponse) }
        return Edition(stories:stories,date:Date())
    }
}

struct Clippings: Codable {
    var stories = [Story]()
    func contains(_ s: Story) -> Bool { stories.contains { $0.id == s.id } }
    mutating func toggle(_ s: Story) {
        if contains(s) { stories.removeAll { $0.id == s.id } }
        else { stories.insert(s,at:0) }
    }
}

@MainActor final class Press: ObservableObject {
    static let shared = Press()
    @Published var pages = [SectionName:Edition]()
    @Published var saved = Clippings()
    @Published var failed = Set<SectionName>()
    @Published var busy = Set<SectionName>()
    @Published var notice = ""
    @Published var writing = false
    @Published var ready = false
    private var startup: Task<Void,Never>?
    private var tick: AnyCancellable?
    init() {
        tick = DM.refreshes.filter { $0 == "front-page" }.sink { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                await self.load(.top)
                for k in SectionName.allCases where k != .top && (self.pages[k] != nil || self.failed.contains(k)) {
                    await self.load(k)
                }
            }
        }
    }
    func restore() async {
        if startup == nil {
            startup = Task {
                do {
                    if let data = try await DM.dataGet("clippings.json") {
                        saved = try JSONDecoder().decode(Clippings.self,from:data)
                    }
                    ready = true
                } catch { notice = "Saved stories unavailable. Saving is paused." }
                if let data = try? await DM.dataGet("editions.json"),
                   let cached = try? JSONDecoder().decode([SectionName:Edition].self,from:data) { pages = cached }
            }
        }
        await startup?.value
    }
    func load(_ k: SectionName) async {
        await restore()
        guard k != .saved, !busy.contains(k), failed.contains(k) || pages[k]?.due(Date()) != false else { return }
        busy.insert(k)
        defer { busy.remove(k) }
        do {
            pages[k] = try await Edition.read(k)
            failed.remove(k)
            try? await DM.dataSet("editions.json", JSONEncoder().encode(pages))
        } catch {
            failed.insert(k)
            DM.retryRefresh("front-page")
        }
    }
    func save(_ s: Story) async {
        guard ready, !writing else { return }
        writing = true
        defer { writing = false }
        var next = saved
        next.toggle(s)
        do {
            try await DM.dataSet("clippings.json", JSONEncoder().encode(next))
            saved = next
            notice = ""
        } catch { notice = "Could not update saved stories." }
    }
    func open(_ s: Story, article: Bool) async {
        notice = ""
        if article, let link = s.link {
            do { try await DM.openURL(link); return }
            catch { notice = "Click the title above the comments to read the article." }
        }
        do { try await DM.openURL(s.discussion) }
        catch { notice = "Allow discussion links to open this story." }
    }
}
