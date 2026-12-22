import Foundation

struct V: Codable, Equatable {
    var x, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    static func + (a: V, b: V) -> V { V(a.x+b.x, a.y+b.y) }
    static func - (a: V, b: V) -> V { V(a.x-b.x, a.y-b.y) }
    static func * (a: V, k: Double) -> V { V(a.x*k, a.y*k) }
    var length: Double { hypot(x,y) }
    var point: CGPoint { CGPoint(x:x, y:y) }
    var angle: Double { atan2(y,x) }
    static func polar(_ a: Double, _ r: Double) -> V { V(cos(a)*r,sin(a)*r) }

    static func launch(_ pull: V) -> V? {
        let d = pull.length
        guard d.isFinite, d >= 7 else { return nil }
        return pull * (-min(360, d*4.5)/d)
    }
}

struct Planet {
    let center: V
    let radius, mass: Double
    init(_ x: Double, _ y: Double, _ r: Double, _ strength: Double = 1) {
        center = V(x,y)
        radius = r
        mass = 52000*r*strength
    }
    func acceleration(_ p: V) -> V {
        let delta = center-p
        let d = max(radius, delta.length)
        return delta * (mass/(d*d*d))
    }
}

struct Stage {
    let title: String
    let start, goal: V
    let aperture: Double
    let bodies: [Planet]
    let dust, holes: [V]
    init(_ title: String, _ y: Double, _ goal: V, _ aperture: Double, _ bodies: [Planet], _ dust: [V], _ holes: [V] = []) {
        self.title = title
        start = V(102,y)
        self.goal = goal
        self.aperture = aperture
        self.bodies = bodies
        self.dust = dust
        self.holes = holes
    }

    var guideSteps: Int { !holes.isEmpty ? 82 : bodies.contains(where: { $0.mass < 0 }) ? 100 : 127 }

    static let all = [
        Stage("First Light", 226, V(562, 184), 26,
              [Planet(318, 211, 65, 1.25)],
              [V(218, 148), V(346, 117), V(466, 143)]),
        Stage("Undertow", 121, V(577, 142), 26,
              [Planet(300, 124, 54, 1.4)],
              [V(231, 196), V(366, 210), V(480, 179)]),
        Stage("Twin Peaks", 242, V(568, 69), 24.5,
              [Planet(270, 213, 45), Planet(461, 74, 36)],
              [V(204, 172), V(341, 137), V(444, 129)]),
        Stage("Switchback", 128, V(574, 282), 24.5,
              [Planet(246, 99, 43), Planet(432, 246, 54)],
              [V(210, 171), V(341, 179), V(480, 203)]),
        Stage("Deep Pull", 211, V(564, 215), 23,
              [Planet(290, 211, 58, 2.15), Planet(453, 91, 31)],
              [V(212, 130), V(351, 127), V(473, 180)]),
        Stage("Push Off", 238, V(528, 268), 23,
              [Planet(290, 210, 49), Planet(410, 82, 30, -1)],
              [V(233, 159), V(360, 145), V(451, 195)]),
        Stage("Headwind", 118, V(583, 125), 21.5,
              [Planet(252, 202, 44, -1), Planet(410, 190, 60, 1.7)],
              [V(203, 121), V(341, 91), V(520, 102)]),
        Stage("High Tide", 200, V(438, 72), 21.5,
              [Planet(230, 92, 45, 1.5), Planet(342, 250, 36, -1)],
              [V(206, 212), V(304, 201), V(376, 148)]),
        Stage("The Narrows", 165, V(574, 266), 20,
              [Planet(247, 78, 37, -0.9), Planet(337, 265, 49, 1.22), Planet(475, 102, 51)],
              [V(224, 138), V(320, 155), V(470, 220)]),
        Stage("Crosscurrent", 225, V(589, 238), 20,
              [Planet(225, 243, 48, 1.32), Planet(380, 63, 34, -0.8), Planet(470, 265, 42)],
              [V(228, 149), V(359, 127), V(477, 161)]),
        Stage("Fold Space", 230, V(573, 80), 18.5,
              [Planet(330, 173, 70)],
              [V(164, 169), V(462, 207), V(522, 143)], [V(220, 121), V(432, 233)]),
        Stage("Slipstream", 107, V(582, 183), 18.5,
              [Planet(230, 123, 38), Planet(437, 225, 49)],
              [V(180, 170), V(245, 201), V(463, 115)], [V(301, 217), V(366, 81)]),
        Stage("Polarity", 220, V(500, 70), 17,
              [Planet(230, 213, 41, -1), Planet(395, 157, 59)],
              [V(172, 182), V(204, 147), V(483, 192)], [V(231, 98), V(450, 267)]),
        Stage("Hairpin", 157, V(593, 156), 17,
              [Planet(242, 96, 42), Planet(286, 223, 39, -1), Planet(485, 128, 50, 2)],
              [V(163, 219), V(450, 207), V(546, 193)], [V(206, 260), V(384, 174)]),
        Stage("Last Horizon", 240, V(563, 97), 15.5,
              [Planet(240, 218, 48, 1.5), Planet(353, 87, 39, -1), Planet(460, 182, 48, 2), Planet(575, 280, 24, -1)],
              [V(173, 177), V(242, 151), V(533, 258)], [V(310, 158), V(389, 277)])
    ]
}

struct Flight {
    enum Result { case flying, impact, lost, timeout, won }
    static let rate = 120.0
    var points: [V]
    var jumps: Set<Int> = []
    var pickups: [Int: Int] = [:]
    var result = Result.flying
    var last: Int { points.count - 1 }
    func dust(at step: Int) -> Int {
        pickups.reduce(0) { mask, event in event.value <= step ? mask | (1 << event.key) : mask }
    }

    // Semi-implicit Euler. The guide and the final trail share every integration step.
    init(_ level: Stage, _ initial: V, preview: Bool = false) {
        var p = level.start
        var velocity = initial
        var inside = false
        points = [p]
        let dt = 1 / Self.rate
        let limit = preview ? level.guideSteps : 960
        for step in 1...limit {
            for body in level.bodies { velocity = velocity + body.acceleration(p)*dt }
            p = p + velocity*dt
            if let i = level.holes.firstIndex(where: { ($0-p).length < 21 }) {
                if !inside {
                    p = level.holes[1-i]
                    jumps.insert(step)
                    inside = true
                }
            } else { inside = false }
            points.append(p)
            for (i,d) in level.dust.enumerated() where pickups[i] == nil && (p-d).length <= 16 {
                pickups[i] = step
            }
            if (level.holes.isEmpty || !jumps.isEmpty) && (level.goal-p).length <= level.aperture {
                result = .won
                return
            }
            if level.bodies.contains(where: { ($0.center-p).length <= $0.radius+4 }) {
                result = .impact
                return
            }
            if p.x < 10 || p.y < 10 || p.x > 640 || p.y > 336 {
                result = .lost
                return
            }
        }
        if !preview { result = .timeout }
    }
}

struct Record: Codable, Equatable {
    var attempts = 0
    var dust = 0
    var stars = 0
    var cleared = false
    var velocity: V?
    static func rating(_ shots: Int) -> Int { shots == 1 ? 3 : shots == 2 ? 2 : shots > 2 ? 1 : 0 }
    mutating func finish(_ flight: Flight, velocity: V) {
        guard !cleared, flight.result != .flying else { return }
        attempts = min(attempts+1, 999999)
        self.velocity = velocity
        dust |= flight.dust(at: flight.last)
        cleared = flight.result == .won
        if cleared { stars = max(stars, Self.rating(attempts)) }
    }
    mutating func restart() {
        attempts = 0
        cleared = false
        velocity = nil
    }
}

struct Campaign: Codable, Equatable {
    var index = 0
    var records = Array(repeating: Record(), count: Stage.all.count)
    var unlocked: Int { records.firstIndex(where: { $0.stars == 0 }) ?? records.count-1 }
    var current: Record {
        get { records[index] }
        set { records[index] = newValue }
    }
    mutating func select(_ i: Int) {
        guard records.indices.contains(i), i <= unlocked else { return }
        index = i
        if current.cleared { current.restart() }
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ raw: String?) throws -> Campaign {
        guard let raw, !raw.isEmpty else { return Campaign() }
        let c = try JSONDecoder().decode(Self.self, from: Data(raw.utf8))
        guard c.records.count == Stage.all.count, c.records.indices.contains(c.index), c.index <= c.unlocked,
              c.records.allSatisfy({ (0...999999).contains($0.attempts) && (0...7).contains($0.dust)
                  && (0...3).contains($0.stars) && (!$0.cleared || $0.stars > 0)
                  && ($0.velocity?.length ?? 0) <= 360.001 }) else { throw CocoaError(.coderReadCorrupt) }
        return c
    }
}
