import Foundation

// Centimetres, with the sand at y = 0. Vertices run counterclockwise.
struct V: Codable, Equatable {
    var x: Double = 0, y: Double = 0
    init(_ x: Double = 0, _ y: Double = 0) { self.x = x; self.y = y }
    static func + (a: V, b: V) -> V { V(a.x+b.x,a.y+b.y) }
    static func - (a: V, b: V) -> V { V(a.x-b.x,a.y-b.y) }
    static func * (a: V, k: Double) -> V { V(a.x*k,a.y*k) }
    func dot(_ b: V) -> Double { x*b.x+y*b.y }
    func cross(_ b: V) -> Double { x*b.y-y*b.x }
    var perp: V { V(-y,x) }
    var length: Double { hypot(x,y) }
    func rotate(_ a: Double) -> V { V(x*cos(a)-y*sin(a),x*sin(a)+y*cos(a)) }
}
struct Grain {
    var seed: UInt64
    mutating func next() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 32) / 4294967296
    }
    mutating func signed() -> Double { next()*2-1 }
}

struct Pebble: Codable, Equatable {
    let seed: UInt64
    let tone: Int
    var p = V(), v = V()
    var angle = 0.0, spin = 0.0
    let width: Double, depth: Double
    let local: [V]
    let invMass: Double, invI: Double
    var outline: [V] { local.map { p + $0.rotate(angle) } }
    var top: Double { outline.map(\.y).max() ?? 0 }
    var bottom: Double { outline.map(\.y).min() ?? 0 }

    init(_ seed: UInt64, _ tone: Int, base: Bool = false, size: V? = nil) {
        self.seed = seed
        self.tone = tone
        var r = Grain(seed: seed)
        let w = size?.x ?? (base ? 23 + 2*r.next() : 14 + r.next()*6)
        let h = size?.y ?? (base ? 7.5 + r.next() : 5.1 + r.next()*3.1)
        width = w; depth = h
        let skew = r.signed()*0.15, taper = r.signed()*0.14
        let slope = r.signed()*0.15, power = 0.58 + r.next()*0.25
        var pts = [V]()
        for i in 0..<16 {
            let a = (Double(i)+0.5+0.14*r.signed()) * .pi/8
            let x = copysign(pow(abs(cos(a)),power),cos(a))
            let y = copysign(pow(abs(sin(a)),power),sin(a))
            let u = x*(1+taper*y)+skew*y
            pts.append(V(w*u*0.5, h*(y+slope*x)*0.5))
        }
        // Convex hull drops concave corners of heavily tapered stones.
        let sorted = pts.sorted { $0.x < $1.x }
        func chain(_ vertices: [V]) -> [V] {
            var line = [V]()
            for b in vertices {
                while line.count > 1 {
                    let a = line[line.count-2], m = line[line.count-1]
                    if (m-a).cross(b-m) > 0 { break }
                    line.removeLast()
                }
                line.append(b)
            }
            return Array(line.dropLast())
        }
        pts = chain(sorted) + chain(sorted.reversed())
        var area2 = 0.0, moment = 0.0, centroid = V()
        for i in pts.indices {
            let a = pts[i], b = pts[(i+1)%pts.count], s = a.cross(b)
            area2 += s
            centroid = centroid + (a+b)*s
            moment += (a.dot(a)+a.dot(b)+b.dot(b))*s
        }
        centroid = centroid * (1/(3*area2))
        local = pts.map { $0-centroid }
        invMass = 2/area2
        invI = 1/(moment/12 - area2*centroid.dot(centroid)/2)
    }
}

private struct Contact {
    let a: Int, b: Int
    let n: V, ra: V, rb: V
    let normalMass: Double, tangentMass: Double, target: Double
    var normal = 0.0, friction = 0.0
    init(_ i: Int, _ j: Int, _ point: V, _ axis: V, _ gap: Double, _ bodies: [Pebble]) {
        a = i; b = j; n = axis
        let low = i < 0 ? nil : bodies[i], high = bodies[j]
        let r1 = point - (low?.p ?? point), r2 = point-high.p
        ra = r1; rb = r2
        func mass(_ d: V) -> Double {
            let u = r1.cross(d), v = r2.cross(d)
            return 1/((low?.invMass ?? 0)+high.invMass+u*u*(low?.invI ?? 0)+v*v*high.invI)
        }
        normalMass = mass(axis); tangentMass = mass(axis.perp)
        let impact = (high.v - (low?.v ?? V())).dot(axis) + high.spin*r2.cross(axis) - (low?.spin ?? 0)*r1.cross(axis)
        target = max(-min(0,gap+0.012)*22, impact < -9 ? -impact*0.125 : 0)
    }
    mutating func solve(_ bodies: inout [Pebble]) {
        let va = a < 0 ? V() : bodies[a].v + ra.perp*bodies[a].spin
        let dv = bodies[b].v + rb.perp*bodies[b].spin - va
        let next = max(0,normal + (target-dv.dot(n))*normalMass)
        let slip = min(next*0.78,max(-next*0.78,friction-dv.dot(n.perp)*tangentMass))
        let impulse = n*(next-normal) + n.perp*(slip-friction)
        normal = next; friction = slip
        if a >= 0 {
            bodies[a].v = bodies[a].v - impulse*bodies[a].invMass
            bodies[a].spin -= ra.cross(impulse)*bodies[a].invI
        }
        bodies[b].v = bodies[b].v + impulse*bodies[b].invMass
        bodies[b].spin += rb.cross(impulse)*bodies[b].invI
    }
}

private struct Hull {
    let pts: [V], axes: [V]
    let left: Double, right: Double, low: Double, high: Double
    init(_ stone: Pebble) {
        let vs = stone.outline
        pts = vs
        axes = vs.indices.map { i in
            let e = vs[i]-vs[(i+1)%vs.count]
            return e.perp*(1/e.length)
        }
        left = vs.map(\.x).min()!; right = vs.map(\.x).max()!
        low = vs.map(\.y).min()!; high = vs.map(\.y).max()!
    }
    // Find the least penetrating face on either polygon, then clip the
    // opposing edge to its span. Two contacts allow flat surfaces to rest.
    func contacts(with other: Hull, i: Int, j: Int, bodies: [Pebble], into list: inout [Contact]) {
        if right < other.left || left > other.right || low > other.high || high < other.low { return }
        var best = -Double.infinity, face = 0, flip = false
        for swap in [false,true] {
            let a = swap ? other : self, b = swap ? self : other
            for k in a.axes.indices {
                let axis = a.axes[k]
                var d = Double.infinity
                for p in b.pts { d = min(d,p.dot(axis)) }
                d -= a.pts[k].dot(axis)
                if d > 0 { return }
                if d > best { best = d; face = k; flip = swap }
            }
        }
        let a = flip ? other : self, b = flip ? self : other
        let n = a.axes[face], t = n.perp
        let o = a.pts[face], len = (a.pts[(face+1)%a.pts.count]-o).dot(t)
        let k = b.axes.indices.min { b.axes[$0].dot(n) < b.axes[$1].dot(n) }!
        let p = b.pts[k], q = b.pts[(k+1)%b.pts.count]
        let start = (p-o).dot(t), end = (q-o).dot(t)
        for u in [max(0,end),min(len,start)] where u >= end && u <= start && start > end {
            let pt = p + (q-p)*((start-u)/(start-end))
            let gap = (pt-o).dot(n)
            if gap <= 0.002 { list.append(Contact(flip ? j : i,flip ? i : j,pt,n,gap,bodies)) }
        }
    }
}

struct Balance {
    var stones: [Pebble]
    let previous: Double
    var fallen = false, done = false
    var resting = [Pebble]()
    var ticks = 0, quiet = 0, brokenAt = 0
    static let dt = 1.0/120
    mutating func scatter() {
        fallen = true; brokenAt = ticks; quiet = 0
        let origin = stones[0].p.x
        for i in stones.indices {
            let dx = stones[i].p.x-origin
            let sign = abs(dx) > 1 ? (dx > 0 ? 1.0 : -1.0) : (i%2 == 0 ? -1.0 : 1.0)
            stones[i].v = stones[i].v + V(sign*(23+Double(i%3)*6), 8+Double(i%4)*3)
            stones[i].spin += -sign*1.4
        }
    }
    mutating func step() {
        guard !done, !stones.isEmpty else { return }
        ticks += 1
        let dt = Self.dt
        for i in stones.indices {
            stones[i].v.y -= 202*dt
            stones[i].spin *= 0.978
            stones[i].v.x *= 0.998
        }
        let hulls = stones.map(Hull.init)
        var list = [Contact]()
        var lost = false
        for i in hulls.indices {
            let a = hulls[i]
            if a.low <= 0 {
                if i > 0 { lost = true }
                for p in a.pts where p.y <= 0 {
                    list.append(Contact(-1,i,p,V(0,1),p.y,stones))
                }
            }
            // The rim of the sand bed catches a rolling base as well as
            // the debris from a collapse.
            if a.left < -31 || a.right > 31 {
                for p in a.pts where abs(p.x) > 31 {
                    list.append(Contact(-1,i,p,V(p.x>0 ? -1 : 1,0),31-abs(p.x),stones))
                }
            }
            for j in 0..<i { hulls[j].contacts(with:a,i:j,j:i,bodies:stones,into:&list) }
        }
        for _ in 0..<min(36,10+stones.count*3) {
            for j in list.indices { list[j].solve(&stones) }
        }
        for i in stones.indices {
            let velocity = stones[i].v, rotation = stones[i].spin
            stones[i].p = stones[i].p + velocity*dt
            stones[i].angle += rotation*dt
        }
        let height = hulls.map(\.high).max()!
        // Track excursion over a time window so tiny solver vibrations
        // don't prevent sleep, while sustained rolling keeps resetting it.
        if resting.isEmpty || zip(stones,resting).contains(where: {
            ($0.p-$1.p).length > 0.115 || abs($0.angle-$1.angle) > 0.018
        }) {
            resting = stones
            quiet = 0
        } else { quiet += 1 }
        if !fallen && (lost || height < previous-1 || (quiet >= 48 && height <= previous+0.25)) {
            scatter()
        }
        if quiet >= 48 || (fallen && ticks-brokenAt > 540) || ticks > 1440 {
            done = true
            for i in stones.indices { stones[i].v = V(); stones[i].spin = 0 }
        }
    }
}
