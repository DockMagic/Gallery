import Foundation
import Combine
import DockMagicKit

enum Species: String, CaseIterable, Codable {
    case cosmos = "Cosmos", mint = "Mint", lavender = "Lavender"
}

struct Specimen: Codable, Equatable {
    let plant: Species
    let ended: Date
    let seconds: Double
    let mature: Bool
}

enum Phase: String, Codable {
    case ready, growing, paused, grown, resting
    var timed: Bool { self == .growing || self == .resting }
    var focusing: Bool { self == .growing || self == .paused }
}

enum Action {
    case choose(Species), length(Int), start, pause, resume, abandon, rest, skip, alerts, tick
}

struct Garden: Codable, Equatable {
    var plant = Species.cosmos
    var minutes = 25
    var phase = Phase.ready
    var alerts = true
    var shelf: [Specimen] = []
    var end: Date?
    var checkpoint: Date?
    var banked = 0.0

    var duration: Double { phase == .resting ? 300 : Double(minutes * 60) }

    func remaining(_ now: Date) -> Double {
        if phase == .grown { return 0 }
        let left = end?.timeIntervalSince(now) ?? (duration - banked)
        return min(duration - banked, max(0, left))
    }

    func clock(_ now: Date) -> String {
        let s = Int(remaining(now).rounded(.up))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    func progress(_ now: Date) -> Double { 1 - remaining(now) / duration }

    static func week(_ now: Date, _ calendar: Calendar = .current) -> DateInterval {
        var cal = calendar
        cal.firstWeekday = 2
        return cal.dateInterval(of: .weekOfYear, for: now)!
    }

    func jars(_ now: Date, _ calendar: Calendar = .current) -> [Specimen] {
        let week = Self.week(now, calendar)
        return shelf.filter { $0.ended >= week.start && $0.ended < week.end && $0.ended <= now }
    }

    static func time(_ seconds: Double) -> String {
        let m = Int(seconds / 60)
        if m == 0 { return seconds > 0 ? "<1m" : "0m" }
        if m < 60 { return "\(m)m" }
        return "\(m / 60)h" + (m % 60 == 0 ? "" : " \(m % 60)m")
    }

    private mutating func setPhase(_ value: Phase, _ now: Date, elapsed: Double = 0) {
        phase = value
        banked = elapsed
        checkpoint = value.timed ? now : nil
        end = value.timed ? now.addingTimeInterval(duration - elapsed) : nil
    }

    // Each checkpoint holds real elapsed seconds, independent of the popup's lifetime.
    mutating func apply(_ action: Action, at now: Date, calendar: Calendar = .current, awakeSeconds: Double? = nil) {
        if let last = checkpoint, let due = end {
            let gap = now.timeIntervalSince(last)
            // A hidden Dock may stop drawing for minutes while the Mac is still awake.
            let missed = gap - (awakeSeconds ?? 0)
            if phase == .growing && (missed > 90 || missed < -90 || gap < -1) {
                setPhase(.paused, now, elapsed: banked)
            } else if now >= due {
                if phase == .growing {
                    shelf.insert(Specimen(plant: plant, ended: due, seconds: duration, mature: true), at: 0)
                    setPhase(.grown, now)
                } else {
                    setPhase(.ready, now)
                }
            } else if gap >= 30 || gap < -1 {
                banked = duration - remaining(now)
                if gap < -1 { end = now.addingTimeInterval(duration - banked) }
                checkpoint = now
            }
        }
        switch (action, phase) {
        case (.choose(let species), .ready): plant = species
        case (.length(let count), .ready) where count == 25 || count == 50: minutes = count
        case (.start, .ready): setPhase(.growing, now)
        case (.pause, .growing): setPhase(.paused, now, elapsed: duration - remaining(now))
        case (.resume, .paused): setPhase(.growing, now, elapsed: banked)
        case (.abandon, .paused), (.abandon, .growing):
            shelf.insert(Specimen(plant: plant, ended: now, seconds: duration - remaining(now), mature: false), at: 0)
            setPhase(.ready, now)
        case (.rest, .grown): setPhase(.resting, now)
        case (.skip, .grown), (.skip, .resting): setPhase(.ready, now)
        case (.alerts, _): alerts.toggle()
        default: break
        }
        let start = Self.week(now, calendar).start
        shelf.removeAll { $0.ended < start }
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func decode(_ value: String) throws -> Garden {
        let g = try JSONDecoder().decode(Garden.self, from: Data(value.utf8))
        if let due = g.end, let last = g.checkpoint,
           abs(due.timeIntervalSince(last) - (g.duration - g.banked)) > 0.01 {
            throw CocoaError(.coderReadCorrupt)
        }
        guard g.phase.focusing || g.phase == .resting || g.banked == 0,
              [25,50].contains(g.minutes), g.banked >= 0, g.banked < g.duration,
              g.phase.timed == (g.end != nil), g.phase.timed == (g.checkpoint != nil),
              g.shelf.allSatisfy({ (0...3000).contains($0.seconds) })
        else { throw CocoaError(.coderReadCorrupt) }
        return g
    }
}

@MainActor final class Conservatory: ObservableObject {
    static let shared = Conservatory()
    @Published private(set) var garden = Garden()
    @Published private(set) var loaded = false
    @Published private(set) var storageIssue = false
    @Published private(set) var alertIssue = false
    private let key = "terrarium.v1"
    private let alarm = "focus-terrarium-end"
    private var loading = false
    private var observed: SuspendingClock.Instant?
    private var pending: Task<Void, Never>?
    private var bag = Set<AnyCancellable>()

    private init() {
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { _ in
                Task { @MainActor in Conservatory.shared.send(.tick) }
            }.store(in: &bag)
        DM.removals.filter { $0 == "focus-terrarium" }.sink { _ in
            Task { @MainActor in
                Conservatory.shared.send(.pause)
                Conservatory.shared.send(.skip)
            }
        }.store(in: &bag)
    }

    func retry() async {
        if loaded { persist(updateAlert: true) } else { await load() }
    }

    func load() async {
        if loaded { send(.tick); return }
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let raw = try await DM.storageGet(key)
            let saved = try raw.map(Garden.decode) ?? Garden()
            garden = saved
            loaded = true
            storageIssue = false
            send(.tick)
            if garden.end != nil { persist(updateAlert: true) }
            else if saved.end == nil && saved.alerts {
                // Clear any stale alarm and reflect denied permission before the first session.
                do { try await DM.cancelNotification(id: alarm) }
                catch { alertIssue = true }
            }
        } catch { storageIssue = true }
    }

    func tick() {
        guard let due = garden.end, let last = garden.checkpoint else { return }
        let now = Date()
        let gap = now.timeIntervalSince(last)
        if now >= due || gap >= 30 || gap < -1 { send(.tick) }
    }

    func send(_ action: Action) {
        guard loaded else { return }
        var next = garden
        let instant = SuspendingClock.now
        let awake = observed.map { start -> Double in
            let parts = start.duration(to: instant).components
            return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        }
        next.apply(action, at: Date(), awakeSeconds: awake)
        if next.checkpoint != garden.checkpoint || observed == nil {
            observed = next.checkpoint == nil ? nil : instant
        }
        guard next != garden else { return }
        let notify = next.end != garden.end || next.alerts != garden.alerts
        garden = next
        persist(updateAlert: notify)
    }

    // Serialize writes and cancellations even if pause and resume are pressed rapidly.
    private func persist(updateAlert: Bool) {
        let previous = pending
        let snapshot = garden
        pending = Task { @MainActor in
            await previous?.value
            do {
                try await DM.storageSet(key, snapshot.encoded())
                storageIssue = false
            } catch { storageIssue = true }
            guard updateAlert else { return }
            do {
                try await DM.cancelNotification(id: alarm)
                if snapshot.alerts, let end = snapshot.end, end > Date() {
                    let rest = snapshot.phase == .resting
                    try await DM.scheduleNotification(id: alarm,
                        title: rest ? "Break complete" : "Focus complete",
                        body: rest ? "Ready to plant again?" : "Your \(snapshot.plant.rawValue.lowercased()) has grown. Take five minutes with the fireflies.",
                        at: end)
                }
                alertIssue = false
            } catch { alertIssue = snapshot.alerts }
        }
    }
}
