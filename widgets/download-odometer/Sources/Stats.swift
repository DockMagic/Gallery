import Foundation
import Combine
import DockMagicKit

enum Registry: String, Codable, CaseIterable {
    case js = "npm", py = "PyPI"
    func normalize(_ input: String) -> String? {
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let pattern = self == .py ? "^[a-z0-9]([a-z0-9._-]*[a-z0-9])?$" : "^(@[a-z0-9~-][a-z0-9._~-]*/)?[a-z0-9~-][a-z0-9._~-]*$"
        guard s.count <= 214, s.range(of: pattern, options: .regularExpression) != nil else { return nil }
        return self == .py ? s.replacingOccurrences(of: "[_.-]+", with: "-", options: .regularExpression) : s
    }
    func url(_ name: String) -> String {
        self == .py ? "https://pypistats.org/api/packages/\(name)/overall?mirrors=false" :
        "https://api.npmjs.org/downloads/range/last-month/" + name.replacingOccurrences(of: "/", with: "%2F")
    }
}

struct Report: Codable {
    var end: String
    var days: [Int]
    var week: Int { days.suffix(7).reduce(0,+) }
    var previous: Int { days.dropLast(7).suffix(7).reduce(0,+) }
    var change: String {
        if previous == 0 { return week == 0 ? "0%" : "Up from zero" }
        let percent = Double(week - previous) * 100 / Double(previous)
        if percent == 0 { return "0%" }
        return (percent > 0 ? "+" : "−") + (abs(percent) < 0.1 ? "<0.1%" : String(format:"%.1f%%",abs(percent)))
    }
    static func formatter() -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT:0)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }
    func labels() -> [String] {
        let f = Self.formatter()
        guard let date = f.date(from:end) else { return [] }
        f.dateFormat = "MMM d"
        return days.indices.map { f.string(from:date.addingTimeInterval(Double($0-days.count+1)*86400)) }
    }
    struct Response: Decodable {
        struct Day: Decodable {
            let date, day, category: String?
            let downloads: Int
        }
        let downloads, data: [Day]?
    }
    static func parse(_ data: Data, _ source: Registry, now: Date = Date()) throws -> Report {
        let body = try JSONDecoder().decode(Response.self,from:data)
        let rows = source == .py ? body.data?.filter { $0.category == "without_mirrors" } : body.downloads
        let f = formatter()
        var counts = [String:Int]()
        for row in rows ?? [] {
            guard let key = row.day ?? row.date, let date = f.date(from:key), f.string(from:date) == key,
                  (0...999_999_999_999).contains(row.downloads), counts[key] == nil else { throw Failure.invalid }
            if key < f.string(from:now) { counts[key] = row.downloads }
        }
        guard let end = counts.keys.max(), let date = f.date(from:end) else { throw Failure.invalid }
        let days = (-29...0).map { counts[f.string(from:date.addingTimeInterval(Double($0)*86400))] ?? 0 }
        return Report(end:end,days:days)
    }
    enum Failure: Error { case invalid }
}

let goals = [10,100,1000,10000,100000,1000000,10000000,100000000,1000000000]
struct PackageMeter: Codable, Identifiable {
    var id = UUID()
    let source: Registry
    let name: String
    var report: Report?
    var record = 0
    var error: String?
    mutating func update(_ next: Report) {
        report = next
        for i in 7...next.days.count {
            record = max(record,next.days[(i-7)..<i].reduce(0,+))
        }
        error = nil
    }
}
struct Garage: Codable {
    var source = Registry.js
    var draft = ""
    var meters = [PackageMeter]()
    var total: Int { meters.compactMap { $0.report?.week }.reduce(0,+) }
    var problem: String? {
        guard let name = source.normalize(draft) else { return "Check the package name" }
        if meters.contains(where: { $0.source == source && $0.name == name }) { return "Already added" }
        return meters.count >= 30 ? "30 packages maximum" : nil
    }
    static var sample: Garage {
        var g = Garage()
        for (source,name,scale) in [(Registry.js,"orbit-tools",16),(Registry.py,"tiny-stream",5)] {
            var m = PackageMeter(source:source,name:name)
            var days = [23,18,25,32,29,12,10,29,32,27,36,33,16,17,36,39,35,44,40,19,18,41,34,49,50,57,46,24,21,61]
            if source == .py { days.reverse() }
            m.update(Report(end:"2026-12-21",days:days.map { $0 * scale + 3 }))
            g.meters.append(m)
        }
        return g
    }
}

@MainActor final class Dashboard: ObservableObject {
    static let shared = Dashboard()
    @Published var garage = Garage() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var busy = Set<UUID>()
    @Published var storageError = false
    private var starting = false
    private var writing = false
    private var dirty = false
    private let key = "odometer.v1"
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(garage)
                    try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                    storageError = false
                } catch { storageError = true }
            }
            writing = false
        }
    }
    func load() async {
        guard !starting else { return }
        starting = true
        do {
            if let s = try await DM.storageGet(key) {
                garage = try JSONDecoder().decode(Garage.self,from:Data(s.utf8))
            }
            storageError = false
            ready = true
        } catch { starting = false; storageError = true }
    }
    func add() {
        guard ready, garage.problem == nil, let name = garage.source.normalize(garage.draft) else { return }
        let m = PackageMeter(source:garage.source,name:name)
        garage.meters.insert(m,at:0)
        garage.draft = ""
        Task { await fetch(m) }
    }
    func refresh() async {
        await load()
        for m in garage.meters { await fetch(m) }
    }
    func fetch(_ m: PackageMeter) async {
        guard garage.meters.contains(where:{$0.id == m.id}), busy.insert(m.id).inserted else { return }
        defer { busy.remove(m.id) }
        var result = m
        do {
            let r = try await DM.http(m.source.url(m.name))
            if r.status == 404 { result.error = "Package not found" }
            else if r.status == 429 { result.error = "Service busy" }
            else if r.status == 200 { result.update(try Report.parse(Data(r.text.utf8),m.source)) }
            else { result.error = "Service unavailable" }
        } catch DMError.permissionDenied { result.error = "Network access needed" }
          catch DMError.offline { result.error = "Offline" }
          catch { result.error = "Data unavailable" }
        guard let i = garage.meters.firstIndex(where:{$0.id == m.id}) else { return }
        garage.meters[i] = result
        if result.error != nil && result.error != "Package not found" { DM.retryRefresh("download-odometer") }
    }
}
