import Foundation
import Combine
import DockMagicKit

enum Sand: String, Codable, CaseIterable {
    case honey = "Honey", rose = "Terracotta", jade = "Jade", tide = "Lagoon", dusk = "Amethyst"
}

struct HourglassState: Codable, Equatable {
    enum Phase: String, Codable { case ready, running, paused, done }
    var minutes = 15
    var sand = Sand.honey
    var alerts = true
    var phase = Phase.ready
    var deadline: Date?
    var held: Double = 0

    var duration: Double { Double(minutes) * 60 }
    var adjustable: Bool { phase == .ready || phase == .done }

    func left(_ date: Date) -> Double {
        switch phase {
        case .ready: return duration
        case .done: return 0
        case .paused: return held
        case .running: return min(duration, max(0, deadline?.timeIntervalSince(date) ?? 0))
        }
    }

    func upper(_ date: Date) -> Double {
        phase == .ready ? 0 : left(date) / duration
    }

    func readout(_ date: Date) -> String {
        let s = Int(ceil(left(date)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    func tileMinutes(_ date: Date) -> Int { Int(ceil(left(date) / 60)) }

    mutating func reset() {
        phase = .ready
        deadline = nil
        held = 0
    }

    mutating func select(_ value: Int) {
        guard adjustable else { return }
        reset()
        minutes = min(60, max(1, value))
    }

    mutating func settle(_ date: Date) {
        if let deadline, date.timeIntervalSince(deadline) >= 1 {
            self.deadline = nil
            phase = .done
        }
    }

    mutating func toggle(_ date: Date) {
        let amount = left(date)
        if phase == .running && amount > 0 {
            held = amount
            phase = .paused
            deadline = nil
        } else {
            deadline = date.addingTimeInterval(phase == .paused ? amount : duration)
            phase = .running
            held = 0
        }
    }

    mutating func reverse(_ date: Date) {
        let amount = duration - left(date)
        guard !adjustable, amount > 0 else { return }
        deadline = date.addingTimeInterval(amount)
        phase = .running
        held = 0
    }

    func alertTime(at date: Date) -> Date? {
        guard alerts, phase == .running, let deadline, deadline > date else { return nil }
        return deadline
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func decode(_ text: String?) -> Self {
        guard let text, let s = try? JSONDecoder().decode(Self.self, from: Data(text.utf8)),
              (1...60).contains(s.minutes),
              (s.phase == .running) == (s.deadline != nil),
              s.phase == .paused ? (s.held > 0 && s.held <= s.duration) : s.held == 0
        else { return Self() }
        return s
    }

    static let sampleDate = Date(timeIntervalSinceReferenceDate: 800000000)
    static func sample(_ example: String?) -> Self {
        switch example {
        case "Ready": return Self(minutes: 60)
        case "Paused": return Self(sand: .jade, phase: .paused, held: 215)
        case "Finished": return Self(minutes: 1, sand: .rose, phase: .done)
        default: return Self(phase: .running, deadline: sampleDate.addingTimeInterval(718))
        }
    }
}

enum Dial {
    static func degrees(_ minutes: Int) -> Double { -135 + Double(minutes - 1) * 270 / 59 }
    static func minutes(x: Double, y: Double, previous: Int) -> Int {
        guard x.isFinite, y.isFinite, hypot(x,y) > 0 else { return previous }
        let a = atan2(x, -y) * 180 / .pi
        if abs(a) > 145 { return previous < 31 ? 1 : 60 }
        return max(1, min(60, Int(((a + 135) * 59 / 270).rounded()) + 1))
    }
}

final class HourglassModel: ObservableObject {
    static let shared = HourglassModel()
    @Published private(set) var state = HourglassState()
    private(set) var turnStarted: Date?
    @Published private(set) var loaded = false
    @Published private(set) var loadError = false
    @Published private(set) var saveError = false
    @Published private(set) var alertError = false
    private var loading = false
    private var saving = false
    private var pending: HourglassState?
    private var scheduled: Date?
    private let key = "real-hourglass.state"
    private let alertID = "real-hourglass.end"

    @MainActor func load() async {
        guard !loaded, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            var stored = HourglassState.decode(try await DM.storageGet(key))
            stored.settle(.now)
            state = stored
            loaded = true
            loadError = false
            if let end = stored.alertTime(at: .now) {
                // An alert from before a restart may still be waiting.
                scheduled = end
                persist(restoreAlert: true)
            }
        } catch { loadError = true }
    }

    @MainActor func turn(reverse: Bool) {
        guard loaded else { return }
        let now = Date.now
        if reverse || state.adjustable || state.left(now) == 0 { turnStarted = now }
        else { turnStarted = nil }
        update { value in
            if reverse { value.reverse(now) } else { value.toggle(now) }
        }
    }

    @MainActor func update(_ change: (inout HourglassState) -> Void) {
        guard loaded else { return }
        var next = state
        change(&next)
        guard next != state else { return }
        if next.phase != .running { turnStarted = nil }
        state = next
        persist()
    }

    // Serialize writes and collapse bursts of dial movements to the latest position.
    @MainActor private func persist(restoreAlert: Bool = false) {
        pending = state
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            var restoring = restoreAlert
            defer { saving = false }
            while let next = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, next.encoded())
                    saveError = false
                } catch { saveError = true }
                if pending != nil { continue }
                let now = Date.now
                let target = next.alertTime(at: now)
                if let end = scheduled, end <= now { scheduled = nil }
                if target == scheduled && !restoring { continue }
                restoring = false
                do {
                    if let target {
                        // A stable identifier replaces the previous alert on reversal.
                        try await DM.scheduleNotification(id: alertID, title: "Real Hourglass",
                            body: "Time’s up. The last grains are settling.", at: target)
                    } else if scheduled != nil {
                        try await DM.cancelNotification(id: alertID)
                    }
                    scheduled = target
                    alertError = false
                } catch {
                    alertError = true
                    if let old = scheduled, let target, old != target {
                        do {
                            try await DM.cancelNotification(id: alertID)
                            scheduled = nil
                        } catch { DM.log("Could not cancel the previous timer alert.") }
                    }
                }
            }
        }
    }
}
