import SwiftUI

func pigment(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(.sRGB, red: Double(rgb >> 16) / 255,
          green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

struct Banana {
    let base: CGPoint
    let tip: CGPoint
    let breadth: CGFloat
    let arch: CGFloat
    var young = false
    var pouring = false

    // A local coordinate system along the stalk keeps the bend pointing up
    // even on the opposite bank. Both halves share the curved midrib.
    func paint(_ context: GraphicsContext, detail: Bool = true) {
        let dx = abs(tip.x - base.x), dy = tip.y - base.y
        let length = hypot(dx, dy)
        guard length > 1 else { return }
        var g = context
        g.translateBy(x: base.x, y: base.y)
        g.scaleBy(x: tip.x < base.x ? -1 : 1, y: 1)
        g.rotate(by: .radians(atan2(dy, dx)))

        func rib(_ t: CGFloat) -> CGPoint {
            CGPoint(x: length * t, y: -4 * arch * t * (1 - t))
        }
        func margin(_ t: CGFloat, _ side: CGFloat) -> CGPoint {
            let p = rib(t)
            let swell = pow(max(0, sin(.pi * t)), 0.71) * (1.19 - 0.48 * t)
            let ripple = 1 + 0.032 * sin(t * 29 + side) + 0.022 * cos(t * 51)
            return CGPoint(x: p.x, y: p.y + side * breadth * swell * ripple * (side > 0 ? 1 : 0.81))
        }
        let veinControl = CGPoint(x: length * 0.5, y: -2 * arch)
        let zero = CGPoint.zero, end = CGPoint(x: length, y: 0)
        let crown = young ? [0x145838, 0x4fc238, 0xb7fc53, 0x5bcc31, 0x11673d]
                          : [0x053328, 0x128051, 0x50c373, 0x078456, 0x054733]
        let shade = young ? [0x043925, 0x0e8537, 0x51ce32, 0x0e7534, 0x158243]
                          : [0x021c18, 0x03402b, 0x098447, 0x02452f, 0x056144]
        for side: CGFloat in [-1, 1] {
            var blade = Path()
            blade.move(to: zero)
            let count = detail ? 60 : 20
            let tears = side > 0 ? [16, 29, 38, 49] : [12, 24, 41, 50]
            for i in 1...count {
                let t = CGFloat(i) / CGFloat(count)
                let edge = margin(t, side)
                // Narrow wind splits follow the veins back toward the spine.
                if detail && tears.contains(i) {
                    blade.addLine(to: margin(t - (pouring ? 0.05 : 0.027), side))
                    let p = rib(t - 0.115)
                    let d: CGFloat = i % 2 == 0 ? 0.81 : 0.56
                    blade.addLine(to: CGPoint(x: edge.x + (p.x - edge.x) * d,
                                              y: edge.y + (p.y - edge.y) * d))
                }
                let beforeSplit = tears.contains(i + 1) || (pouring && tears.contains(i + 2))
                if !detail || !beforeSplit { blade.addLine(to: edge) }
            }
            blade.addQuadCurve(to: zero, control: veinControl)
            blade.closeSubpath()
            let palette = side < 0 ? crown : shade
            g.fill(blade, with: .linearGradient(Gradient(colors: palette.map { pigment($0) }),
                   startPoint: CGPoint(x: 0, y: breadth * 0.55),
                   endPoint: CGPoint(x: length, y: -breadth * 0.65)))
            var surface = g
            surface.clip(to: blade)
            let n = pouring ? 12 : (detail ? 26 : 9)
            var veins = Path()
            for i in 0..<n {
                let t = CGFloat(i) / CGFloat(n)
                let a = rib(t)
                let v = t + (0.09 + 0.05 * t) * sin(.pi * t)
                let b = margin(v, side)
                let k = CGPoint(x: a.x + (b.x - a.x) * 0.26, y: (a.y + b.y) * 0.5)
                var flute = Path()
                flute.move(to: a)
                flute.addQuadCurve(to: b, control: k)
                veins.addPath(flute)
                flute.addLine(to: margin(min(1, v + 0.65 / CGFloat(n)), side))
                flute.addQuadCurve(to: a, control: CGPoint(x: k.x + length * 0.02, y: k.y))
                surface.fill(flute, with: .color(i % 3 == 0 ? pigment(0xdfff8a, 0.13) : pigment(0x002522, 0.21)))
            }
            surface.stroke(veins, with: .color(pigment(0xe4ffaa, 0.38)), lineWidth: 0.42)
            // A broken reflection of sky on the upper fold.
            if side < 0 {
                let peak = rib(0.53)
                let glint = CGPoint(x: peak.x, y: peak.y - breadth * 0.29)
                surface.fill(blade, with: .linearGradient(Gradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: pigment(0xcaeff5, 0.35), location: 0.46),
                    .init(color: pigment(0xf0fff1, 0.51), location: 0.52),
                    .init(color: .clear, location: 1)]),
                    startPoint: CGPoint(x: glint.x, y: glint.y - breadth * 0.32),
                    endPoint: CGPoint(x: glint.x + breadth * 0.12, y: glint.y + breadth * 0.32)))
                surface.stroke(blade, with: .color(pigment(0xd2ff81, 0.72)), lineWidth: 1.1)
            }
        }
        var spine = Path()
        spine.move(to: zero)
        spine.addQuadCurve(to: end, control: veinControl)
        spine.addQuadCurve(to: CGPoint(x: 0, y: breadth * 0.16),
                           control: CGPoint(x: length * 0.5, y: -2 * arch + breadth * 0.032))
        g.fill(spine, with: .linearGradient(Gradient(colors: [pigment(0x769c26), pigment(0xe2fa74), pigment(0x95ea76)]),
                                            startPoint: zero, endPoint: end))
        g.stroke(spine, with: .color(pigment(0xeeffc2, 0.55)), lineWidth: pouring ? 0.72 : 0.42)
    }
}
