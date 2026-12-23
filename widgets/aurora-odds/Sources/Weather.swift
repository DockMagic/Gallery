import Foundation
import DockMagicKit
import Combine

struct Reading: Codable, Equatable {
    let date: Date
    let kp: Double
    var edge: Double { 66 - 2 * kp }
    func verdict(_ latitude: Double) -> String {
        let margin = abs(latitude) - edge
        if margin < -4 { return "Unlikely" }
        return margin >= 0 && kp >= 3 && abs(latitude) <= 75 ? "Go outside" : "Possible"
    }
    func fresh(_ now: Date) -> Bool { (0...1800).contains(now.timeIntervalSince(date)) }
    var value: String { String(format: "%.1f", kp) }

    static func parse(_ data: Data, forecast: Bool = false) -> [Reading] {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String:Any]] else { return [] }
        let fmt = ISO8601DateFormatter()
        var points = [Date:Double]()
        for row in rows {
            if forecast && !["predicted","estimated","forecast"].contains(row["observed"] as? String ?? "") { continue }
            guard let tag = row["time_tag"] as? String,
                  let raw = row["estimated_kp"] ?? row["Kp"] ?? row["kp"],
                  let k = Double(String(describing: raw)), (0...9).contains(k) else { continue }
            let iso = tag.replacingOccurrences(of:" ", with:"T").components(separatedBy:".")[0]
            if let date = fmt.date(from: iso.hasSuffix("Z") ? iso : iso+"Z") { points[date] = k }
        }
        return points.keys.sorted().map { Reading(date:$0,kp:points[$0]!) }
    }
}

struct SkyState: Codable, Equatable {
    var current: Reading?
    var history = [Reading]()
    var forecast = [Reading]()
    var updated: Date?
    var latitude = 60.0
    var threshold = 5
    var alerts = true
    var blocked = false
    mutating func accept(_ point: Reading, at now: Date) -> Bool {
        guard point.fresh(now), point.date > (current?.date ?? .distantPast) else { return false }
        defer { current = point }
        guard let previous = current else { return false }
        return alerts && previous.kp < Double(threshold) && point.kp >= Double(threshold)
    }
    var encoded: String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(), as:UTF8.self) }
    static func restore(_ text: String) -> Self {
        guard let state = try? JSONDecoder().decode(Self.self,from:Data(text.utf8)),
              (0...90).contains(state.latitude), (1...9).contains(state.threshold) else { return Self() }
        return state
    }
    static func slot(_ now: Date) -> Date { Date(timeIntervalSince1970:floor(now.timeIntervalSince1970/10800)*10800) }
    func bars(_ now: Date, future: Bool) -> [Reading?] {
        let start = Self.slot(now)
        let rows = future ? forecast : history
        var count = 24
        if future, let last = rows.last, last.date >= start {
            count = min(24, Int(last.date.timeIntervalSince(start)/10800)+1)
        }
        return (0..<count).map { i in
            let time = start.addingTimeInterval(Double(future ? i : i-24)*10800)
            return rows.first { $0.date == time }
        }
    }
    static func demo(_ now: Date) -> Self {
        let base = slot(now)
        func series(_ values:[Double], _ offset:Int) -> [Reading] {
            values.enumerated().map { Reading(date:base.addingTimeInterval(Double($0.offset+offset)*10800),kp:$0.element) }
        }
        return Self(current:Reading(date:now.addingTimeInterval(-180),kp:5.3),
                    history:series([2,2.3,3,2,1,1.3,2,3,4,4.3,3,2,2,1,2,3,2,3,4,3,4,5,6,5],-24),
                    forecast:series([5,6,6.3,5,4,4,3,3,2,3,4,4,3,2,2,1,2,3],0),updated:now)
    }
}

@MainActor final class SkyModel: ObservableObject {
    static let shared = SkyModel()
    @Published var state = SkyState()
    @Published var loading = false
    @Published var error = ""
    @Published var ready = false
    private var saving = false
    private let key = "aurora-v1"
    func save() async {
        guard ready, !saving else { return }
        saving = true
        defer { saving = false }
        while true {
            let copy = state.encoded
            do { try await DM.storageSet(key,copy) }
            catch { self.error = "Couldn’t save settings"; return }
            if state.encoded == copy { return }
        }
    }
    func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        if !ready {
            state = SkyState.restore((try? await DM.storageGet(key)) ?? "")
            ready = true
        }
        var failure = ""
        let paths = ["json/planetary_k_index_1m","products/noaa-planetary-k-index","products/noaa-planetary-k-index-forecast"]
        for (i,path) in paths.enumerated() {
            do {
                let response = try await DM.http("https://services.swpc.noaa.gov/"+path+".json")
                guard response.status == 200 else { throw URLError(.badServerResponse) }
                let rows = Reading.parse(response.body,forecast:i==2)
                guard let end = rows.last else { throw URLError(.cannotParseResponse) }
                if i == 0 {
                    guard let point = rows.last(where:{$0.fresh(Date())}) else { throw URLError(.badServerResponse) }
                    if state.accept(point,at:Date()) {
                        do {
                            try await DM.notify(title:"Aurora Odds",body:"Kp rose to \(point.value). \(point.verdict(state.latitude)) at \(Int(state.latitude))° magnetic latitude.",sound:true)
                            state.blocked = false
                        } catch { state.blocked = true; state.alerts = false }
                    }
                } else if i == 1 {
                    guard end.date >= SkyState.slot(Date()).addingTimeInterval(-21600) else { throw URLError(.badServerResponse) }
                    state.history = rows
                } else {
                    guard end.date >= SkyState.slot(Date()) else { throw URLError(.badServerResponse) }
                    state.forecast = rows
                }
            } catch DMError.permissionDenied { failure = "Network permission needed"; break }
            catch { failure = "Incomplete update" }
        }
        error = failure
        if failure.isEmpty { state.updated = Date() } else { DM.retryRefresh("aurora-odds") }
        await save()
    }
}
