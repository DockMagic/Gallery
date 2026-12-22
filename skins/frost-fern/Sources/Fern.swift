import SwiftUI

struct FreezeCycle {
    // Start on a partially frozen pane, including when motion is reduced.
    let progress: CGFloat
    let opacity: CGFloat
    init(_ time: Double) {
        let phase = (time + 108).truncatingRemainder(dividingBy: 204)
        progress = min(1, phase / 180)
        let melt = max(0, (phase - 180) / 24)
        opacity = 1 - melt * melt * (3 - 2 * melt)
    }
}

private extension CGPoint {
    static func + (a: Self, b: Self) -> Self { Self(x: a.x + b.x, y: a.y + b.y) }
    static func * (p: Self, k: CGFloat) -> Self { Self(x: p.x * k, y: p.y * k) }
    var normal: Self { Self(x: -y, y: x) }
}

struct Fern {
    struct Needle {
        let base, vector, halfWidth: CGPoint
        let birth, duration, taper: CGFloat

        func add(to path: inout Path, growth: CGFloat) {
            let fraction = min(1, (growth - birth) / duration)
            guard fraction > 0 else { return }
            let width = halfWidth * min(1, 3 * fraction)
            path.move(to: base + width)
            let tip = base + vector * fraction
            let endWidth = width * (1 - (1-taper) * fraction)
            path.addLine(to: tip + endWidth)
            path.addLine(to: tip + endWidth * -1)
            path.addLine(to: base + width * -1)
            path.closeSubpath()
        }
    }

    let needles: [Needle]
    let full: Path
    let delay: CGFloat
    let duration: CGFloat

    func growth(at cycle: FreezeCycle) -> CGFloat {
        min(1, max(0, (cycle.progress - delay) / duration))
    }

    func append(to path: inout Path, cycle: FreezeCycle) {
        let amount = growth(at: cycle)
        if amount == 1 { path.addPath(full) }
        else if amount > 0 {
            for needle in needles { needle.add(to: &path, growth: amount) }
        }
    }

    // Sweep a tapering rib along a changing tangent. Junctions are anchored
    // to the actual rib segments and inherit their arrival times.
    init?(root: CGPoint, vector: CGPoint, bounds: CGRect, seed: CGFloat,
          inward: CGPoint? = nil, delay: CGFloat = 0, finish: CGFloat = 1) {
        let length = hypot(vector.x, vector.y)
        guard length > 0, bounds.width > 0, bounds.height > 0 else { return nil }
        let axis = vector * (1 / length)
        let turns: CGFloat = sin(seed * 13.41) > 0 ? 1 : -1
        let sweep = 0.32 + 0.29 * sin(4.21*seed)
        let curl = (0.45 + 1.55 * pow(cos(seed*2.73), 2)) * turns
        let count = min(25, max(7, Int(length / 3.05)))
        let stride = length / CGFloat(count)
        let width = min(1.72, 0.99 + length * 0.009)
        var parts = [Needle]()
        func rotate(_ unit: CGPoint, _ angle: CGFloat) -> CGPoint {
            unit * cos(angle) + unit.normal * sin(angle)
        }
        func depth(_ point: CGPoint) -> CGFloat {
            guard let inward else { return length }
            return (point.x-root.x)*inward.x + (point.y-root.y)*inward.y
        }
        func blade(_ p: CGPoint, _ v: CGPoint, _ w: CGFloat, _ start: CGFloat,
                   _ duration: CGFloat, taper: CGFloat = 0) {
            let side = v.normal * (w * 0.5 / hypot(v.x, v.y))
            parts.append(Needle(base: p, vector: v, halfWidth: side, birth: start,
                                duration: duration, taper: taper))
        }
        var p = root
        for i in 0..<count {
            let u = CGFloat(i) / CGFloat(count)
            let step = 1 / CGFloat(count)
            let twist = sweep * sin(5.6*u) * turns + curl * pow(u, 4)
            var tangent = rotate(axis, twist)
            // Ease shallow fronds away from the glass rim as their tips turn.
            if let inward, depth(p + tangent * stride) < min(4, length*u*0.12) {
                tangent = tangent + inward * (1.13 + 0.24*cos(seed))
                tangent = tangent * (1 / hypot(tangent.x,tangent.y))
            }
            let span = tangent * stride
            let rib = width * (1 - 0.72*u)
            blade(p, span, rib, u, step, taper: i+1 == count ? 0 : 0.94)

            // Unequal, sweeping pinnae with finer combs on the outer curve.
            for sign: CGFloat in [-1, 1] {
                let phase = seed * 1.37 + CGFloat(i)*2.31 + sign*1.92
                if sin(phase*1.32) < -0.935 || u > 0.91 { continue }
                let at = 0.48 + 0.31*cos(phase)
                let birth = u + at*step
                let start = p + span * at
                let angle = (0.74 + 0.31*sin(phase) - 0.17*u) * sign
                let branch = rotate(tangent, angle)
                var reach = length * (0.235 + 0.10*sin(phase*1.7) + 0.055*cos(phase))
                reach = min(reach, length * (1-birth) * 0.86)
                let drop = depth(start) - depth(start + branch)
                if drop > 0 { reach = min(reach, depth(start) / drop) }
                guard reach > 1.8 else { continue }
                let time = min(1-birth, 1.1*reach/length)
                let thickness = min(1.20, 0.69 + reach*0.04)
                if reach < 6 {
                    blade(start, branch * reach, thickness, birth, time)
                    continue
                }
                let segments = min(6, max(3, Int(reach/4)))
                var joint = start
                for j in 0..<segments {
                    let t = CGFloat(j) / CGFloat(segments)
                    let d = time / CGFloat(segments)
                    let ray = rotate(branch, -sign*t*(0.43+0.33*cos(phase)))
                    let v = ray * (reach / CGFloat(segments))
                    let moment = birth + t*time
                    if depth(joint+v) < 0 { break }
                    blade(joint, v, thickness*(1-0.62*t), moment, d,
                          taper: j+1 == segments ? 0 : 0.76)
                    let fork = rotate(ray, sign*0.79) * (reach * (0.30 - 0.23*t))
                    let foot = joint + v * 0.35
                    if depth(foot + fork) > 0 && j+1 < segments {
                        blade(foot, fork, 0.81, moment+d*0.35, min(d*1.4,time*0.29))
                    }
                    joint = joint + v
                }
            }
            p = p + span
        }
        var outline = Path()
        for n in parts { n.add(to: &outline, growth: 1) }
        let box = outline.boundingRect
        let scale = min(1, bounds.width / box.width, bounds.height / box.height)
        guard length * scale >= 13 else { return nil }
        let dx = max(bounds.minX - box.minX*scale, min(root.x*(1-scale), bounds.maxX - box.maxX*scale))
        let dy = max(bounds.minY - box.minY*scale, min(root.y*(1-scale), bounds.maxY - box.maxY*scale))
        let offset = CGPoint(x: dx, y: dy)
        self.needles = parts.map {
            Needle(base: $0.base * scale + offset, vector: $0.vector * scale,
                   halfWidth: $0.halfWidth * scale, birth: $0.birth, duration: $0.duration, taper: $0.taper)
        }
        self.full = outline.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: dx, ty: dy))
        self.delay = delay
        self.duration = finish - delay
    }
}
