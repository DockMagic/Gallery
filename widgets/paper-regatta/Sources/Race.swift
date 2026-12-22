import Foundation
import Combine
import DockMagicKit

struct Logbook: Codable {
    var wins = 0
    var best = [Double](repeating: 0, count: 3)
    var place = [0,0,0]
    var course = 0
    mutating func record(_ race: Race) {
        guard race.finished else { return }
        course = race.course
        if best[course] == 0 || best[course] > race.time { best[course] = race.time }
        place[course] = race.rank
        if race.rank == 1 { wins += 1 }
    }
    static func read(_ raw: String) -> Logbook? {
        guard let b = try? JSONDecoder().decode(Self.self, from: Data(raw.utf8)),
              b.best.count == 3, b.place.count == 3, (0...2).contains(b.course),
              (0..<Int.max).contains(b.wins), b.place.allSatisfy({(0...3).contains($0)}),
              b.best.allSatisfy({(0...120).contains($0)}) else { return nil }
        return b
    }
}

final class Records: ObservableObject {
    static let shared = Records()
    @Published var book = Logbook()
    @Published var ready = false
    @Published var error = false
    private var loading = false
    private var pending: Task<Void,Never>?
    @MainActor func load() async {
        guard !ready && !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("regatta1") {
                guard let saved = Logbook.read(raw) else { error = true; return }
                book = saved
            }
            ready = true
            error = false
        } catch { self.error = true }
    }
    @MainActor func save(_ race: Race) {
        book.record(race)
        persist()
    }
    @MainActor func persist() {
        let previous = pending
        let snapshot = book
        pending = Task {
            await previous?.value
            do {
                let data = try JSONEncoder().encode(snapshot)
                try await DM.storageSet("regatta1", String(decoding:data, as:UTF8.self))
                error = false
            } catch { self.error = true }
        }
    }
}

struct Race {
    var course = 0
    var running = false
    var time = 0.0
    var distance = 0.0
    var lane = 0.0
    var target = 0.0
    var boost = 0.0
    var lastPuff = -2.0
    var lastHit = -2.0
    var quality = ""
    var length: Double { [1650,1960,2280][course] }
    var finished: Bool { distance >= length }
    var stepped = false
    var needle: Double {
        if stepped { return sin(time.rounded() * .pi / 2) }
        return sin(time * (3.4 + Double(course)*0.33))
    }
    var charged: Bool { time-lastPuff >= 0.52 }
    func bend(_ d: Double) -> Double {
        let phase = d / (135 - Double(course)*16)
        return 0.105*sin(phase) + 0.046*sin(phase*1.73 + Double(course))
    }
    func rival(_ i:Int) -> Double {
        time * (Double([93,99,104][course]) + (i == 1 ? 2 : -4)) + sin(time*2.1)*Double(i == 1 ? 6 : -7)
    }
    var rank: Int { 1 + (1...2).filter{ rival($0) > distance }.count }
    var pads: [(Double,Double)] {
        (0..<(6+course*3)).map { i in
            let x = [0.0,-0.26,0.18,0.29,-0.12,-0.28,0.12,0.27,-0.23,0.0,-0.25,0.23][i]
            return (150+Double(i)*(length-320)/Double(5+course*3), course == 1 ? -x : x)
        }
    }
    mutating func steer(_ sign: Double) {
        guard running else { return }
        target = min(0.24,max(-0.24,target+sign*0.22))
    }
    mutating func puff() {
        guard running, charged else { return }
        let miss = abs(needle)
        quality = miss <= 0.24 ? "Perfect!" : miss < 0.62 ? "Good" : "Light"
        boost = miss <= 0.24 ? (stepped ? 196 : 105) : 80*(1-miss)
        lastPuff = time
    }
    mutating func advance(_ delta: Double) {
        guard running, delta > 0, delta <= 1.25 else { return }
        var left = delta
        let obstacles = pads
        while left > 0 && running {
            let speed = (time-lastHit < 0.62 ? 32 : 64) + boost
            let step = min(left,1/60,(length-distance)/speed)
            time += step
            left -= step
            let old = distance
            distance += speed*step
            lane += (target-lane)*min(1,step*12)
            boost *= exp(-1.55*step)
            for (d,x) in obstacles where old < d && distance >= d && abs(x-lane)<0.155 {
                lastHit = time
                boost = 0
            }
            if length-distance < 0.000001 { distance = length; running = false }
        }
    }
}
