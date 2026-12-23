import SwiftUI

struct Brush {
    var seed: UInt64
    init(_ n: Int) { seed = UInt64(truncatingIfNeeded: n) }
    mutating func pick(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return a + (b-a) * (CGFloat(seed >> 32) / 4294967296)
    }
}

extension CGPoint {
    static func + (a: Self, b: Self) -> Self { Self(x:a.x+b.x, y:a.y+b.y) }
    static func - (a: Self, b: Self) -> Self { Self(x:a.x-b.x, y:a.y-b.y) }
    static func * (a: Self, b: CGFloat) -> Self { Self(x:a.x*b, y:a.y*b) }
    var length: CGFloat { hypot(x,y) }
}

struct Pour {
    struct Sample {
        let p: CGPoint
        var radius: CGFloat
        let distance: CGFloat
        var limit: CGFloat = 100
        var time: CGFloat = 0
        var branch: CGPoint?
    }
    var samples: [Sample] = []
    var length: CGFloat { samples.last?.distance ?? 0 }
    var duration: Double { min(2.2, max(1.4, 1.04 + length * 0.00155)) }

    func state(at seconds: Double) -> (fraction: Double, wet: Double) {
        let t = max(0,seconds)
        let wet = max(0,1-max(0,t-duration)/0.8)
        guard t < duration, let end = samples.last, end.time>0 else {
            return (min(1,t/duration),wet)
        }
        let stamp = end.time*t/duration
        var lo = 0, hi = samples.count-1
        while hi-lo > 1 {
            let middle = (lo+hi)/2
            if samples[middle].time < stamp { lo = middle } else { hi = middle }
        }
        let a = samples[lo], b = samples[hi]
        let u = (stamp-a.time)/max(0.00001,b.time-a.time)
        return ((a.distance+(b.distance-a.distance)*u)/length,wet)
    }

    mutating func line(_ p: CGPoint, _ radius: CGFloat) {
        let step = samples.last.map { (p - $0.p).length } ?? 0
        if step < 0.01 && !samples.isEmpty { return }
        samples.append(Sample(p:p, radius:radius, distance:length+step))
    }

    mutating func curve(_ b: CGPoint, _ c: CGPoint, _ d: CGPoint, _ radius: CGFloat) {
        guard let start = samples.last else { return }
        let a = start.p
        let hull = (a-b).length + (b-c).length + (c-d).length
        let count = max(5, Int(hull / (hull<60 ? 0.48 : 1.15)))
        for i in 1...count {
            let t = CGFloat(i)/CGFloat(count), u = 1-t
            let p = a*(u*u*u) + b*(3*u*u*t) + c*(3*u*t*t) + d*(t*t*t)
            line(p, start.radius*u + radius*t)
        }
    }

    // Interpolate inside the final segment so the tip follows arc length.
    func prefix(_ fraction: CGFloat) -> Pour {
        if fraction >= 1 { return self }
        var part = Pour()
        let end = fraction * length
        for s in samples {
            if s.distance > end {
                if let a = part.samples.last {
                    let t = (end-a.distance)/(s.distance-a.distance)
                    part.line(a.p + (s.p-a.p)*t, a.radius + (s.radius-a.radius)*t)
                    let last = part.samples.count-1
                    part.samples[last].time = a.time+(s.time-a.time)*t
                    part.samples[last].limit = min(a.limit,s.limit)
                    if let v = a.branch, let w = s.branch {
                        part.samples[last].branch = v+(w-v)*t
                    }
                }
                break
            }
            part.samples.append(s)
        }
        return part
    }

    static func isCompact(_ r: CGRect, side: Bool) -> Bool {
        side ? r.height <= r.width * 1.08 : r.width < r.height * 1.16
    }

    // Mix two or three loops with overshooting tails.
    // Rotate the choices independently for each tile.
    static func corners(_ index: Int) -> [Int] {
        var rng = Brush(6439+index*1723)
        var kinds = [1,-1,0,rng.pick(0,1)<0.68 ? 0 : 1]
        for j in (1...3).reversed() {
            kinds.swapAt(j,Int(rng.pick(0,CGFloat(j+1))))
        }
        return kinds
    }

    // Use irregularly spaced changes of flow. A low-flow interval can
    // divide into a pair of strands on the outside of the main ribbon.
    mutating func finish(_ r: CGRect, side: Bool, index: Int, size: CGSize) {
        var rng = Brush(3973+index*1231)
        let scale = min(1.15,max(0.8,min(r.width,r.height)/60))
        let count = 2*max(3,Int(length/rng.pick(55,79)))
        var stops: [CGFloat] = [0]
        var levels: [CGFloat] = []
        for j in 0..<count {
            stops.append((stops.last ?? 0)+rng.pick(12,46))
            levels.append(j%2==0 ? rng.pick(0.16,0.54) : rng.pick(2.4,4.15))
        }
        levels.append(levels[0])
        let period = max(1,stops[count])
        let phase = rng.pick(0,period)
        for j in samples.indices {
            let s = samples[j]
            let pos = (s.distance/length*period+phase).truncatingRemainder(dividingBy:period)
            let k = min(count-1,max(0,(stops.firstIndex { $0>pos } ?? count)-1))
            let t = (pos-stops[k])/(stops[k+1]-stops[k])
            let eased = t*t*(3-2*t)
            let flow = levels[k]+(levels[k+1]-levels[k])*eased
            let wobble = 1 + 0.088*sin(phase+CGFloat(count)*6*CGFloat.pi*s.distance/length)
            let width = min(flow*scale*wobble,s.limit*0.94) * min(1,s.radius*2)
            samples[j].radius = width
        }
        let compact = Self.isCompact(r,side:side)
        let sides = side ? [0,2] : [1,3]
        let choice = Int(rng.pick(0,2))
        for (j,edge) in sides.enumerated() {
            if j != choice && rng.pick(0,1)<0.47 { continue }
            let sign: CGFloat = edge<2 ? -1 : 1
            let extent = side ? r.height : r.width
            let run = min(compact ? 30 : rng.pick(56,102),extent*0.57)
            let center = rng.pick(-0.17,0.17)*(extent-run)
            let depth = rng.pick(4.1,6.8)
            for i in samples.indices {
                let p = samples[i].p
                let offset = side ? p.y-r.midY : p.x-r.midX
                let normal = side ? p.x-r.midX : p.y-r.midY
                let t = (offset-center)/run+0.5
                guard normal*sign>0, t>0, t<1 else { continue }
                let room = side ? (sign<0 ? p.x : size.width-p.x) : (sign<0 ? p.y : size.height-p.y)
                let lift = sin(t*CGFloat.pi)
                let distance = min(depth,max(0,room-2.65))*lift*lift
                samples[i].branch = side ? CGPoint(x:sign*distance,y:0) : CGPoint(x:0,y:sign*distance)
                samples[i].radius *= 1-0.47*lift
            }
        }
        // Integrate travel time along the deposited stroke after splitting.
        for j in samples.indices.dropFirst() {
            let ds = samples[j].distance-samples[j-1].distance
            let weight = 0.74+0.11*(samples[j].radius+samples[j-1].radius)
            samples[j].time = samples[j-1].time + ds*weight
        }
    }

    // Each quarter starts and ends on an axis. Both passes through its
    // crossover have matching incoming and outgoing Bézier tangents.
    static func roundPour(_ r: CGRect, side: Bool, index: Int, size: CGSize) -> Pour {
        let center = CGPoint(x:r.midX, y:r.midY)
        let small = min(r.width,r.height)
        let safe = small*0.37 + 8.22
        let corners = corners(index)
        let availableX = min(center.x, size.width-center.x) - 3.25
        let availableY = min(center.y, size.height-center.y) - 2.48
        let rx = min(availableX, max(safe+(side ? 1.35 : 2.4), r.width/2 + (side ? -5.05 : 3.05)))
        let ry = min(availableY, max(safe+(side && r.height>r.width*0.91 ? 1.55 : 2.85), r.height/2 + (side ? -3.15 : 2.55)))
        let axes = [CGPoint(x:-rx,y:0),CGPoint(x:0,y:-ry),
                    CGPoint(x:rx,y:0),CGPoint(x:0,y:ry)]
        var rng = Brush(2153 + index*79)
        var path = Pour()
        path.line(center + axes[0], 2)
        for i in 0..<4 {
            let u = axes[i], v = axes[(i+1)%4]
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                let offset = u*x + v*y
                let tuck: CGFloat = side ? (r.height < r.width*0.91 ? 0.12 : 0.065) : 0
                let across = offset.x/max(1,rx)
                let along = offset.y/max(1,ry)
                let corner = max(0,min(1,(abs(across*along)-0.53)*3.6))
                let drawIn: CGFloat = side && r.height>r.width*0.91 ? 0.08*corner : 0
                return center + CGPoint(x:offset.x*(1-drawIn*along*along),y:offset.y*(1-tuck*across*across))
            }
            let skew = rng.pick(-0.024,0.024)
            let x = 0.746 + skew, y = 0.746 - skew
            let a = rng.pick(0.40,0.55), b = rng.pick(0.39,0.53)
            let cross = p(x,y)
            let far = rng.pick(0.92,0.99)
            let turn = rng.pick(0.845,0.915)
            if corners[i] == 0 {
                let tip = p(rng.pick(0.52,0.66),rng.pick(0.93,1))
                path.curve(p(1,0.36),p(0.88,0.65),cross,1)
                path.curve(p(x-0.09,y+0.07),p(0.62,0.88),tip,0.15)
                path.curve(p(0.59,0.89),p(0.31,1),p(0,1),2)
                continue
            }
            path.curve(p(1, rng.pick(0.31,0.38)), p(x+0.22*a,y-0.22), cross, 2)
            if corners[i] > 0 {
                path.curve(p(x-0.32*a,y+0.32), p(far-0.045,1.025), p(far,turn), 2)
                path.curve(p(far+0.045,2*turn-1.025), p(x+0.17,y-0.17*b), cross, 2)
            } else {
                path.curve(p(x+0.19,y-0.22),p(1.07,turn),p(far,0.935),2)
                path.curve(p(2*far-1.07,1.87-turn),p(x-0.14,y+0.21),cross,2)
            }
            path.curve(p(x-0.24,y+0.24*b), p(rng.pick(0.31,0.38),1), p(0,1), 2)
        }

        // Only the thickness responds to the gauge and bar margins.
        // Neither pressing nor fitting the dial changes the curve.
        for i in path.samples.indices {
            let s = path.samples[i], p = s.p
            let room = min(p.x-0.2,size.width-p.x-0.65,p.y-0.2,size.height-p.y-1.35)
            let limit = max(0.75,min(room,(p-center).length-safe,4.6))
            path.samples[i].limit = limit
        }
        path.finish(r,side:side,index:index,size:size)
        return path
    }

    // Work clockwise. Each corner has two local axes along its adjacent edges.
    static func ring(_ r: CGRect, side: Bool, index: Int, size: CGSize) -> Pour {
        if isCompact(r,side:side) {
            return roundPour(r,side:side,index:index,size:size)
        }
        let corners = corners(index)
        var ink = Pour()
        var rng = Brush(217+index*83)
        let small = min(r.width,r.height)
        let scale = min(1.35,max(0.65,small/60))
        let bounds = r.insetBy(dx:side ? 3.55 : -1.65, dy:side ? 2.3 : -1.35)
        let origins = [CGPoint(x:bounds.minX,y:bounds.minY),CGPoint(x:bounds.maxX,y:bounds.minY),
                       CGPoint(x:bounds.maxX,y:bounds.maxY),CGPoint(x:bounds.minX,y:bounds.maxY)]
        let axes = [CGPoint(x:1,y:0),CGPoint(x:0,y:1),CGPoint(x:-1,y:0),CGPoint(x:0,y:-1)]
        let phase = rng.pick(0,6.28)
        for i in 0..<4 {
            let x = axes[i], y = axes[(i+1)%4], origin = origins[i]
            let w = i%2 == 0 ? bounds.width : bounds.height
            let h = i%2 == 0 ? bounds.height : bounds.width
            let a = min(w*0.29,scale*rng.pick(10,23))
            let b = min(h*0.26,scale*rng.pick(8,19))
            func q(_ u: CGFloat, _ v: CGFloat) -> CGPoint { origin + x*(a*u) + y*(b*v) }
            let cross = q(0.50,0.49)
            if i == 0 { ink.line(cross,1) }
            else { ink.curve(q(0.05,1.13),q(0.31,0.91),cross,1) }
            if corners[i] == 0 {
                let tip = q(rng.pick(-0.15,0.05),rng.pick(0.08,0.35))
                ink.curve(q(0.43,0.32),q(0.3,0.27),tip,0.15)
            } else if corners[i] == 1 {
                ink.curve(q(1.49,-0.43),q(-0.25,-0.06),q(0.045,0.52),1)
                ink.curve(q(0.15,0.75),q(0.33,0.71),cross,1)
            } else {
                ink.curve(q(0.14,1.31),q(-0.35,0.03),q(0.29,0.03),1)
                ink.curve(q(0.69,0.03),q(0.91,0.32),cross,1)
            }
            let horizontal = i%2 == 0
            let margin = horizontal ? (side ? 3.1 : 6.96)*scale : (side ? 2.44*scale : -0.4)
            let amp = horizontal ? (side ? 1.1 : 2.95*scale) : (side ? 1.65*scale : 0.65)
            func point(_ d: CGFloat) -> CGPoint {
                let f = d*0.077 + phase + CGFloat(i)*2.7
                let wave = 0.68*sin(f) + 0.32*sin(f*1.9+0.37)
                return origin + x*d + y*(margin+wave*amp)
            }
            let reach = min(w*0.31,18*scale)
            let p = point(reach)
            ink.curve(q(0.81,0.39),p-x*(reach*0.23),p,1)
            let n = max(2, Int(w - 2*reach))
            for j in 1...n {
                let s = reach+(w-2*reach)*CGFloat(j)/CGFloat(n)
                ink.line(point(s),1)
            }
        }
        if let start = ink.samples.first {
            ink.curve(origins[0]+CGPoint(x:1,y:12*scale),start.p+CGPoint(x:-3*scale,y:4*scale),start.p,start.radius)
        }
        // Begin halfway up the left edge, away from a crossing.
        if let cut = ink.samples.indices.min(by: {
            (ink.samples[$0].p-CGPoint(x:r.minX,y:r.midY)).length < (ink.samples[$1].p-CGPoint(x:r.minX,y:r.midY)).length
        }) {
            var rotated = Pour()
            let center = CGPoint(x:r.midX,y:r.midY)
            for s in ink.samples[cut...] + ink.samples[...cut] {
                var p = s.p
                // Project the path around a rounded text area. The available
                // radius also bounds the moving pool and the pressure wave.
                let v = p-center
                let insetX = side ? min(9.15,r.width*0.13) : 1.25
                let insetY = side ? min(10,10*scale) : min(10,11*scale)
                let dx = max(0,abs(v.x)-r.width/2+insetX+6)
                let dy = max(0,abs(v.y)-r.height/2+insetY+6)
                let d = hypot(dx,dy)
                let clearance: CGFloat = side ? 2.55 : 3.2
                if d < 6+clearance && d>0 {
                    let normal = CGPoint(x:v.x<0 ? -dx : dx,y:v.y<0 ? -dy : dy)
                    p = p+normal*((6+clearance-d)/d)
                }
                var cap = max(clearance,d-6)
                p.x = max(2.7,min(size.width-3.1,p.x))
                p.y = max(2.8,min(size.height-2.6,p.y))
                let room = min(p.x,size.width-p.x-0.45,p.y,size.height-p.y-1.25)
                cap = min(cap,max(1,room-0.15))
                rotated.line(p,min(s.radius,cap*0.85))
                rotated.samples[rotated.samples.count-1].limit = cap
            }
            rotated.finish(r,side:side,index:index,size:size)
            return rotated
        }
        return ink
    }
}
