import SwiftUI

struct Strand {
    let path: Path
    let start, end: CGPoint
}

extension Loom {
    func halo(at pos: CGPoint, size: CGFloat) -> CGFloat {
        max(0.01, min(pos.x, pos.y, length - pos.x, span - pos.y, size))
    }

    // The inner filaments dive farthest into the spaces between lenses.
    func strand(_ u: CGFloat, _ n: Int, _ lower: Bool, padding: CGFloat = 0.5) -> Strand {
        let h = shoulder
        let seed = lower ? n + 183 : n
        // Reserve room for the entire jacket, including its rounded caps.
        let margin = padding * scale
        func point(_ x: CGFloat, _ depth: CGFloat) -> CGPoint {
            let d = min(span - margin, max(margin, depth))
            return pt(max(margin, min(length - margin, x)), lower ? span - d : d)
        }
        func edge(_ i: Int) -> CGFloat {
            let phase = CGFloat(i) * 2.13 + (lower ? 2.5 : 0)
            let drift = sin(u * 9 + phase) * 0.12 + (noise(seed + i * 53) - 0.5) * 0.036
            return max(1.25, (0.13 + u * 0.79 + drift) * h)
        }
        func knot(_ i: Int) -> CGFloat {
            let amount = 0.49 + noise(i * 47 + (lower ? 2 : 3)) * 0.11
            return edge(i) + pow(u, 1.7) * (span * amount - h * 0.86)
        }
        let left = min(0.23 * length, (1.4 + 8 * noise(seed + 41)) * scale)
        let right = min(0.23 * length, (1.6 + (side ? 10 : 18) * noise(seed + 96)) * scale)
        let a = point(left, 1.8 + (span * 0.51 - 3) * u + noise(seed) * 1.2)
        let b = point(length - right, 1.8 + (span * 0.51 - 3) * (0.74 * u + 0.26 * noise(seed + 7)))
        var p = Path()
        p.move(to: a)
        var x = a.x
        for (i, tile) in tiles.enumerated() {
            let next = i + 1 < tiles.count ? (tile.maxX + tiles[i + 1].minX) * 0.5 : min(length - right, tile.maxX + span * 0.16)
            let d = edge(i)
            let e = edge(i + 1)
            let reach = min((next - x) * 0.43, span * (0.42 + 0.16 * u + 0.26 * noise(i + 3)))
            let first = x + reach
            let last = next - reach
            let curl = reach * (0.07 + 0.20 * (1 - u))
            let from = i == 0 ? (lower ? span - a.y : a.y) : knot(i)
            p.addCurve(to: point(first, d), control1: point(x + curl, from), control2: point(first - reach * 0.57, d))
            let arch = sin(u * 7 + CGFloat(i) * 3.7 + (lower ? 1.9 : 0)) * h * 0.88
            let run = last - first
            if run > span * 0.8 {
                let bend = h * (0.48 + sin(u * 5.7 + CGFloat(i) * 1.9) * 0.32)
                let half = first + run * 0.49
                p.addCurve(to: point(half, bend), control1: point(first + run * 0.22, d), control2: point(half - run * 0.20, max(1.2, bend + arch * 0.44)))
                p.addCurve(to: point(last, e), control1: point(half + run * 0.2, max(1.2, bend - arch * 0.44)), control2: point(last - run * 0.22, e))
            } else {
                p.addCurve(to: point(last, e), control1: point(first + run * 0.38, max(1.2, d + arch * 0.36)), control2: point(last - run * 0.28, max(1.2, e - arch * 0.36)))
            }
            p.addCurve(to: point(next, knot(i + 1)), control1: point(last + reach * 0.58, e), control2: point(next - curl, knot(i + 1)))
            x = next
        }
        let reach = b.x - x
        let depth = tiles.isEmpty ? span * 0.5 * u : knot(tiles.count)
        p.addCurve(to: b, control1: point(x + reach * 0.31, depth), control2: point(x + reach * 0.62, 1.6 + u * span * 0.38))
        return Strand(path: p, start: a, end: b)
    }

    func pulseRail(_ lower: Bool) -> Strand {
        strand(0.45, 49, lower, padding: 3.8)
    }

    func strands(_ g: inout GraphicsContext, _ lower: Bool) {
        let hues = lower ? [0x3a34ff, 0xba2bff, 0x454cff, 0x00ffcf, 0xdd54ff] : [0xa025ff, 0x3655ff, 0x25faff, 0x792afe, 0xf462ff]
        let colors = hues.map { Color(rgb: $0) }
        var glow = g
        glow.blendMode = .plusLighter
        // Group the fine cores into wider sheaves with their own soft jackets.
        for i in 0..<5 {
            let u = (CGFloat(i) + 0.46) / 5
            let width = min(5 + u * 3, 1 + u * 14)
            let wire = strand(u, i * 22 + 8, lower, padding: width / 2)
            glow.line(wire.path, width * scale, colors[i].opacity(0.105))
        }
        var tips: [(CGPoint, Color, CGFloat)] = []
        for n in 0..<110 {
            let band = n / 22
            let id = n + (lower ? 319 : 13)
            let u = (CGFloat(n) + noise(id)) / 110
            let wire = n == 49 ? pulseRail(lower) : strand(u, n, lower)
            let hue = colors[band]
            let core = n%22 == 9 || n%22 == 14
            let bright = (n%22 >= 6 && n%22 <= 15)
            let alpha = core ? 0.39 : (bright ? 0.22 : 0.068) * (0.6 + noise(id + 4))
            let tint = core ? Color(rgb: 0xccfaff) : hue
            let count = max(5, Int(length / 62))
            let tones = (0...count).map { j -> Color in
                let z = noise(j * 113 + band * 63 + (lower ? 5 : 7))
                let amount = z < 0.25 ? 0.19 : z
                return tint.opacity(alpha * amount)
            }
            let width = (core ? 0.67 : 0.31 + noise(id + 2) * 0.38) * scale
            glow.stroke(wire.path, with: .linearGradient(Gradient(colors: tones), startPoint: .zero, endPoint: pt(length, 0)), lineWidth: width)
            if n%9 == 1 {
                let size = (0.69 + noise(id + 17) * 0.86) * scale
                let lamp = n%5 == 0 ? lime : hue
                tips.append((wire.start, lamp, size))
                tips.append((wire.end, lamp, size))
            }
        }
        // Bright caustics follow selected glass cores all the way through a split.
        for band in 0..<3 {
            let n = [21, 55, 85][band]
            let width: CGFloat = band == 0 ? 2.3 : 4.4
            let wire = strand(CGFloat(n) / 110, n, lower, padding: width / 2)
            let count = max(4, Int(length / 34))
            let tones = (0...count).map { j -> Color in
                let v = noise(j * 5 + band * 116 + (lower ? 8 : 90))
                if v > 0.88 { return (band == 2 ? lime : Color(rgb: 0x86edff)).opacity(0.82) }
                return colors[band * 2].opacity(v * 0.95)
            }
            let paint = GraphicsContext.Shading.linearGradient(Gradient(colors: tones), startPoint: .zero, endPoint: pt(length, 0))
            glow.opacity = 0.26
            glow.stroke(wire.path, with: paint, lineWidth: width * scale)
            glow.opacity = 1
            glow.stroke(wire.path, with: paint, lineWidth: 1.15 * scale)
        }
        for (pos, hue, r) in tips {
            glow.flare(pos, halo(at: pos, size: 3.7 * r), hue, 0.76)
            glow.flare(pos, halo(at: pos, size: 1.65 * r), .white, 0.94)
        }
    }
}
