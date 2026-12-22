import SwiftUI
import DockMagicKit
import Combine

func tagsFor(_ input: String) -> [String] {
    var tags = [String]()
    for part in input.lowercased().split(whereSeparator: { $0.isWhitespace || ",;".contains($0) }) {
        if !tags.contains(String(part)) { tags.append(String(part)) }
    }
    return tags
}
func valid(_ tags: [String]) -> Bool {
    (1...5).contains(tags.count) && tags.allSatisfy {
        (1...35).contains($0.count) && $0.allSatisfy { "abcdefghijklmnopqrstuvwxyz0123456789-+#.".contains($0) }
    }
}
func query(_ tags: [String], _ now: Double) -> String {
    let list = tags.joined(separator:";").addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? ""
    return "https://api.stackexchange.com/2.3/search/advanced?site=stackoverflow&closed=false&sort=creation&order=desc&pagesize=100&fromdate=\(Int(now)-86400)&tagged=\(list)"
}
func age(_ delta: Double) -> String {
    let n = max(0,Int(delta))
    if n < 60 { return "just now" }
    if n < 3600 { return "\(n/60) min ago" }
    if n < 86400 { return "\(n/3600) hr ago" }
    return "\(n/86400) day" + (n < 172800 ? "" : "s") + " ago"
}
func unescape(_ s:String) -> String {
    var result = ""
    for (i,part) in s.components(separatedBy:"&").enumerated() {
        if i == 0 { result += part; continue }
        if let end = part.firstIndex(of:";") {
            let key = String(part[..<end])
            var value = ["amp":"&","lt":"<","gt":">","quot":"\"","apos":"'","nbsp":" "][key]
            if key.hasPrefix("#"), let n = UInt32(key.dropFirst(key.hasPrefix("#x") ? 2 : 1), radix:key.hasPrefix("#x") ? 16 : 10), let scalar = UnicodeScalar(n) { value = String(scalar) }
            if let value { result += value + part[part.index(after:end)...]; continue }
        }
        result += "&" + part
    }
    return result
}
struct Question: Codable, Identifiable {
    let question_id:Int
    let title:String
    let score:Int
    let creation_date:Double
    let tags:[String]
    let answer_count:Int
    var id:Int { question_id }
}
struct ResponsePage: Decodable {
    let items:[Question]
    let backoff:Double?
    let quota_remaining:Int?
}
struct QueueData: Codable {
    var draft = ""
    var tags = [String]()
    var items = [Question]()
    var kept = [Question]()
    var taken = [Int]()
    var next = 0.0
    var updated = 0.0
    var failed = false
    func fresh(_ now:Double) -> [Question] {
        let excluded = Set(taken + kept.map(\.id))
        return items.filter { $0.answer_count == 0 && !excluded.contains($0.id) && now-$0.creation_date < 86400 }
    }
    mutating func take(_ q:Question, keep:Bool) {
        kept.removeAll { $0.id == q.id }
        if keep { kept.insert(q,at:0) }
        taken = Array((taken + [q.id]).suffix(5000))
    }
    mutating func select(_ new:[String]) {
        guard new != tags else { return }
        tags = new
        items = []
        failed = false
        updated = 0
    }
    mutating func reserve(_ now:Double) -> Bool {
        guard valid(tags), now >= next else { return false }
        next = now + 1200
        return true
    }
    static func sample(_ state: PreviewState, _ example:String?) -> Self {
        if state == .empty { return Self() }
        var d = Self(draft:"swift, python, css",tags:["swift","python","css"])
        if state == .failed { d.failed = true; return d }
        if state == .loading { return d }
        d.updated = Date.now.timeIntervalSince1970 - 180
        if example == "Caught up" { return d }
        let titles = ["How can I keep a scroll position when adding rows above it?", "Group overlapping time ranges in a list", "Why does my grid overflow its parent?", "How do I cancel a task when a view disappears?"]
        for i in 0..<12 {
            d.items.append(Question(question_id:2812-i,title:titles[i%4],score:[3,0,-1,2][i%4],creation_date:d.updated-Double(240+i*720),tags:[["swift","swiftui","scrollview"],["python","datetime"],["css","grid"],["swift","concurrency"]][i%4],answer_count:0))
        }
        return d
    }
}
@MainActor final class QueueModel: ObservableObject {
    static let shared = QueueModel()
    @Published var data = QueueData()
    @Published var ready = false
    @Published var busy = false
    @Published var warning = ""
    private var writer:Task<Bool,Never>?
    private var subscription:AnyCancellable?
    private var pending = false
    init() {
        subscription = DM.refreshes.filter { $0 == "answer-queue" }.receive(on: RunLoop.main).sink { [weak self] _ in
            Task { @MainActor in await self?.load() }
        }
        Task {
            do {
                if let s = try await DM.storageGet("queue") { data = try JSONDecoder().decode(QueueData.self,from:Data(s.utf8)) }
                ready = true
                if pending { await load() }
            } catch { warning = "Could not read saved tickets. Reopen the app." }
        }
    }
    @discardableResult func save() -> Task<Bool,Never> {
        let previous = writer
        let snapshot = data
        let job = Task {
            _ = await previous?.value
            do {
                let bytes = try JSONEncoder().encode(snapshot)
                try await DM.storageSet("queue",String(decoding:bytes,as:UTF8.self))
                return true
            } catch { warning = "Could not save changes."; return false }
        }
        writer = job
        return job
    }
    func load() async {
        guard ready else { pending = true; return }
        let now = Date.now.timeIntervalSince1970
        guard !busy, data.reserve(now) else { return }
        busy = true
        let tags = data.tags
        defer { busy = false; save() }
        guard await save().value else { data.failed = true; return }
        do {
            let r = try await DM.http(query(tags,now))
            let bytes = Data(r.text.utf8)
            if let dict = try? JSONSerialization.jsonObject(with:bytes) as? [String:Any] {
                if let delay = dict["backoff"] as? Double { data.next = max(data.next,Date.now.timeIntervalSince1970 + delay) }
                if dict["quota_remaining"] as? Int == 0 || dict["error_name"] as? String == "throttle_violation" {
                    data.next = max(data.next,(floor(now/86400)+1)*86400)
                }
            }
            guard r.status == 200, !r.truncated else { throw URLError(.badServerResponse) }
            let page = try JSONDecoder().decode(ResponsePage.self,from:bytes)
            guard tags == data.tags else { return }
            data.items = page.items.filter { $0.answer_count == 0 }
            data.updated = now
            data.failed = false
        } catch { if tags == data.tags { data.failed = true } }
    }
}
