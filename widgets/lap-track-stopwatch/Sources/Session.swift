import Foundation
import Combine
import DockMagicKit

// Store cumulative crossing times in hundredths so displayed splits add up.
struct Session: Codable, Equatable {
    var bank = 0.0
    var start: Double?
    var marks: [Int] = []
    var running: Bool { start != nil }
    func elapsed(_ now: Double) -> Double {
        bank + max(0, now - (start ?? now))
    }
    func ticks(_ now: Double) -> Int { Int((elapsed(now)*100 + 0.000001).rounded(.down)) }
    mutating func toggle(_ now: Double) {
        bank = elapsed(now)
        start = running ? nil : now
    }
    mutating func lap(_ now: Double) {
        let t = ticks(now)
        if running && t > (marks.last ?? 0) && marks.count < 20000 { marks.append(t) }
    }
    var splits: [Int] { zip(marks, [0]+marks).map { $0 - $1 } }
    var mean: Int { Int((Double(marks.last ?? 0)/Double(max(1,marks.count))).rounded()) }
    func saved(_ now: Double) throws -> String {
        var copy = self
        copy.bank = elapsed(now)
        copy.start = nil
        return String(decoding: try JSONEncoder().encode(copy), as: UTF8.self)
    }
    static func parse(_ value: String) throws -> Session {
        let s = try JSONDecoder().decode(Session.self, from: Data(value.utf8))
        guard !s.running, (0...1e10).contains(s.bank), s.marks.count <= 20000,
              (s.marks.last ?? 0) <= s.ticks(0),
              zip([0]+s.marks,s.marks).allSatisfy({ $0 < $1 }) else { throw CocoaError(.coderReadCorrupt) }
        return s
    }
    var report: String {
        let times = splits, best = times.min(), worst = times.max(), avg = mean
        var lines = ["Lap Track   •   Average " + clockText(avg), "Lap\tTime\tvs average\tTotal"]
        for (i,t) in times.enumerated() {
            let rank = best == worst ? "" : t == best ? " Fastest" : t == worst ? " Slowest" : ""
            lines.append("\(i+1)\t\(clockText(t))\t\(delta(t-avg))\t\(clockText(marks[i]))" + rank)
        }
        return lines.joined(separator:"\n")
    }
}

func clockText(_ t: Int, precise: Bool = true) -> String {
    let seconds = t/100
    let hours = seconds >= 3600 ? "\(seconds/3600):" : ""
    return hours + String(format:"%02d:%02d",seconds/60%60,seconds%60)
        + (precise ? String(format:".%02d",t%100) : "")
}
func delta(_ t: Int) -> String {
    let sign = t < 0 ? "−" : t > 0 ? "+" : "±"
    return sign + (abs(t) >= 6000 ? clockText(abs(t)) : String(format:"%d.%02d s",abs(t)/100,abs(t)%100))
}

final class Watch: ObservableObject {
    static let shared = Watch()
    @Published var session = Session()
    @Published var ready = false
    @Published var error = false
    private var loading = false
    private var action: AnyCancellable?
    private var write: Task<Void,Never>?
    private let key = "lap-track.session"
    private init() {
        action = DM.tileActions.filter { $0.widget == "lap-track" && $0.action == "toggle" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.change(.toggle) }
    }
    @MainActor func load() async {
        guard !ready && !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) { session = try Session.parse(raw) }
            ready = true
            error = false
        } catch { self.error = true }
    }
    enum Command { case toggle, lap, reset }
    func change(_ command: Command) {
        guard ready || command == .reset else { return }
        let now = uptime()
        switch command {
        case .toggle: session.toggle(now)
        case .lap: session.lap(now)
        case .reset: session = Session(); ready = true
        }
        save()
    }
    private var lastSave = -100.0
    func checkpoint() {
        if session.running && uptime()-lastSave >= 9 { save() }
    }
    func save() {
        lastSave = uptime()
        let previous = write, snapshot = session, time = lastSave
        write = Task { @MainActor in
            await previous?.value
            do {
                try await DM.storageSet(key, snapshot.saved(time))
                error = false
            } catch { self.error = true }
        }
    }
    func face(_ preview: Bool, _ empty: Bool, _ example: String?) -> Session {
        guard preview else { return session }
        if empty { return Session() }
        return Session(bank: 166.48, start: example == "Stopped" ? nil : 0,
                       marks:[3182,6144,9650,12878,15895])
    }
}
func uptime() -> Double { ProcessInfo.processInfo.systemUptime }
