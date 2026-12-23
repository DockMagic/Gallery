import Foundation
import Combine
import DockMagicKit

enum Event: String, Codable, CaseIterable {
    case five = "5K", ten = "10K", half = "Half", full = "Full", custom = "Custom"
    var title: String {
        switch self {
        case .half: return "Half marathon"
        case .full: return "Marathon"
        case .custom: return "Custom race"
        default: return rawValue + " race"
        }
    }
    func km(_ input: String = "") -> Double? {
        switch self {
        case .five: return 5
        case .ten: return 10
        case .half: return 21.0975
        case .full: return 42.195
        case .custom:
            let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ",", with: ".")
            guard s.utf8.count <= 32, s.allSatisfy({ "0123456789.".contains($0) }),
                  (s.split(separator: ".", omittingEmptySubsequences: false).dropFirst().first?.count ?? 0) <= 4,
                  let d = Double(s), (0.1...1000).contains(d) else { return nil }
            return d
        }
    }
}

struct RaceDay: Codable, Equatable {
    let year: Int
    let month: Int
    let day: Int
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.locale = Locale(identifier: "en_US")
        return c
    }
    init(_ date: Date, calendar: Calendar = Self.calendar) {
        year = calendar.component(.year, from: date)
        month = calendar.component(.month, from: date)
        day = calendar.component(.day, from: date)
    }
    func date(in c: Calendar = Self.calendar) -> Date? {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day),
              let d = c.date(from: DateComponents(year: year, month: month, day: day)),
              Self(d, calendar: c) == self else { return nil }
        return d
    }
    func days(from now: Date, calendar c: Calendar = Self.calendar) -> Int? {
        guard let d = date(in: c) else { return nil }
        return c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: d)).day
    }
    var label: String { "\(Self.calendar.shortMonthSymbols[month-1]) \(day), \(year)" }
}

struct Leg: Identifiable {
    let id: Int
    let mark: String
    let duration: Int
    let elapsed: Int
    let last: Bool
}

struct Band {
    static let mile = 1.609344
    static let maxTime = 359999
    let distance: Double
    let total: Int
    let miles: Bool
    let bias: Int
    var unit: String { miles ? "mi" : "km" }
    var length: Double { distance / (miles ? Self.mile : 1) }
    var count: Int {
        let nearest = length.rounded()
        return Int(abs(nearest - length) < 1e-10 ? nearest : ceil(length))
    }
    // Keep the Dock metric. Compute the band pace before rounding to whole seconds.
    var kilometrePace: String { Self.clock(Int((Double(total) / distance).rounded())) }
    var pace: String { Self.clock(Int((Double(total) / length).rounded())) }
    var split: String { bias == 0 ? "Even" : bias < 0 ? "Negative" : "Positive" }
    var ratio: String { "\(50 - bias)% / \(50 + bias)%" }
    static func clock(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let tail = String(format: "%02d", s % 60)
        if s < 3600 { return "\(s/60):" + tail }
        return "\(s/3600):" + String(format: "%02d", s/60 % 60) + ":" + tail
    }
    static func number(_ value: Double) -> String {
        String(format: "%.4f", value).replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression)
    }
    static func predict(_ seconds: Int, from: Double, to: Double) -> Int? {
        guard (1...maxTime).contains(seconds), (0.1...1000).contains(from),
              (0.1...1000).contains(to) else { return nil }
        let t = (Double(seconds) * pow(to/from, 1.06)).rounded()
        guard t >= 1, t <= Double(maxTime) else { return nil }
        return Int(t)
    }
    // Integrate a linearly changing pace. The midpoint gets (50 - bias)% of the time.
    func elapsed(_ x: Double) -> Int {
        let f = min(1, max(0, x))
        let factor = f - 0.04 * Double(bias) * f * (1-f)
        return Int((Double(total) * factor).rounded())
    }
    func leg(_ n: Int) -> Leg {
        let time = elapsed(Double(n)/length)
        let end = n == count
        let mark = end ? Self.number(length) : "\(n)"
        let duplicate = end && n > 1 && mark == String(n - 1)
        return Leg(id: n, mark: duplicate ? "Finish" : mark,
                   duration: time - elapsed((Double(n)-1)/length), elapsed: time, last: end)
    }
    func export(day: RaceDay?) -> String {
        var lines = ["RACE SPLITS  |  \(Self.number(length)) \(unit)"]
        if let day { lines.append(day.label) }
        lines += ["Goal \(Self.clock(total))  ·  \(pace)/\(unit)", "\(split)  \(ratio)", "",
                  "\(unit.uppercased())        LEG       ELAPSED"]
        for i in 1...count {
            let row = leg(i)
            func column(_ text: String) -> String {
                text.padding(toLength: max(text.count, 10), withPad: " ", startingAt: 0)
            }
            lines.append(column(row.mark) + column(Self.clock(row.duration)) + Self.clock(row.elapsed))
        }
        lines.append("FINISH    \(Self.clock(total))")
        return lines.joined(separator: "\n") + "\n"
    }
}

struct Plan: Codable, Equatable {
    var event: Event = .half
    var custom = ""
    var goal: Int?
    var day: RaceDay?
    var miles = false
    var bias = 0
    var recent: Event = .ten
    var previousKM = ""
    var result: Int?
    var km: Double? { event.km(custom) }
    var previous: Double? { recent.km(previousKM) }
    var prediction: Int? {
        guard let result, let km, let previous else { return nil }
        return Band.predict(result, from: previous, to: km)
    }
    var band: Band? {
        guard let km, let goal, (1...Band.maxTime).contains(goal), (-10...10).contains(bias) else { return nil }
        return Band(distance: km, total: goal, miles: miles, bias: bias)
    }
    var valid: Bool {
        (goal.map { (1...Band.maxTime).contains($0) } ?? true) &&
        (result.map { (1...Band.maxTime).contains($0) } ?? true) &&
        (-10...10).contains(bias) && (day == nil || day?.date() != nil) &&
        custom.utf8.count <= 512 && previousKM.utf8.count <= 512
    }
    var movement: String { "\(km ?? 0)-\(goal ?? 0)-\(miles)-\(day?.label ?? "")" }
    static func example(_ name: String?, now: Date) -> Plan {
        let d = RaceDay.calendar.date(byAdding: .day, value: name == "Race day" ? 0 : 24, to: now) ?? now
        var p = Plan(goal: 6750, day: RaceDay(d), bias: -2, result: 3045)
        if name == "Miles" { p.event = .full; p.goal = 15300; p.miles = true; p.bias = 4 }
        if name == "Even" { p.event = .five; p.goal = 1500; p.bias = 0 }
        if name == "Invalid distance" {
            p.event = .custom
            p.recent = .custom
            p.custom = "12..4"
            p.previousKM = ""
            p.goal = nil
            p.day = nil
        }
        if name == "Custom" {
            p.event = .custom
            p.custom = "33.255"
            p.recent = .custom
            p.previousKM = "16.5"
            p.goal = 36660
            p.result = 16799
        }
        return p
    }
}

// Legacy records were bare plans. Fields added later take their empty defaults.
struct RaceArchive {
    enum Failure: Error { case invalid }
    private(set) var writable = false
    mutating func read(_ text: String?) throws -> Plan {
        writable = false
        var p = Plan()
        if let text {
            let data = Data(text.utf8)
            guard var fields = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  fields["event"] != nil || fields["goal"] != nil else { throw Failure.invalid }
            if let v = fields.removeValue(forKey: "version") {
                guard let n = v as? Int, (1...2).contains(n) else { throw Failure.invalid }
            }
            let known = ["event","custom","goal","day","miles","bias","recent","previousKM","result"]
            guard fields.keys.allSatisfy(known.contains),
                  let defaults = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as? [String: Any]
            else { throw Failure.invalid }
            fields.merge(defaults) { value, _ in value }
            p = try JSONDecoder().decode(Plan.self, from: JSONSerialization.data(withJSONObject: fields))
            guard p.valid else { throw Failure.invalid }
        }
        writable = true
        return p
    }
    func save(_ plan: Plan) throws -> String {
        guard writable, plan.valid,
              var fields = try JSONSerialization.jsonObject(with: JSONEncoder().encode(plan)) as? [String: Any]
        else { throw Failure.invalid }
        fields["version"] = 2
        return String(decoding: try JSONSerialization.data(withJSONObject: fields), as: UTF8.self)
    }
}

enum Phase { case loading, failed, ready }

@MainActor
final class RaceStore: ObservableObject {
    static let shared = RaceStore()
    @Published private(set) var plan = Plan()
    @Published private(set) var phase: Phase = .loading
    @Published private(set) var now = Date()
    @Published var saveError = false
    @Published var tooLong = false
    @Published var undo: Plan?
    private var archive = RaceArchive()
    private var saving = false
    private var bag = Set<AnyCancellable>()
    private let key = "race-splits.plan"
    private init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.now = Date() }.store(in: &bag)
        }
        Task { await load() }
    }
    func load() async {
        phase = .loading
        do {
            let raw = try await DM.storageGet(key)
            plan = try archive.read(raw)
            phase = .ready
        } catch { phase = .failed }
    }
    func edit(_ new: Plan, deleting: Bool = false) {
        guard phase == .ready, archive.writable else { return }
        tooLong = !new.valid
        guard new.valid, new != plan else { return }
        undo = deleting ? plan : nil
        plan = new
        persist()
    }
    func persist() {
        guard phase == .ready, !saving, archive.writable else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                var written: Plan
                repeat {
                    written = plan
                    try await DM.storageSet(key, archive.save(written))
                } while written != plan
                saveError = false
            } catch { saveError = true }
        }
    }
}

