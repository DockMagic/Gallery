import DockMagicKit
import SwiftUI

struct Drift: View {
    let garden: Garden
    let front: Bool
    let c: SkinContext
    var body: some View {
        DMAnimation(c, fps: front ? 10 : 6) { t in
            Canvas { g, _ in
                garden.drawWind(g, time: t, front: front)
            }
        }
    }
}

struct Wind {
    let span: Double
    let breadth: Double
    let unit: Double
    let side: Bool
    let front: Bool

    var count: Int { max(2, min(front ? 14 : 24, Int(span / (unit * (front ? 105 : 64))))) }
    var speed: Double { (front ? 10.5 : 3.8) * unit }
    func position(_ i: Int, _ t: Double) -> CGPoint {
        let seed = Double(i) + (front ? 0.21 : 2.74)
        let lane = (Double(i) + 0.46 + 0.23 * cos(seed * 4)) / Double(count)
        let cycle = span + 14 * unit
        let along = cycle * fraction(lane + t * speed / cycle) - 7 * unit
        let phase = t * (front ? 0.78 : 0.38) + seed * 2.38
        let across = breadth * (0.50 + 0.28 * sin(phase) + 0.16 * cos(phase * 0.53 + seed))
        return side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
    }
}

struct Whirl {
    let center: CGPoint
    let rx: Double
    let ry: Double

    init?(_ garden: Garden) {
        guard let r = garden.focus, min(r.width, r.height) > 13 * garden.unit else { return nil }
        rx = min(r.width / 2, 26 * garden.unit)
        ry = min(r.height / 2, 26 * garden.unit)
        center = CGPoint(x: garden.side ? r.midX : r.maxX - rx,
                         y: garden.side ? r.minY + ry : r.midY)
    }

    func orbit(_ phase: Double, radius: Double) -> CGPoint {
        CGPoint(x: center.x + rx * (radius * cos(phase)),
                y: center.y + ry * (radius * sin(phase)))
    }

    // Passing petals curl in the same direction as the three at the rim.
    // Ease out at the boundary so a petal never jumps as it enters or leaves.
    func curl(_ point: CGPoint, time: Double) -> CGPoint {
        let x = (point.x - center.x) / rx
        let y = (point.y - center.y) / ry
        let distance = hypot(x, y)
        guard distance < 1.6 else { return point }
        let f = min(1, (1.6 - distance) / 0.8)
        let weight = f * f * (3 - 2 * f)
        let angle = atan2(y, x) + time * 1.5
        let p = orbit(angle, radius: 0.94 * tanh(distance * 2))
        return CGPoint(x: point.x + weight * (p.x - point.x),
                       y: point.y + weight * (p.y - point.y))
    }
}

extension Garden {
    func drawWind(_ g: GraphicsContext, time: Double, front: Bool) {
        let wind = Wind(span: span, breadth: breadth, unit: unit, side: side, front: front)
        let whirl = front ? Whirl(self) : nil
        for i in 0..<wind.count {
            let source = wind.position(i, time)
            let point = whirl?.curl(source, time: time) ?? source
            let phase = time * (front ? 1.02 : 0.46) + Double(i) * 2.1
            let length = unit * ((front ? 7.1 : 5.2) + cos(Double(i) * 6.8))
            let opacity = front ? clearance(point) : 0.31
            petal(g, at: point, length: length, angle: phase * 0.43 + 0.65 * sin(phase),
                  fold: 0.69 + 0.3 * cos(phase), color: i % 3 == 0 ? 0xe94a78 : 0xfa809d, alpha: opacity)
        }
        guard let whirl else { return }
        for j in 0..<3 {
            let phase = time * 1.5 + Double(j) * 1.97
            let radius = 1.0 + 0.065 * sin(phase * 2 + time)
            let p = whirl.orbit(phase, radius: radius)
            petal(g, at: p, length: (7.6 - Double(j) * 0.75) * unit, angle: phase + 1.15,
                  fold: 0.89, color: j == 1 ? 0xff7899 : 0xd93364, alpha: clearance(p), rim: true)
        }
    }

    func clearance(_ p: CGPoint) -> Double {
        for r in occupied where r.contains(p) {
            let d = min(p.x - r.minX, r.maxX - p.x, p.y - r.minY, r.maxY - p.y)
            return max(0.135, 0.92 - d / (3.25 * unit))
        }
        return 0.92
    }
}
