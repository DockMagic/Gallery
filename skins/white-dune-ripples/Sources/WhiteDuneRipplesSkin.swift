import DockMagicKit
import SwiftUI

struct WhiteDuneRipplesSkin: DockSkin {
    let id = "white-dune-ripples"
    let name = "White Dune Ripples"

    var colors: SkinColors {
        SkinColors(hover: Dune.blue.opacity(0.15), pressed: Dune.blue.opacity(0.28),
                   selected: Dune.blue.opacity(0.10), text: Dune.ink,
                   secondaryText: Dune.secondary, separator: Dune.secondary.opacity(0.38))
    }

    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let depth = side ? c.size.width : c.size.height
        let index = c.pressedIndex ?? c.hoveredIndex
        let focus = index.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }

        ZStack {
            Canvas { g, _ in
                var sand = g
                Dune.orient(&sand, edge: c.edge, depth: depth)
                Dune.surface(&sand, length: length, depth: depth)
                if let focus {
                    Dune.imprint(&g, tile: focus, depth: depth)
                }
            }
            DMAnimation(c, fps: 10) { time in
                Canvas { g, _ in
                    if let phase = Dune.gust(time) {
                        Dune.orient(&g, edge: c.edge, depth: depth)
                        Dune.wind(&g, length: length, phase: phase)
                    }
                }
            }
        }
    }
}

enum Dune {
    static let ink = Color(red: 0.14, green: 0.16, blue: 0.18)
    static let secondary = Color(red: 0.26, green: 0.30, blue: 0.34)
    static let blue = Color(red: 0.38, green: 0.62, blue: 0.78)
    static let shade = Color(red: 0.44, green: 0.63, blue: 0.77)
    static let sand = Color(red: 0.965, green: 0.98, blue: 0.99)

    static func orient(_ g: inout GraphicsContext, edge: DockEdge, depth: CGFloat) {
        if edge == .bottom { return }
        if edge == .left { g.translateBy(x: depth, y: 0) }
        g.rotate(by: .degrees(90))
        if edge == .right { g.scaleBy(x: 1, y: -1) }
    }

    static func spacing(_ depth: CGFloat) -> CGFloat { min(15, max(8, depth * 0.155)) }

    static func surface(_ g: inout GraphicsContext, length: CGFloat, depth: CGFloat) {
        let step = spacing(depth)
        let base = Gradient(colors: [Color(red: 0.85, green: 0.915, blue: 0.96), sand, .white, sand, Color(red: 0.88, green: 0.93, blue: 0.97)])
        let bounds = Path(CGRect(x: 0, y: 0, width: length, height: depth))
        g.fill(bounds, with: .color(.white))
        g.fill(bounds, with: .linearGradient(base, startPoint: .zero, endPoint: CGPoint(x: 0, y: depth)))
        // Adjacent crests share a slowly changing bend, with a narrow lee shadow.
        for i in -16...Int(length / step) + 16 {
            let n = CGFloat(i)
            let x = step * (n + 0.56 * sin(n * 0.39) + 0.12 * sin(n * 1.31))
            let tilt = 0.64 + 0.24 * cos(n * 0.24)
            let bend = step * (1.05 + 0.72 * sin(n * 0.32))
            var crest = Path()
            crest.move(to: CGPoint(x: x, y: -5))
            crest.addCurve(to: CGPoint(x: x - depth * tilt, y: depth + 5),
                           control1: CGPoint(x: x - depth * tilt * 0.45 - bend, y: depth * 0.38),
                           control2: CGPoint(x: x - depth * tilt * 0.48 + bend, y: depth * 0.61))
            for (offset, width, alpha) in [(0.17,0.49,0.09),(0.10,0.28,0.11),(0.05,0.13,0.16)] {
                var lee = g
                lee.translateBy(x: step * offset, y: 0)
                lee.stroke(crest, with: .color(shade.opacity(alpha)), lineWidth: step * width)
            }
            var sun = g
            sun.translateBy(x: -step * 0.08, y: 0)
            sun.stroke(crest, with: .color(.white), lineWidth: step * 0.15)
        }
        let haze = Gradient(colors: [.white.opacity(0), .white.opacity(0.57), .white.opacity(0.73), .white.opacity(0.47), .white.opacity(0)])
        g.fill(bounds, with: .linearGradient(haze, startPoint: .zero, endPoint: CGPoint(x: 0, y: depth)))
    }

    static func imprint(_ g: inout GraphicsContext, tile: CGRect, depth: CGFloat) {
        let r = max(tile.width, tile.height) / 2
        guard r > 0, depth > 0 else { return }
        g.translateBy(x: tile.midX, y: tile.midY)
        let step = spacing(depth) * 0.68
        let rx = max(depth * 0.50, tile.width * 0.54)
        let ry = max(depth * 0.50, tile.height * 0.54)
        let wash = Gradient(stops: [.init(color: Color(red: 0.83, green: 0.915, blue: 0.97), location: 0),
                                    .init(color: sand, location: 0.46),
                                    .init(color: sand.opacity(0), location: 1)])
        var field = g
        field.scaleBy(x: rx, y: ry)
        field.fill(Path(CGRect(x: -2, y: -2, width: 4, height: 4)),
                   with: .radialGradient(wash, center: .zero, startRadius: 0, endRadius: 1.7))
        for i in -3...4 {
            let d = CGFloat(i) * step
            let w = rx + d, h = ry + d
            guard min(w,h) > 2 else { continue }
            let power = 1 - Double(abs(i)) * 0.19
            let ring = Path(ellipseIn: CGRect(x: -w, y: -h, width: 2*w, height: 2*h))
            g.stroke(ring, with: .color(shade.opacity(0.21 * power)), lineWidth: step * 0.53)
            g.stroke(ring, with: .color(blue.opacity(0.39 * power)), lineWidth: step * 0.20)
            let rim = ring.applying(CGAffineTransform(translationX: 0, y: -step * 0.21))
            g.stroke(rim, with: .color(.white.opacity(power)), lineWidth: step * 0.20)
        }
    }

    static func gust(_ time: Double) -> Double? {
        let t = time.truncatingRemainder(dividingBy: 24)
        return t >= 4 && t < 12 ? (t - 4) / 8 : nil
    }

    static func wind(_ g: inout GraphicsContext, length: CGFloat, phase: Double) {
        let span = min(310, length * 0.65)
        let x = (length + span) * phase - span
        g.opacity = sin(.pi * phase)
        for i in 0..<6 {
            let n = Double(i)
            let y = 1.1 + n * 0.72
            let a = x + span * (0.22 + 0.20 * sin(n * 4 + phase * 5))
            let b = a + span * (0.42 + 0.14 * cos(n))
            var streak = Path()
            streak.move(to: CGPoint(x: a, y: y))
            streak.addQuadCurve(to: CGPoint(x: b, y: y - 0.6),
                                control: CGPoint(x: (a+b)/2, y: y + sin(n + phase * 8)))
            let mist = Gradient(colors: [.white.opacity(0), .white.opacity(0.91), .white.opacity(0)])
            g.stroke(streak, with: .linearGradient(mist, startPoint: CGPoint(x:a,y:y), endPoint: CGPoint(x:b,y:y)), lineWidth: 1.3)
        }
        var grains = Path()
        for i in 0..<68 {
            let q = Double(i) * 0.618 + phase * 0.4
            let u = q - floor(q)
            let y = 3 + 2.4 * sin(Double(i)*12.1 + phase*9)
            grains.addEllipse(in: CGRect(x: x + u * span, y: y, width: 1.6, height: 0.9))
        }
        g.fill(grains, with: .color(.white))
    }
}
