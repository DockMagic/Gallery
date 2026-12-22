import Foundation

typealias V = SIMD2<Double>
extension SIMD2 where Scalar == Double {
    var length: Double { sqrt(x*x + y*y) }
    func limited(_ speed: Double) -> V { self * Swift.min(1, speed/Swift.max(length,0.001)) }
    var point: CGPoint { CGPoint(x:x,y:y) }
}

struct Fly: Codable {
    var p: V
    var v: V
    let seed: Double
    var landing: Double?
    func light(_ t: Double) -> Double {
        let a = sin(t * (2.1 + 0.65 * cos(seed)) + seed + 0.6 * sin(t + seed))
        return 0.28 + 0.72 * pow(0.5 + 0.5*a, 1.7)
    }
}

struct Frog {
    var ground: V
    var hop: Double
    var p: V { ground - V(0, hop*31) }
    var blink: Bool
}

struct Meadow: Codable {
    static let levels = 8
    static let jar = V(510,245)
    var level = 1
    var records = [Double](repeating: 0, count: levels)
    var flies: [Fly] = []
    var t = 0.0
    var elapsed = 0.0
    var started = false
    var improved = false
    var cleared: Int { records.filter { $0 > 0 }.count }
    var total: Int { 10 + 2 * level }
    var caught: Int { flies.filter { $0.landing == 1 }.count }
    var finished: Bool { caught == total }
    var best: Double { records[level-1] }
    var frogCount: Int { 1 + level/2 }

    init() { reset(1) }

    mutating func reset(_ n: Int) {
        guard (1...Self.levels).contains(n), n <= cleared+1 else { return }
        level = n
        t = 0
        elapsed = 0
        started = false
        improved = false
        flies = (0..<total).map { i in
            let a = Double(i)*2.4 + Double(n)*0.26
            let r = sqrt((Double(i)+1)/Double(total))
            return Fly(p: V(186 + 123*r*cos(a),219 + 88*r*sin(a)),
                       v: V(12*cos(2*a),14*sin(a)), seed: a*1.59)
        }
    }

    static func clock(_ value: Double) -> String {
        guard value > 0, value.isFinite else { return "0:00.0" }
        let ticks = Int((min(value, 1e10)*10).rounded())
        if ticks >= 864000 { return "\(ticks/864000)d \(ticks/36000%24)h" }
        if ticks >= 36000 { return String(format:"%d:%02d:%02d",ticks/36000,ticks/600%60,ticks/10%60) }
        return String(format:"%d:%02d.%d",ticks/600,ticks/10%60,ticks%10)
    }

    var breeze: V {
        let strength = (11 + 1.7*Double(level)) * (0.72 + 0.28*cos(t*0.87))
        return V(cos(t*0.52+1.1), sin(t*0.71+0.3)) * strength
    }

    func frog(_ i: Int) -> Frog {
        let j = Double(i)
        let origin = [V(296,311), V(363,153), V(159,299), V(198,140), V(416,251)][i]
        let phase = (t/(4.8-0.12*Double(level)+0.25*j) + j*0.37 + 0.43)
        let f = phase - floor(phase)
        let leap = min(1, f*6)
        let a = (floor(phase) + leap*leap*(3-2*leap))*Double.pi
        let offset = V(cos(a)*(i == 4 ? 15 : 35), sin(a*0.5+j)*(i == 4 ? 9 : 14))
        return Frog(ground:origin+offset, hop:sin(leap*Double.pi)*(i == 4 ? 0.55 : 1), blink:f > 0.95)
    }

    // Split long frames to keep steering stable. Treat sleep as a pause.
    mutating func advance(_ seconds: Double, pointer: V?) {
        guard seconds > 0, seconds < 1.5, !finished else { return }
        let steps = Int(ceil(seconds*45))
        for _ in 0..<steps {
            step(seconds/Double(steps), pointer)
            if finished {
                improved = best == 0 || elapsed < best
                if improved { records[level-1] = elapsed }
                break
            }
        }
    }

    private mutating func step(_ dt: Double, _ pointer: V?) {
        t += dt
        if let q = pointer, !started { started = flies.contains { ($0.p-q).length < 117 } }
        if started { elapsed += dt }
        let frogs = (0..<frogCount).map { frog($0).p }
        let wind = breeze
        let before = flies
        var center = V.zero
        var free = 0.0
        for fly in before where fly.landing == nil {
            center += fly.p
            free += 1
        }
        center /= max(1,free)
        for i in before.indices {
            var b = before[i]
            if let u = b.landing {
                if u < 1 { flies[i].landing = min(1,u+dt*1.85) }
                continue
            }
            var cohesion = V.zero, alignment = V.zero, separation = V.zero
            var neighbors = 0.0
            for j in before.indices where i != j && before[j].landing == nil {
                let delta = before[j].p - b.p
                let d = delta.length
                if d < 119 {
                    let weight = 1 - d/119
                    cohesion += delta*weight
                    alignment += (before[j].v-b.v)*weight
                    neighbors += weight
                    if d < 44 { separation -= delta * ((44-d)*4.3/max(0.1,d)) }
                }
            }
            let a = b.seed
            var force = V(sin(t*1.21+a)+cos(t*2.31-a),cos(t*1.37+a)+sin(t*2.1+a))*18
            force += (cohesion*1.18 + alignment*1.35)/max(1,neighbors)
            force += separation + (center-b.p).limited(115)*0.27
            force += wind*1.6 - b.v*1.55
            if !started { force += (V(183,220)-b.p)*0.39 }
            for frog in frogs {
                let delta = b.p-frog
                let d = delta.length
                if d < 83 { force += delta * ((83-d)*2.9/max(1,d)) }
            }
            if let q = pointer {
                let delta = b.p-q
                let d = delta.length
                if d < 117 { force += delta * ((117-d)*3.9/max(1,d)) }
            }
            // Give the pointer space to get behind a stray, even at a corner.
            let home = V(min(552,max(73,b.p.x)),min(344,max(105,b.p.y)))
            force += (home-b.p)*8
            let goal = Self.jar - b.p
            if started && goal.length < 127 {
                force += goal * ((127-goal.length)*2.3/max(1,goal.length))
                if goal.length < 77 { b.landing = 0 }
            }
            b.v = (b.v + force*dt).limited(102)
            b.p += b.v*dt
            b.p = V(min(580,max(43,b.p.x)),min(372,max(69,b.p.y)))
            flies[i] = b
        }
    }

    func position(_ i: Int) -> V {
        let fly = flies[i]
        guard let u = fly.landing else { return fly.p }
        let a = fly.seed + t*0.52
        let nest = Self.jar + V(26*sin(a),14+31*cos(a*1.39))
        if u >= 1 { return nest }
        let rim = Self.jar - V(0,55)
        if u < 0.63 {
            let f = u/0.63
            return fly.p*(1-f)+rim*f - V(0,45*sin(f*Double.pi))
        }
        return rim+(nest-rim)*((u-0.63)/0.37)
    }

    func encoded() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    static func restore(_ data: String?) throws -> Meadow {
        guard let data else { return Meadow() }
        let g = try JSONDecoder().decode(Meadow.self,from:Data(data.utf8))
        guard (1...levels).contains(g.level), g.records.count == levels,
              g.records.allSatisfy({ $0 >= 0 }), g.records.prefix(g.cleared).allSatisfy({$0 > 0}),
              g.level <= g.cleared+1, g.flies.count == g.total, g.elapsed >= 0, g.t >= g.elapsed,
              !g.finished || g.best > 0,
              g.flies.allSatisfy({ (0...1).contains($0.landing ?? 0) && (42...581).contains($0.p.x)
                  && (68...373).contains($0.p.y) && $0.v.length < 103 }) else { throw CocoaError(.fileReadCorruptFile) }
        return g
    }
}
