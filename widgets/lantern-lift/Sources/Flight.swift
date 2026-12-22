import SwiftUI
import DockMagicKit

enum Phase: String, Codable { case ready, flying, paused, bumped, finished }

struct Flight: Codable {
    var phase = Phase.ready
    var elapsed = 0.0, height = 0.0, x = 195.0, velocity = 0.0
    var angle = 0.0, spin = 0.0, shield = 0.0
    var collected = -1, cleared = -1, best = 0
    var meters: Int { Int(height) }
    var clock: String {
        let seconds = max(0, Int(ceil(120 - elapsed)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
    static let lanes = [260,105,235,285,120,245,90,155,280,130,255,100,275]
    func lane(_ i: Int) -> Double { Double(Self.lanes[i % Self.lanes.count]) }
    func row(_ i: Int) -> Double { height * 10 - Double(i) * 220 }
    var visible: ClosedRange<Int> {
        let n = Int(height / 22)
        return max(0,n-2)...(n+1)
    }
    func left(_ i: Int) -> Bool { lane(i) > 195 }
    func edge(_ i: Int) -> Double { lane(i) + (left(i) ? -63 : 63) }
    func pocket(_ i: Int) -> Double { lane(i) + (left(i) ? 16 : -16) }
    func fly(_ i: Int) -> Double { (lane(i) + lane(i+1)) / 2 }
    func warm(_ i: Int) -> Bool {
        abs(row(i)-285) < 54 && abs(x-pocket(i)) < 32
    }
    mutating func start() {
        if phase != .paused { self = Flight(best: best) }
        phase = .flying
    }
    mutating func pause() { if phase == .flying { phase = .paused } }
    mutating func advance(_ delta: Double, direction: Double, target: Double?) {
        guard delta > 0, delta <= 0.25 else { return }
        var remaining = delta
        while remaining > 0 && phase == .flying {
            let dt = min(remaining, 1.0/90, 120-elapsed)
            remaining -= dt
            elapsed += dt
            shield = max(0,shield-dt)
            let desired = target.map { max(-215,min(215,($0-x)*9)) } ?? (direction*205)
            let acceleration = (desired-velocity)*12
            velocity += acceleration*dt
            x = min(367,max(23,x+velocity*dt))
            spin += (-34*angle - 6*spin - acceleration*0.019 + 2.6*sin(elapsed*2.7))*dt
            angle += spin*dt
            let boost = visible.contains { warm($0) }
            height += dt * (7 + elapsed/40 + (boost ? 5 : 0))
            best = max(best,meters)
            for i in visible {
                let y = row(i)
                if i % 3 == 0 && collected != i && hypot(x-fly(i),y-105-285) < 28 {
                    collected = i
                    shield = 4
                }
                let penetration = (left(i) ? edge(i)-x : x-edge(i)) + 14
                if cleared != i && penetration > 0 && abs(y-285) < (i%3 == 0 ? 37 : 30) {
                    if shield > 0 { cleared = i; shield = 0 }
                    else { phase = .bumped; return }
                }
            }
            if elapsed >= 120 { phase = .finished }
        }
    }
    var saved: String {
        var copy = self
        copy.pause()
        return (try? JSONEncoder().encode(copy)).map { String(decoding:$0,as:UTF8.self) } ?? ""
    }
    static func restore(_ raw: String) -> Flight {
        guard var f = try? JSONDecoder().decode(Self.self,from: Data(raw.utf8)),
              (0...120).contains(f.elapsed), (0...1621).contains(f.height),
              (23...367).contains(f.x), (f.meters...1621).contains(f.best),
              abs(f.velocity)<=215, abs(f.angle)<5, abs(f.spin)<50, (0...4).contains(f.shield)
        else { return Flight() }
        f.pause()
        return f
    }
}

@MainActor final class RecordHeight: ObservableObject { @Published var best = 0 }

@MainActor final class Logbook: ObservableObject {
    static let shared = Logbook()
    @Published var ready = false
    let record = RecordHeight()
    @Published var flight = Flight()
    private var write: Task<Void,Never>?
    init() {
        Task {
            flight = Flight.restore((try? await DM.storageGet("lantern.flight")) ?? "")
            record.best = flight.best
            ready = true
        }
    }
    func save() {
        guard ready else { return }
        if record.best != flight.best { record.best = flight.best }
        let record = flight.saved, previous = write
        write = Task {
            await previous?.value
            try? await DM.storageSet("lantern.flight",record)
        }
    }
}
