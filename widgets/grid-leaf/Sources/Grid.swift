import Foundation
import Combine
import DockMagicKit

let regions = ["North Scotland","South Scotland","North West England","North East England","Yorkshire","North Wales & Merseyside","South Wales","West Midlands","East Midlands","East England","South West England","South England","London","South East England","England","Scotland","Wales","Great Britain"]

func stamp(_ date: Date, _ pattern: String = "HH:mm", utc: Bool = false) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_GB")
    f.timeZone = TimeZone(identifier: utc ? "UTC" : "Europe/London")
    f.dateFormat = pattern
    return f.string(from:date)
}
struct Fuel: Codable {
    let fuel: String
    let perc: Double
}
struct Slot: Codable {
    let start: Date
    let value: Int
    let band: String
    let mix: [Fuel]
}
struct Window {
    let start: Date
    let mean: Double
    var end: Date { start + 10800 }
    var label: String {
        let crosses = stamp(start,"dd") != stamp(end,"dd")
        let dst = stamp(start,"Z") != stamp(end,"Z")
        let time = dst ? "HH:mm z" : "HH:mm"
        return stamp(start,"EEE "+time)+" – "+stamp(end,(crosses ? "EEE " : "")+time)
    }
}
struct Grid: Codable {
    let region: Int
    let fetched: Date
    let slots: [Slot]
    func current(_ now: Date) -> Slot? {
        slots.first { $0.start <= now && $0.start + 1800 > now }
    }
    func day(_ now: Date) -> [Slot] {
        slots.filter { $0.start + 1800 > now && $0.start < now + 86400 }
    }
    func best(_ now: Date) -> Window? {
        let series = day(now)
        guard let first = series.first, first.start <= now,
              let last = series.last, last.start + 1800 >= now + 86400,
              zip(series,series.dropFirst()).allSatisfy({ $0.start + 1800 == $1.start }) else { return nil }
        // A rolling average can change slope only at interval boundaries.
        let candidates = [now] + series.map(\.start).filter { $0 > now && $0 < now + 75600 } + [now + 75600]
        return candidates.map { t in
            let total = series.reduce(0.0) { sum,s in
                let duration = min(t + 10800,s.start + 1800).timeIntervalSince(max(t,s.start))
                return sum + max(0,duration) * Double(s.value)
            }
            return Window(start:t,mean:total/10800)
        }.min { $0.mean < $1.mean }
    }
    struct Reply: Decodable {
        struct Area: Decodable {
            struct Row: Decodable {
                struct Reading: Decodable { let forecast:Int?; let index:String? }
                let from:String
                let to:String
                let intensity:Reading?
                let generationmix:[Fuel]?
            }
            let regionid:Int
            let data:[Row]
        }
        let data:Area
    }
    static func parse(_ bytes:Data, region:Int, now:Date) throws -> Grid {
        let area = try JSONDecoder().decode(Reply.self,from:bytes).data
        guard area.regionid == region else { throw URLError(.badServerResponse) }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mmX"
        let slots = area.data.compactMap { row -> Slot? in
            guard let d = f.date(from:row.from), f.date(from:row.to) == d + 1800,
                  let v = row.intensity?.forecast, (0...5000).contains(v) else { return nil }
            let mix = (row.generationmix ?? []).filter { (0...100).contains($0.perc) }
            return Slot(start:d,value:v,band:row.intensity?.index?.capitalized ?? "Unknown",mix:mix)
        }.sorted { $0.start < $1.start }
        let grid = Grid(region:region,fetched:now,slots:slots)
        guard grid.current(now) != nil else { throw URLError(.cannotParseResponse) }
        return grid
    }
    static let demo: Grid = {
        let base = Date(timeIntervalSince1970: 1780300800)
        let fuels = zip(["Wind","Gas","Nuclear","Solar","Imports","Biomass","Hydro","Other","Coal"],[38.2,19.6,14.5,12.3,8.7,4.2,1.6,0.9,0]).map { Fuel(fuel:$0,perc:$1) }
        let values = [84,92,115,139,152,161,154,144,127,112,105,88,74,59,48,38,34,37,42,51,64,77,113,126,151,158,167,181,178,163,141,128,119,121,130,119,98,95,89,75,71,76,81,101,112,136,149,153,161]
        return Grid(region:18,fetched:base,slots:values.enumerated().map { Slot(start:base+Double($0.offset)*1800,value:$0.element,band:"Low",mix:fuels) })
    }()
}
struct Saved: Codable {
    var region = 18
    var grid:Grid?
    var alarm:Date?
    var alarmRegion:Int?
    var encoded:String? { (try? JSONEncoder().encode(self)).map { String(decoding:$0,as:UTF8.self) } }
    static func read(_ text:String) -> Saved {
        guard let s = try? JSONDecoder().decode(Self.self,from:Data(text.utf8)),
              (1...18).contains(s.region), s.grid == nil || s.grid?.region == s.region else { return Saved() }
        return s
    }
}
@MainActor final class Garden: ObservableObject {
    static let shared = Garden()
    @Published var state = Saved()
    @Published var ready = false
    @Published var busy = false
    @Published var failure = ""
    @Published var notice = ""
    @Published var scheduling = false
    func save() async {
        guard let text = state.encoded else { return }
        do { try await DM.storageSet("garden",text) }
        catch { notice = "Couldn’t save settings" }
    }
    func load(_ region:Int? = nil) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if !ready {
            state = Saved.read((try? await DM.storageGet("garden")) ?? "")
            ready = true
        }
        if let region, region != state.region {
            state.region = region
            state.grid = nil
            await save()
        }
        failure = ""
        let time = stamp(Date(),"yyyy-MM-dd'T'HH:mm'Z'",utc:true)
        do {
            let response = try await DM.http("https://api.carbonintensity.org.uk/regional/intensity/\(time)/fw48h/regionid/\(state.region)")
            guard response.status == 200 else { throw URLError(.badServerResponse) }
            state.grid = try Grid.parse(response.body,region:state.region,now:Date())
            await save()
        } catch {
            failure = "Update failed"
            DM.retryRefresh("grid-leaf")
        }
    }
    func remind(_ date:Date?) async {
        guard !scheduling else { return }
        scheduling = true
        defer { scheduling = false }
        notice = ""
        do {
            if let date {
                let body = "Time to start the wash in "+regions[state.region-1]+"."
                if date <= Date() + 1 {
                    try await DM.notify(title:"Grid Leaf",body:body,sound:true)
                    notice = "Sent now"
                    return
                }
                let region = state.region
                try await DM.scheduleNotification(id:"wash",title:"Grid Leaf",body:body,at:date)
                state.alarmRegion = region
            } else {
                try await DM.cancelNotification(id:"wash")
                state.alarmRegion = nil
            }
            state.alarm = date
            await save()
        } catch { notice = "Reminders off · Check access" }
    }
}
