import Foundation
import Combine
import DockMagicKit

struct Strike: Codable, Equatable {
    var time: Date
    var seconds: Double
}

struct StormLog: Codable {
    var strikes: [Strike] = []
    var start: Date?
    var miles = false
    var version: Int? = 1
    var issue: String?
    static let timeout: TimeInterval = 180
    func remaining(at now: Date) -> TimeInterval {
        guard let start else { return 0 }
        let age = now.timeIntervalSince(start)
        return age >= 0 ? max(0,Self.timeout-age) : 0
    }
    mutating func expire(at now: Date) {
        guard start != nil, remaining(at:now) == 0 else { return }
        start = nil
    }
    static let limit = 4000
    static func valid(_ date: Date) -> Bool {
        abs(date.timeIntervalSince1970) < 253402300800
    }
    static func read(_ string: String?) -> StormLog? {
        guard let string else { return StormLog() }
        let data = Data(string.utf8)
        struct Legacy: Decodable { let strikes: [Strike]; let version:Int?; let miles:Bool?; let start:Date? }
        guard let old = try? JSONDecoder().decode(Legacy.self, from:data),
              var log = (try? JSONDecoder().decode(StormLog.self, from:data)) ?? (old.version == nil ? Self(strikes:old.strikes,start:old.start,miles:old.miles ?? false) : nil),
              (log.version ?? 0) <= 1, log.strikes.count <= limit,
              log.strikes.allSatisfy({ valid($0.time) && (0...Self.timeout).contains($0.seconds) }),
              log.start.map(valid) ?? true else { return nil }
        log.strikes.sort { $0.time < $1.time }
        return log
    }
    func encoded() -> String? {
        guard let data = try? JSONEncoder().encode(self), data.count < 500000 else { return nil }
        return String(data: data, encoding: .utf8)
    }
    mutating func tap(_ now: Date) {
        guard Self.valid(now) else { issue = "Check clock"; return }
        issue = nil
        guard let start else { self.start = now; return }
        self.start = nil
        let seconds = now.timeIntervalSince(start)
        guard (0...Self.timeout).contains(seconds) else { issue = "Retry flash"; return }
        if let last = strikes.last, now < last.time { issue = "Check clock"; return }
        strikes.append(Strike(time: now, seconds: seconds))
        if strikes.count > Self.limit { strikes.removeFirst() }
    }
    var session: ArraySlice<Strike> {
        var index = strikes.count
        while index > 0 {
            if index < strikes.count && strikes[index].time.timeIntervalSince(strikes[index-1].time) >= 1800 { break }
            index -= 1
        }
        return strikes[index...]
    }
    var unit: String { miles ? "mi" : "km" }
    func distance(_ strike: Strike) -> Double { strike.seconds / (miles ? 5 : 3) }
    func number(_ strike: Strike) -> String {
        let value = distance(strike)
        if value < 0.05 { return "<0.1" }
        return value.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...1)))
    }
    var value: String { strikes.last.map(number) ?? "Flash" }
    var trend: String {
        guard strikes.count >= 2, let last = strikes.last else { return "" }
        let prior = strikes[strikes.count-2]
        guard last.time.timeIntervalSince(prior.time) < 1800 else { return "" }
        if number(last) == number(prior) { return "→ Same" }
        return last.seconds < prior.seconds ? "↓ Closer" : "↑ Away"
    }
    static func sample(_ state: PreviewState?, _ example: String?) -> Self {
        switch state {
        case .empty: return Self()
        case .failed: return Self(issue:"Log error")
        case .loading: return Self(issue:"Loading")
        default: break
        }
        var log = Self()
        for (i,s) in [24.0,19,21,14,17,10,7.2].enumerated() {
            log.strikes.append(Strike(time:Date(timeIntervalSince1970:1700000000 + Double(i*i+20*i)),seconds:s))
        }
        if example == "Waiting for thunder" { log.start = Date() }
        if example == "Miles away" {
            log.miles = true
            log.strikes.append(Strike(time:Date(timeIntervalSince1970:1700000210),seconds:67))
        }
        return log
    }
}

@MainActor final class Recorder: ObservableObject {
    static let shared = Recorder()
    @Published private(set) var log: StormLog
    private let key = "flash-count"
    private var writer: Task<Void,Never>?
    private var expiry: Task<Void,Never>?
    private func scheduleExpiry() {
        expiry?.cancel()
        guard let start = log.start else { expiry = nil; return }
        expiry = Task {
            while !Task.isCancelled, log.start == start {
                let now = Date()
                let delay = log.remaining(at:now)
                if delay == 0 {
                    change { $0.expire(at:now) }
                    return
                }
                do { try await Task.sleep(for:.seconds(delay)) } catch { return }
            }
        }
    }
    private var revision = 0
    init() {
        log = StormLog(issue:"Loading")
        load()
    }
    func load() {
        log.issue = "Loading"
        Task {
            do {
                let raw = try await DM.storageGet(key)
                log = StormLog.read(raw) ?? StormLog(issue:"Log error")
                scheduleExpiry()
            } catch { log.issue = "Log error" }
        }
    }
    func change(_ edit: (inout StormLog)->Void) {
        if log.issue == "Loading" { return }
        if log.issue == "Log error" { load(); return }
        if log.issue == "Save error" { log.issue = nil }
        let priorStart = log.start
        edit(&log)
        if priorStart != log.start { scheduleExpiry() }
        guard let string = log.encoded() else { log.issue = "Save error"; return }
        revision &+= 1
        let current = revision
        let previous = writer
        writer = Task {
            await previous?.value
            do { try await DM.storageSet(key,string) }
            catch { if current == revision { log.issue = "Save error" } }
        }
    }
}
