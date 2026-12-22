import Foundation

struct V: Codable, Equatable {
    var x, y: Double
    init(_ x: Double = 0, _ y: Double = 0) { self.x = x; self.y = y }
    var length: Double { hypot(x,y) }
    var normal: V { V(-y,x) }
    func dot(_ b: V) -> Double { x*b.x + y*b.y }
    func rotated(_ a: Double) -> V { V(x*cos(a)-y*sin(a), x*sin(a)+y*cos(a)) }
    static func +(a: V,b: V) -> V { V(a.x+b.x,a.y+b.y) }
    static func -(a: V,b: V) -> V { V(a.x-b.x,a.y-b.y) }
    static func *(a: V,b: Double) -> V { V(a.x*b,a.y*b) }
}

enum Part: String, Codable, CaseIterable {
    case ramp = "Ramp", curve = "Curve", funnel = "Funnel", spinner = "Spinner"
    case bumper = "Bumper", lift = "Lift", marble = "Marble", cup = "Cup"
    var paths: [[V]] {
        switch self {
        case .ramp: return [[V(-3,-0.75), V(3,0.75)]]
        case .curve: return [(0...16).map { i in
            let a = Double(i) * .pi / 32
            return V(-1.5+3*cos(a),-1.5+3*sin(a))
        }]
        case .funnel: return [-1.0,1].map { [V(3*$0,-1.25), V(3*$0,-0.75), V(0.97*$0,0.65), V(0.97*$0,1.25)] }
        case .spinner: return [[V(-1.72,0),V(1.72,0)],[V(0,-1.72),V(0,1.72)]]
        case .cup: return [[V(-1.55,-1),V(-1.25,1),V(1.25,1),V(1.55,-1)]]
        case .lift: return [[V(0,-7),V(0,7)]]
        default: return [[V()]]
        }
    }
    var radius: Double {
        switch self {
        case .marble: return 0.55
        case .bumper: return 0.84
        case .lift: return 0.95
        case .spinner: return 0.27
        default: return 0.24
        }
    }
}

struct Rail {
    let start, delta: V
    let inverse: Double
    init(_ a: V, _ b: V) {
        start = a; delta = b-a; inverse = 1 / max(0.00001,delta.dot(delta))
    }
    func closest(_ p: V) -> V {
        start + delta * min(1,max(0,(p-start).dot(delta)*inverse))
    }
}

struct Piece: Codable, Equatable {
    var part: Part
    var center: V
    var turns: Int
    var fixed: Bool
    init(_ part: Part,_ x: Double,_ y: Double,_ turns: Int = 0, fixed: Bool = false) {
        self.part = part; center = V(x,y); self.turns = turns; self.fixed = fixed
    }
    var angle: Double { Double(turns) * .pi / 12 }
    var rails: [Rail] {
        part.paths.flatMap { path -> [Rail] in
            let points = path.map { center + $0.rotated(angle) }
            if points.count == 1 { return [Rail(center,center)] }
            return zip(points,points.dropFirst()).map(Rail.init)
        }
    }
    func hit(_ p: V) -> Bool {
        if (p-center).length < (part == .spinner ? 1.95 : 0.85) { return true }
        return rails.contains { ($0.closest(p)-p).length < part.radius + 0.38 }
    }
    mutating func rotate(_ direction: Int = 1) {
        turns = (turns + 24 + direction * (part == .lift ? 6 : 1)) % 24
        snap(center)
    }
    mutating func snap(_ p: V) {
        let points = part.paths.flatMap { $0 }.map { $0.rotated(angle) }
        func coordinate(_ v: Double,_ values: [Double],_ size: Double) -> Double {
            let extra = part.radius + 0.34
            let extent = part == .spinner ? 1.72 : 0
            let lo = extra - min(-Double(extent),values.min() ?? 0)
            let hi = size - extra - max(Double(extent),values.max() ?? 0)
            return min(floor(hi*2),max(ceil(lo*2),(v*2).rounded()))/2
        }
        center = V(coordinate(p.x,points.map(\.x),32),coordinate(p.y,points.map(\.y),19))
    }
}

struct Ball {
    var p: V
    var v = V()
    var spin = 0.0
    var riding: Int?
    var caught = false
}

struct Machine {
    struct Rotor {
        var angle = 0.0, speed = 0.0
    }
    let pieces: [Piece]
    let rails: [[Rail]]
    var balls: [Ball]
    var rotors: [Rotor]
    var nextExit: [Int:Double] = [:]
    var deliveries = 0
    var impact = 0.0
    var elapsed = 0.0
    var remainder = 0.0
    private var stillTime = 0.0
    var settled: Bool { stillTime >= 1.0 && !won }
    var won: Bool { !balls.isEmpty && balls.allSatisfy(\.caught) }
    static let step = 1.0/150
    init(_ parts: [Piece]) {
        pieces = parts
        balls = parts.filter { $0.part == .marble }.map { Ball(p:$0.center) }
        rails = parts.map(\.rails)
        rotors = parts.map { Rotor(angle:$0.angle) }
    }
    mutating func advance(_ seconds: Double) {
        impact = 0
        remainder += seconds
        while remainder >= Self.step {
            remainder -= Self.step
            tick()
        }
    }
    mutating func tick() {
        let dt = Self.step
        elapsed += dt
        for i in pieces.indices where pieces[i].part == .spinner {
            rotors[i].angle += rotors[i].speed*dt
            rotors[i].speed *= 1 - 1.25*dt
        }
        for j in balls.indices where !balls[j].caught {
            var b = balls[j]
            if let k = b.riding {
                let l = pieces[k]
                var q = (b.p-l.center).rotated(-l.angle)
                q.x *= 0.84
                q.y -= 5.8*dt
                for other in balls.indices where other != j && balls[other].riding == k {
                    let ahead = (balls[other].p-l.center).rotated(-l.angle).y
                    if ahead < q.y || (ahead == q.y && other < j) {
                        q.y = max(q.y,ahead + 1.15)
                    }
                }
                q.y = max(-7,min(7.6,q.y))
                if q.y <= -7 && elapsed >= nextExit[k,default:0] {
                    nextExit[k] = elapsed+2.0
                    q.y = -7
                    b.riding = nil
                    b.v = V(5,-1.6).rotated(l.angle)
                    deliveries += 1
                }
                b.p = l.center + q.rotated(l.angle)
            } else {
                b.v.y += 32*dt
                b.v = b.v * min(1-0.085*dt, 26/max(0.01,b.v.length))
                b.p = b.p + b.v*dt
                for i in pieces.indices {
                    let piece = pieces[i], d = b.p-piece.center
                    if piece.part == .lift {
                        let q = d.rotated(-piece.angle)
                        if abs(q.x) <= 1.18 && abs(q.y-7) <= 1.55 {
                            b.riding = i; b.v = V(); impact = max(impact,4)
                            break
                        }
                        continue
                    }
                    guard abs(d.x)<4.5 && abs(d.y)<4.5 && piece.part != .marble else { continue }
                    if piece.part == .cup {
                        let q = d.rotated(-piece.angle)
                        if abs(q.x)<0.86 && q.y > -0.28 && q.y < 0.45 {
                            b.caught = true; b.v = V(); b.p = piece.center + V(0,0.2).rotated(piece.angle)
                            impact = max(impact,7); break
                        }
                    }
                    let moving = piece.part == .spinner
                    let rotation = moving ? rotors[i].angle-piece.angle : 0
                    for rail in rails[i] {
                        let point: V
                        if moving {
                            let local = piece.center + (b.p-piece.center).rotated(-rotation)
                            point = piece.center + (rail.closest(local)-piece.center).rotated(rotation)
                        } else { point = rail.closest(b.p) }
                        let separation = b.p-point
                        let radius = piece.part.radius+0.55
                        if separation.dot(separation) >= radius*radius { continue }
                        let distance = separation.length
                        let n = distance < 0.00001 ? V(0,-1) : separation*(1/distance)
                        b.p = point + n*radius
                        let arm = moving ? (point-piece.center).normal.dot(n) : 0
                        let approach = b.v.dot(n) - rotors[i].speed*arm
                        if approach >= 0 { continue }
                        let rebound = piece.part == .bumper ? 0.94 : (approach < -1.6 ? 0.24 : 0)
                        let impulse = -(1+rebound)*approach/(1+arm*arm/0.65)
                        rotors[i].speed -= impulse*arm/0.65
                        b.v = b.v + n*impulse
                        b.spin += b.v.dot(n.normal)*dt/0.55
                        impact = max(impact,-approach)
                    }
                }
                if b.riding == nil {
                    if b.p.x < 0.55 || b.p.x > 31.45 {
                        impact = max(impact,abs(b.v.x))
                        b.v.x = (b.p.x<1 ? 1 : -1)*abs(b.v.x)*0.52
                        b.p.x = min(31.45,max(0.55,b.p.x))
                    }
                    if b.p.y < 0.55 { b.p.y = 0.55; b.v.y = abs(b.v.y)*0.4 }
                    if b.p.y > 18.45 {
                        impact = max(impact,b.v.y)
                        b.p.y = 18.45; b.v.y = b.v.y > 1 ? -b.v.y*0.35 : 0; b.v.x *= 0.98
                    }
                }
            }
            balls[j] = b
        }
        for i in balls.indices where balls[i].riding == nil && !balls[i].caught {
            for j in 0..<i where balls[j].riding == nil && !balls[j].caught {
                let d = balls[i].p-balls[j].p, length = d.length
                guard length < 1.1 else { continue }
                let n = length < 0.0001 ? V(1,0) : d*(1/length)
                balls[i].p = balls[i].p + n*((1.1-length)/2)
                balls[j].p = balls[j].p - n*((1.1-length)/2)
                let closing = (balls[j].v-balls[i].v).dot(n)
                if closing > 0 {
                    balls[i].v = balls[i].v + n*(closing*0.86)
                    balls[j].v = balls[j].v - n*(closing*0.86)
                    impact = max(impact,closing)
                }
            }
        }
        let moving = balls.contains { $0.riding != nil || $0.v.dot($0.v) > 0.0025 }
        if moving || rotors.contains(where: { abs($0.speed) > 0.04 }) {
            stillTime = 0
        } else {
            stillTime += dt
        }
    }
}
