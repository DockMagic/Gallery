import Foundation
import Combine
import DockMagicKit

struct Reading: Codable, Equatable {
    let t: Int
    let level: Int
    let plug: Bool
    var gap = false
    var date: Date { Date(timeIntervalSince1970: Double(t)) }
    func follows(_ prior: Self) -> Bool {
        !gap && t > prior.t && t - prior.t <= 190
    }

    static func parse(_ value: Double?, _ power: Bool?, at time: Int, gap: Bool = false) -> Self? {
        guard let value, (0...100).contains(value), let power else { return nil }
        return Reading(t: time, level: Int(value.rounded()), plug: power, gap: gap)
    }
}

struct Session: Equatable {
    let start: Reading
    var end: Reading
    var duration: Int { end.t - start.t }
}

enum Diary {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }

    static func week(_ now: Date, calendar: Calendar = calendar) -> [DateInterval] {
        let today = calendar.startOfDay(for: now)
        return (-6...0).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return calendar.dateInterval(of: .day, for: day)
        }
    }

    static func days(_ points: [Reading], week: [DateInterval]) -> [[Reading]] {
        var result = [[Reading]](repeating: [], count: week.count)
        var index = 0
        var previous: Reading?
        for p in points {
            while index < week.count && p.date >= week[index].end {
                // Split a continuous observation exactly at local midnight.
                if let last = previous, p.follows(last), last.date < week[index].end {
                    let edge = Reading(t: Int(week[index].end.timeIntervalSince1970), level: last.level, plug: last.plug)
                    result[index].append(edge)
                    if index + 1 < week.count && edge.t < p.t { result[index + 1].append(edge) }
                }
                index += 1
            }
            guard index < week.count else { break }
            if p.date >= week[index].start { result[index].append(p) }
            previous = p
        }
        return result
    }

    static func sessions(_ readings: [Reading]) -> [Session] {
        var rows = [Session]()
        var previous: Reading?
        for p in readings {
            if p.plug {
                if let previous, previous.plug, p.follows(previous) {
                    rows[rows.count - 1].end = p
                } else {
                    rows.append(Session(start: p, end: p))
                }
            }
            previous = p
        }
        return rows.reversed()
    }

    static func fullSeconds(_ points: [Reading]) -> Int {
        guard let last = points.last, last.plug, last.level == 100 else { return 0 }
        var start = last
        for p in points.dropLast().reversed() {
            guard start.follows(p), p.plug, p.level == 100 else { break }
            start = p
        }
        return last.t - start.t
    }

    // Least squares over actual elapsed minutes, stopping at a gap or a power change.
    static func estimate(_ points: [Reading]) -> Int? {
        guard let last = points.last else { return nil }
        let remaining = last.plug ? 100 - last.level : last.level
        guard remaining > 0 else { return nil }
        var first = last
        var count = 1.0, x = 0.0, y = 0.0, xx = 0.0, xy = 0.0
        for p in points.dropLast().reversed() {
            guard p.plug == last.plug, first.follows(p), last.t - p.t <= 1800 else { break }
            let minutes = Double(last.t - p.t) / 60
            let change = Double((last.level - p.level) * (last.plug ? 1 : -1))
            count += 1
            x += minutes
            y += change
            xx += minutes * minutes
            xy += minutes * change
            first = p
        }
        guard last.t - first.t >= 360, (last.level - first.level) * (last.plug ? 1 : -1) >= 2 else { return nil }
        let slope = (count * xy - x * y) / (count * xx - x * x)
        guard slope > 0 else { return nil }
        let minutes = Double(remaining) / slope
        guard minutes <= 1440 else { return nil }
        return max(1, Int(minutes.rounded()))
    }

    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        let tail = minutes % 60
        return "\(minutes / 60)h" + (tail == 0 ? "" : " \(tail)m")
    }

    static func encode(_ points: [Reading]) throws -> String {
        String(decoding: try JSONEncoder().encode(points), as: UTF8.self)
    }
    static func decode(_ value: String?, now: Int) throws -> [Reading] {
        guard let value else { return [] }
        let saved = try JSONDecoder().decode([Reading].self, from: Data(value.utf8))
        let cutoff = Int(week(Date(timeIntervalSince1970: Double(now)))[0].start.timeIntervalSince1970)
        var last = 0
        return saved.filter { p in
            guard p.t > last, p.t <= now, p.t >= cutoff, (0...100).contains(p.level) else { return false }
            last = p.t
            return true
        }
    }

    static func record(_ p: Reading, in points: inout [Reading]) {
        let cutoff = Int(week(p.date)[0].start.timeIntervalSince1970)
        points.removeAll { $0.t < cutoff || $0.t >= p.t }
        if let last = points.last, p.t - last.t < 90, !p.gap, p.plug == last.plug, p.level == last.level { return }
        points.append(p)
        if points.count > 8000 { points.removeFirst(points.count - 8000) }
    }
}

enum Condition: Equatable {
    case starting, ready, missing, denied, failed, storage, unsaved, old
    var tile: String {
        switch self {
        case .starting: return "Starting"
        case .denied: return "Access off"
        case .storage: return "Read error"
        case .missing: return "No battery"
        default: return "No data"
        }
    }
    var explanation: String {
        switch self {
        case .starting: return "Checking the battery and opening your diary."
        case .missing: return "No battery reading available. A built-in battery is needed."
        case .denied: return "Allow system metrics to record battery levels."
        case .failed: return "Battery check failed. The next check will try again."
        case .storage: return "Couldn’t open saved readings. Your diary is unchanged."
        case .unsaved: return "Couldn’t save this reading. Will retry on the next check."
        case .old: return "Waiting for a fresh reading."
        case .ready: return "Readings appear while the Dock is visible."
        }
    }
    var current: Bool { self == .ready || self == .unsaved }
}

final class DiaryModel: ObservableObject {
    static let shared = DiaryModel()
    @Published private(set) var readings = [Reading]()
    @Published private(set) var state = Condition.starting
    @Published var day = Date()
    private var restored = false
    private var busy = false
    private var interrupted = false
    private var hidden = false
    private var bag = Set<AnyCancellable>()
    private let key = "readings-v1"

    private init() {
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.day = Date() }.store(in: &bag)
    }

    func pause() {
        hidden = true
        interrupted = true
        if state.current { state = .old }
    }

    func resume() {
        hidden = false
        day = Date()
        if state == .old, let last = readings.last, day.timeIntervalSince(last.date) < 120 {
            state = .ready
        }
    }

    @MainActor func check() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        day = Date()
        if !restored {
            do {
                readings = try Diary.decode(try await DM.storageGet(key), now: Int(day.timeIntervalSince1970))
                restored = true
            } catch {
                state = .storage
                DM.retryRefresh("charge-diary")
                return
            }
        }
        do {
            let m = try await DM.systemMetrics()
            guard !Task.isCancelled, !hidden else { return }
            guard let next = Reading.parse(m.batteryPercent, m.isPluggedIn, at: Int(Date().timeIntervalSince1970), gap: interrupted) else {
                interrupted = true
                state = .missing
                return
            }
            interrupted = false
            var updated = readings
            Diary.record(next, in: &updated)
            readings = updated
            state = .ready
            do { try await DM.storageSet(key, Diary.encode(updated)) }
            catch { state = .unsaved }
        } catch DMError.permissionDenied {
            interrupted = true
            state = .denied
        } catch {
            interrupted = true
            state = .failed
            DM.retryRefresh("charge-diary")
        }
    }
}
