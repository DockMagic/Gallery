import SwiftUI
import DockMagicKit

struct Pour: Codable, Identifiable {
    let number: Int
    let id: String
    let count: Int
    func command(_ apps: Bool) -> String { "brew install " + (apps ? "--cask " : "") + id }
    func fraction(_ maxCount: Int) -> Double { min(1, Double(count)/Double(max(1,maxCount))) }
    var short: String {
        let unit = count >= 999500 ? 1000000 : 1000
        if count < 1000 { return String(count) }
        let v = Double(count)/Double(unit)
        return v.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...(v < 10 ? 1 : 0)))) + (unit == 1000 ? "K" : "M")
    }
    func matches(_ query:String) -> Bool {
        let q = query.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        return q.isEmpty || id.contains(q)
    }
}
struct Chart: Codable {
    let rows:[Pour]
    let end:String
    let fetched:Date
    func fresh(_ now:Date) -> Bool { (0..<86400).contains(now.timeIntervalSince(fetched)) }
    static func parse(_ data:Data, apps:Bool) throws -> Chart {
        struct Feed:Decodable {
            struct Item:Decodable { let number:Int, formula:String?, cask:String?, count:String }
            let items:[Item], end_date:String
        }
        // The full history may exceed the HTTP limit. Close the array after rank 20.
        var s = String(decoding:data.prefix(20000),as:UTF8.self)
        if let cut = s.range(of:#",\s*\{\s*"number"\s*:\s*21\s*,"#,options:.regularExpression) {
            s = String(s[..<cut.lowerBound]) + "]}"
        }
        let feed = try JSONDecoder().decode(Feed.self,from:Data(s.utf8))
        var rows = [Pour]()
        for item in feed.items.prefix(20) {
            guard item.number == rows.count+1,
                  let id = apps ? item.cask : item.formula,
                  id.range(of:#"^([a-z0-9][a-z0-9._-]*/[a-z0-9][a-z0-9._-]*/)?[a-z0-9][a-z0-9@+._-]*\z"#,options:.regularExpression) != nil,
                  item.count.range(of:#"^([0-9]+|[0-9]{1,3}(,[0-9]{3})+)\z"#,options:.regularExpression) != nil,
                  let n = Int(item.count.replacingOccurrences(of:",",with:"")), n > 0,
                  !rows.contains(where:{$0.id == id}) else { throw URLError(.cannotParseResponse) }
            rows.append(Pour(number:item.number,id:id,count:n))
        }
        guard !rows.isEmpty else { throw URLError(.zeroByteResource) }
        return Chart(rows:rows,end:feed.end_date,fetched:Date())
    }
}
struct Notes:Codable {
    let desc:String?, homepage:String?
}
struct MenuState:Codable {
    var apps = false
    var days = 30
    var key:String { (apps ? "cask-install" : "install") + "/\(days)d" }
    var charts = [String:Chart]()
    var chart:Chart? { charts[key] }
    var notes = [String:Notes]()
}
@MainActor final class Tavern:ObservableObject {
    static let shared = Tavern()
    @Published var state = MenuState()
    @Published var busy = Set<String>()
    @Published var errors = Set<String>()
    private var started = false
    private let base = "https://formulae.brew.sh/api/"
    private var write:Task<Void,Never>?
    func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        let previous = write
        write = Task {
            await previous?.value
            try? await DM.storageSet("taproom",String(decoding:data,as:UTF8.self))
        }
    }
    func start() async {
        if !started {
            started = true
            if let json = try? await DM.storageGet("taproom"), let saved = try? JSONDecoder().decode(MenuState.self,from:Data(json.utf8)) { state = saved }
        }
        await load()
    }
    func choose(_ apps:Bool,_ days:Int) {
        state.apps = apps
        state.days = days
        save()
        Task { await load() }
    }
    func load() async {
        let key = state.key, apps = state.apps
        guard state.chart?.fresh(Date()) != true, busy.insert(key).inserted else { return }
        defer { busy.remove(key) }
        errors.remove(key)
        do {
            let response = try await DM.http(base+"analytics/"+key+".json")
            guard response.status == 200 else { throw URLError(.badServerResponse) }
            let chart = try Chart.parse(response.body,apps:apps)
            state.notes = state.notes.filter { !$0.key.hasPrefix(key+":") }
            state.charts[key] = chart
            save()
        } catch {
            errors.insert(key)
            if state.key == key { DM.retryRefresh("taproom-charts") }
        }
    }
    func detail(_ entry:Pour) async {
        let key = state.key, token = key+":"+entry.id
        let stamp = state.chart?.fetched
        guard state.notes[token] == nil, busy.insert(token).inserted else { return }
        defer { busy.remove(token) }
        errors.remove(token)
        let parts = entry.id.split(separator:"/")
        if parts.count == 3 {
            state.notes[token] = Notes(desc:"External tap · Package details unavailable. Tap repository below.",homepage:"https://github.com/\(parts[0])/homebrew-\(parts[1])")
            return
        }
        do {
            let r = try await DM.http(base+(state.apps ? "cask/" : "formula/")+entry.id+".json")
            guard r.status == 200 else { throw URLError(.badServerResponse) }
            let info = try JSONDecoder().decode(Notes.self,from:r.body)
            if state.charts[key]?.fetched == stamp { state.notes[token] = info; save() }
        } catch { errors.insert(token) }
    }
}
