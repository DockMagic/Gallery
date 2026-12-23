import SwiftUI

// All distances along the outside seam are in points, increasing clockwise.
struct PeltRandom {
    private var state: UInt64
    init(_ seed: Int) { state = UInt64(truncatingIfNeeded: seed) &+ 901 }
    mutating func unit() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 32) / 4294967296
    }
}

struct CrossSection {
    var outer: CGPoint
    var inner: CGPoint
    func at(_ depth: CGFloat) -> CGPoint {
        CGPoint(x: outer.x + (inner.x - outer.x) * depth,
                y: outer.y + (inner.y - outer.y) * depth)
    }
}

struct FurTrack {
    let outside, face: CGRect
    let radius, faceRadius, length: CGFloat
    let followsCurve: Bool

    init(tile t: CGRect, side: Bool, bar: CGSize) {
        followsCurve = side || t.width <= t.height * 1.42
        let d = min(t.width, t.height)
        let wide = !side && t.width > t.height * 1.42
        let dx = side ? min(2.25, max(0, t.minX - 1)) : 3.25
        let dy = side ? 1.98 : min(4.4, max(0, t.minY - 1))
        outside = t.insetBy(dx: -dx, dy: -dy)
            .intersection(CGRect(origin: .zero, size: bar).insetBy(dx: 0.7, dy: 0.7))
        let gauge = min(d * 0.38, side ? 19.8 : 24) + 8
        if wide {
            face = t.insetBy(dx: -0.25, dy: min(7.8, d * 0.145))
            faceRadius = min(8, d * 0.15)
        } else {
            let x = side ? min(t.width * (t.height > t.width * 1.1 ? 0.072 : 0.105), max(0, t.width / 2 - gauge)) : 0
            let y = min(t.height * 0.116, max(0, t.height / 2 - gauge))
            let w = min(outside.width - 1.5, max(t.width - x * 2, gauge * 2))
            let h = min(outside.height - (d < 46 ? 0.5 : 0.8), max(t.height - y * 2, gauge * 2))
            face = CGRect(x: t.midX - w / 2, y: t.midY - h / 2, width: w, height: h)
            faceRadius = min(w, h) * (side && t.height > t.width * 0.94 ? 0.28 : 0.45)
        }
        radius = min(min(outside.width, outside.height) * 0.245, side ? 18 : 17)
        length = 2 * (outside.width + outside.height) + (2 * .pi - 8) * radius
    }

    func section(_ distance: CGFloat) -> CrossSection {
        var s = distance.truncatingRemainder(dividingBy: length)
        if s < 0 { s += length }
        let horizontal = outside.width - 2 * radius
        let vertical = outside.height - 2 * radius
        let bend = radius * .pi / 2
        let half = length / 2
        let flip = s >= half
        if flip { s -= half }
        // Match straights and bends by fraction, preserving the protected face.
        func point(_ box: CGRect, _ r: CGFloat) -> CGPoint {
            let p: CGPoint
            if s < horizontal {
                p = CGPoint(x: box.minX + r + (box.width - 2*r) * (s / horizontal), y: box.minY)
            } else if s < horizontal + bend {
                let a = (s - horizontal) / radius
                p = CGPoint(x: box.maxX - r + r * sin(a), y: box.minY + r - r * cos(a))
            } else if s < horizontal + bend + vertical {
                let f = (s - horizontal - bend) / vertical
                p = CGPoint(x: box.maxX, y: box.minY + r + (box.height - 2*r) * f)
            } else {
                let a = (s - horizontal - bend - vertical) / radius
                p = CGPoint(x: box.maxX - r + r * cos(a), y: box.maxY - r + r * sin(a))
            }
            return flip ? CGPoint(x: 2*box.midX - p.x, y: 2*box.midY - p.y) : p
        }
        let outer = point(outside, radius)
        if !followsCurve {
            return CrossSection(outer: outer, inner: point(face, faceRadius))
        }
        // On compact faces the inner curve can be nearly circular. Intersect
        // the ray from the centre with a straight side or the corner circle.
        let x = outer.x - face.midX
        let y = outer.y - face.midY
        let dx = abs(x), dy = abs(y)
        let a = face.width / 2, b = face.height / 2
        let u = a - faceRadius, v = b - faceRadius
        let scale: CGFloat
        if dy * a <= dx * v && dx > 0 {
            scale = a / dx
        } else if dx * b <= dy * u && dy > 0 {
            scale = b / dy
        } else {
            let dot = dx * u + dy * v
            let cross = dx * v - dy * u
            let norm = max(0.0001, x*x + y*y)
            let delta = max(0, norm * faceRadius * faceRadius - cross * cross)
            scale = (dot + sqrt(delta)) / norm
        }
        let inner = CGPoint(x: face.midX + x * scale, y: face.midY + y * scale)
        return CrossSection(outer: outer, inner: inner)
    }

    func patches(seed: Int, phase: CGFloat, pressure: CGFloat) -> [ClosedRange<CGFloat>] {
        var rng = PeltRandom(seed)
        let shift = length * phase / 8 + pressure * 7
        let halfBend = radius * .pi / 4
        let nx = max(1, Int(((outside.width - 2*radius + 2*halfBend) / 61).rounded()))
        let ny = max(1, Int(((outside.height - 2*radius + 2*halfBend) / 61).rounded()))
        var cuts = [CGFloat]()
        var base = -halfBend
        for edge in 0..<4 {
            let count = edge % 2 == 0 ? nx : ny
            let span = ((edge % 2 == 0 ? outside.width : outside.height) - 2*radius + 2*halfBend)
            for k in 0..<count {
                let fraction = (CGFloat(k) + 0.335 + rng.unit() * 0.32) / CGFloat(count)
                cuts.append(base + fraction * span)
            }
            base += span
        }
        let close = pow(phase, 1.72)
        let gaps = cuts.indices.map { i -> CGFloat in
            let before = i > 0 ? cuts[i-1] : cuts[cuts.count-1] - length
            let after = i+1 < cuts.count ? cuts[i+1] : cuts[0] + length
            let room = min(cuts[i]-before, after-cuts[i])
            let open = (length / CGFloat(cuts.count)) * (0.31 + 0.26 * rng.unit())
            return (min(open, room * 0.66) * (1 - close) - 3.5 * close) * 0.5
        }
        return cuts.indices.map { i in
            let j = (i + 1) % cuts.count
            let a = cuts[i] + shift + gaps[i]
            let b = cuts[j] + shift - gaps[j] + (j == 0 ? length : 0)
            return a...max(a+1, b)
        }
    }
}
