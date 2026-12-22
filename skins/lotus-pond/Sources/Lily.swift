import SwiftUI

enum Lily {
    static let edge = 0x30764D
    static let heart = 0x043632
    static let sunlit = 0x287A51

    // Unit leaf with a curved radial cleft, a broad shoulder and an uneven lip.
    static let outline = Path { p in
        p.move(to: CGPoint(x: 0.51, y: -0.89))
        p.addCurve(to: CGPoint(x: -1, y: 0.02), control1: CGPoint(x: -0.08, y: -1.17), control2: CGPoint(x: -1.01, y: -0.94))
        p.addCurve(to: CGPoint(x: 0.02, y: 0.99), control1: CGPoint(x: -0.99, y: 0.83), control2: CGPoint(x: -0.43, y: 1.03))
        p.addCurve(to: CGPoint(x: 0.99, y: -0.02), control1: CGPoint(x: 0.57, y: 0.97), control2: CGPoint(x: 1.03, y: 0.76))
        p.addCurve(to: CGPoint(x: 0.74, y: -0.73), control1: CGPoint(x: 0.98, y: -0.38), control2: CGPoint(x: 0.88, y: -0.6))
        p.addQuadCurve(to: CGPoint(x: 0.30, y: -0.38), control: CGPoint(x: 0.47, y: -0.55))
        p.addQuadCurve(to: CGPoint(x: 0.51, y: -0.89), control: CGPoint(x: 0.42, y: -0.64))
        p.closeSubpath()
    }

    // Wider shoulders keep the lip away from labels at both ends of wide tiles.
    static let broad = Path { p in
        p.move(to: CGPoint(x: 0.45, y: -0.95))
        p.addCurve(to: CGPoint(x: -1, y: 0.01), control1: CGPoint(x: -0.55, y: -1.14), control2: CGPoint(x: -1, y: -0.81))
        p.addCurve(to: CGPoint(x: 0.02, y: 0.99), control1: CGPoint(x: -1, y: 0.88), control2: CGPoint(x: -0.53, y: 1.01))
        p.addCurve(to: CGPoint(x: 1, y: -0.01), control1: CGPoint(x: 0.62, y: 0.99), control2: CGPoint(x: 1, y: 0.79))
        p.addQuadCurve(to: CGPoint(x: 0.64, y: -0.89), control: CGPoint(x: 1, y: -0.65))
        p.addQuadCurve(to: CGPoint(x: 0.26, y: -0.36), control: CGPoint(x: 0.44, y: -0.65))
        p.addQuadCurve(to: CGPoint(x: 0.45, y: -0.95), control: CGPoint(x: 0.35, y: -0.57))
        p.closeSubpath()
    }

    static let veins = Path { p in
        for i in 0..<11 {
            let a = Double(i) * 2 * Double.pi / 11 + 0.39
            if i == 9 { continue }
            p.move(to: CGPoint(x: 0.06, y: -0.04))
            p.addQuadCurve(to: CGPoint(x: 0.97 * cos(a), y: 0.97 * sin(a)),
                           control: CGPoint(x: 0.59 * cos(a + 0.14), y: 0.59 * sin(a + 0.14)))
        }
    }

    static func paint(_ ctx: GraphicsContext, rect r: CGRect, index: Int, lift: Double = 0,
                      tilt: Double = 0, lit: Bool = false, down: Bool = false, button: Bool = false) {
        var g = ctx
        let unit = min(r.width, r.height)
        let w = r.width / 2 + (r.width > 1.75 * r.height ? 1.6 : (button ? -0.9 : -0.2))
        let h = r.height / 2 - (button ? 0.9 : 0.2)
        guard min(w,h) > 0 else { return }
        g.translateBy(x: r.midX, y: r.midY + unit * (down ? 0.018 : lift))
        g.rotate(by: .radians(tilt * unit / max(r.width,r.height)))
        let sx = index % 3 == 1 ? -w : w
        let sy = index % 4 < 2 ? h : -h
        let scale = CGAffineTransform(scaleX: sx, y: sy)
        let path = (r.width > 1.75 * r.height ? broad : outline).applying(scale)
        let lw = min(1.5, unit * 0.021)
        let shading = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [.pond(lit ? sunlit : edge, 0.84), .pond(lit ? 0x10674C : 0x084836, 0.84),
                              .pond(lit ? 0x084C41 : heart, 0.79)]),
            startPoint: CGPoint(x: -w * 0.4, y: -h), endPoint: CGPoint(x: -w * 0.35, y: h))
        g.fill(path.offsetBy(dx: 0, dy: lw * 2), with: .color(.pond(0x001F27, 0.32)))
        if lit {
            g.stroke(path, with: .color(.pond(0x82FFE8, 0.32)), style: StrokeStyle(lineWidth: lw * 5, lineJoin: .round))
        }
        g.fill(path, with: shading)
        if !button {
            var inside = g
            inside.clip(to: path)
            inside.stroke(veins.applying(scale), with: .color(.pond(0xC7F69B, lit ? 0.13 : 0.09)), lineWidth: lw * 0.8)
            inside.stroke(path, with: .color(.pond(0xB8EE79, lit ? 0.18 : 0.08)), lineWidth: lw * 6)
        }
        let middle: Color = .pond(0x90F5AA, lit ? 0.55 : 0.18)
        let rim = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [.pond(down ? 0xFFD3C3 : 0xEEFF9F, lit ? 1 : 0.57), middle, middle,
                              .pond(0x75E7A7, lit ? 0.95 : 0.24)]),
            startPoint: CGPoint(x: 0, y: -h), endPoint: CGPoint(x: 0, y: h))
        g.stroke(path, with: rim, style: StrokeStyle(lineWidth: lw * (lit ? 1.95 : 0.88), lineJoin: .round))
    }
}
