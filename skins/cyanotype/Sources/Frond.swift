import SwiftUI

/// A leaf in firm contact with the paper prints white. Lifted sections
/// let the sun through, leaving a paler, less distinct blue impression.
struct FernPrint {
    var white = Path()
    var lifted = Path()

    var outline: Path {
        var path = white
        path.addPath(lifted)
        return path
    }

    func draw(in g: GraphicsContext) {
        let haze = Color(red: 0.53, green: 0.84, blue: 1)
        g.stroke(white, with: .color(haze.opacity(0.26)), style: StrokeStyle(lineWidth: 1.22, lineJoin: .round))
        g.stroke(lifted, with: .color(haze.opacity(0.14)), style: StrokeStyle(lineWidth: 1.9, lineJoin: .round))
        g.fill(lifted, with: .color(Color(red: 0.86, green: 0.96, blue: 1).opacity(0.53)))
        g.fill(white, with: .color(.white.opacity(0.98)))
    }
}

struct FernBorder {
    let length: CGFloat
    let breadth: CGFloat
    let depth: CGFloat
    let compact: Bool
    let seed: UInt64

    var count: Int { !compact && length > 14 * depth ? 3 : 2 }

    func impression() -> FernPrint {
        var rng = PrintRandom(seed: seed)
        let mirror = rng.next() < 0.5 && (compact || length > 1.65 * breadth)
        let splitBelow = rng.next() < 0.5
        var result = FernPrint()
        for lower in [false, true] {
            let reverse = lower != mirror
            func place(_ span: CGFloat, fromRight: Bool, small: Bool = false) {
                let transform = CGAffineTransform(a: fromRight ? -1 : 1, b: 0, c: 0,
                                                  d: lower ? -1 : 1, tx: fromRight ? length : 0,
                                                  ty: lower ? breadth : 0)
                let shoot = frond(span: span, small: small, rng: &rng)
                result.white.addPath(shoot.white, transform: transform)
                result.lifted.addPath(shoot.lifted, transform: transform)
            }
            if count == 3 && lower == splitBelow {
                let split = rng.between(0.42, 0.56)
                place(length * split, fromRight: reverse)
                place(length * (0.84 - split), fromRight: !reverse, small: true)
            } else {
                let fraction = compact ? rng.between(0.77, 0.89) : rng.between(0.69, 0.89)
                place(length * fraction, fromRight: reverse)
            }
        }
        return result
    }

    private func frond(span: CGFloat, small: Bool, rng: inout PrintRandom) -> FernPrint {
        let scale = min(1.45, max(0.74, breadth / 65))
        let sideInset = compact ? min(depth * 0.48, length * 0.053) : rng.between(0.12, 1.1)
        let upperInset = depth * rng.between(0.39, 0.51)
        let bend = compact ? min(length, breadth) * 0.297 : depth * rng.between(0.83, 1.26)
        let radius = min(bend, span * 0.42)
        let shoulder = compact ? rng.between(0.69, 0.79) : (small ? 0.23 : rng.between(0.36, 0.455))
        let stalk = max(0, breadth * shoulder - radius - upperInset)
        let arc = radius * .pi / 2
        let turnEnd = stalk + arc
        let curl = !compact && !small && rng.next() < 0.57
        let curlRadius = curl ? depth * 0.34 : 0
        let run = max(1, span - sideInset - radius - curlRadius)
        let total = turnEnd + run
        let direction: CGFloat = rng.next() < 0.5 ? -1 : 1
        let shift = direction * depth * (curl ? 0.34 : rng.between(0.14, 0.32))
        let bow = -direction * rng.between(0.14, 0.28) * depth
        let undulation = min(1, run / 120) * rng.between(-0.13, 0.13) * depth

        // s runs along the midrib. n moves to the two sides of the same
        // cross section, keeping pairs attached through the quarter turn.
        func point(_ distance: CGFloat, _ n: CGFloat = 0) -> CGPoint {
            // The first leaflet can curve back past a very short or absent stalk.
            let s = max(0, distance)
            if s < stalk {
                let t = 1 - s / stalk
                return CGPoint(x: sideInset + n + 0.86 * t * t, y: upperInset + radius + stalk - s)
            }
            if s < turnEnd {
                let theta = (s - stalk) / radius
                return CGPoint(x: sideInset + radius - (radius - n) * cos(theta),
                               y: upperInset + radius - (radius - n) * sin(theta))
            }
            let t = unit((s - turnEnd) / run)
            let flex = sin(.pi * t)
            let arch = (bow + undulation * sin(7 * t)) * flex * flex
            return CGPoint(x: sideInset + radius + run * t,
                           y: upperInset + n + shift * t*t*(3-2*t) + arch)
        }

        var imprint = FernPrint()
        var midrib = Path()
        let steps = max(32, Int(total / 2))
        func ribWidth(_ t: CGFloat) -> CGFloat { scale * (0.8 - 0.56 * t) }
        midrib.move(to: point(0, -ribWidth(0)))
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            midrib.addLine(to: point(t * total, -ribWidth(t)))
        }
        for i in (0...steps).reversed() {
            let t = CGFloat(i) / CGFloat(steps)
            midrib.addLine(to: point(t * total, ribWidth(t)))
        }
        midrib.closeSubpath()
        imprint.white.addPath(midrib)
        if curl {
            var tip = Path()
            let end = point(total)
            tip.move(to: end)
            for k in 1...36 {
                let t = CGFloat(k) / 36
                let a = t * .pi * 2.18
                let r = curlRadius * (1 - 0.82 * t)
                tip.addLine(to: CGPoint(x: end.x + r * sin(a),
                                        y: end.y - direction * (curlRadius - r * cos(a))))
            }
            imprint.white.addPath(tip.strokedPath(StrokeStyle(lineWidth: scale * 1.12, lineCap: .round)))
        }

        // Full-sized paired pinnae around the shoulder, progressively shorter
        // and closer together towards the tip. Partial exposure is local to
        // groups of pinnae on a single side of the frond.
        let pitch = scale * (compact ? rng.between(4.45, 4.96) : rng.between(4.8, 5.65))
        let lean = rng.between(3.1, 5.1)
        let peak = stalk + arc * 0.48
        let liftedCenter = rng.between(0.32, 0.77)
        let liftedSide: CGFloat = rng.next() < 0.5 ? 1 : -1
        var s = max(2, stalk * 0.14)
        while s < total - 2.5 * scale {
            let t = unit((s - peak) / max(1, total - peak))
            let taper = 1 - 0.87 * pow(t, 1.98)
            let gap = pitch * (1 - 0.4 * t) * rng.between(0.89, 1.11)
            let arcPosition = unit((s - stalk) / arc)
            let corner = sin(.pi * arcPosition)
            for sign: CGFloat in [-1, 1] {
                let base = s + (sign > 0 ? gap * 0.11 : 0)
                let vertical = sign > 0 ? (compact ? depth - sideInset : 3.4 - sideInset) : sideInset + 3.1
                let mid = point(base).y
                let horizontal = sign > 0 ? depth - upperInset : upperInset + 1.1
                let width = vertical + (horizontal - vertical) * arcPosition
                let extra = corner * (compact ? 3.6 : 1.25) * scale
                let space = sign > 0 ? depth - mid : mid + 1.1
                let reach = (width + extra) * taper * rng.between(0.92, 1.07)
                let spread = base < turnEnd ? reach : min(reach, max(0.5, space))
                let slant = lean + 1.76 * sin(4.4 * t) + t * 0.54
                let advance = min(total - base, scale * slant * (1 - t * 0.25))
                let thickness = gap * (sign > 0 ? 0.55 : 0.61) * (1 - 0.24 * t)
                func leaf(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
                    point(base + along * advance + across * thickness, sign * (spread * along - across * thickness * 0.35))
                }
                var pinna = Path()
                pinna.move(to: leaf(0, 0))
                // A slender, slightly sickled blade with a pointed apex.
                pinna.addCurve(to: leaf(1, 0), control1: leaf(0.25, -1.24), control2: leaf(0.84, -0.69))
                pinna.addCurve(to: leaf(0, 0), control1: leaf(0.70, 0.02), control2: leaf(0.21, 0.49))
                pinna.closeSubpath()
                if (sign == liftedSide && abs(t - liftedCenter) < 0.135) || (t > 0.89 && sign != liftedSide) {
                    imprint.lifted.addPath(pinna)
                } else {
                    imprint.white.addPath(pinna)
                }
            }
            s += gap
        }
        return imprint
    }
}
