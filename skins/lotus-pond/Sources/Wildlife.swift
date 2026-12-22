import SwiftUI

extension Mooring {
    private func local(_ ctx: GraphicsContext) -> GraphicsContext {
        var g = ctx
        g.translateBy(x: point.x, y: point.y)
        g.scaleBy(x: diameter / 32, y: diameter / 32)
        return g
    }

    func bud(_ ctx: GraphicsContext) {
        var g = local(ctx)
        g.rotate(by: .degrees(index.isMultiple(of: 2) ? -8 : 7))
        let base = CGPoint(x: 0, y: 11)
        let leaf = Path { p in
            p.move(to: base)
            p.addCurve(to: CGPoint(x: 15, y: 7), control1: CGPoint(x: 6, y: 6), control2: CGPoint(x: 11, y: 7))
            p.addQuadCurve(to: CGPoint(x: 0, y: 13), control: CGPoint(x: 10, y: 14))
            p.closeSubpath()
        }
        let central = Path { p in
            p.move(to: CGPoint(x: 0, y: -15))
            p.addCurve(to: base, control1: CGPoint(x: 7, y: -8), control2: CGPoint(x: 10, y: 0))
            p.addCurve(to: CGPoint(x: 0, y: -15), control1: CGPoint(x: -9, y: 1), control2: CGPoint(x: -7, y: -7))
            p.closeSubpath()
        }
        let petal = Path { p in
            p.move(to: base)
            p.addQuadCurve(to: CGPoint(x: 10, y: -9), control: CGPoint(x: -2, y: -3))
            p.addCurve(to: base, control1: CGPoint(x: 11, y: -3), control2: CGPoint(x: 15, y: 6))
            p.closeSubpath()
        }
        let fold = Path { p in
            p.move(to: base)
            p.addQuadCurve(to: CGPoint(x: 15, y: -2), control: CGPoint(x: 3, y: 0))
            p.addQuadCurve(to: base, control: CGPoint(x: 12, y: 11))
            p.closeSubpath()
        }
        func shade(_ from: Int, _ to: Int, _ y: Double) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: [.pond(from), .pond(to)]),
                            startPoint: CGPoint(x: 0, y: y), endPoint: base)
        }
        g.fill(central, with: shade(0xFFFBE3, 0xFF659F, -13))
        for sign in [1.0, -1.0] {
            var half = g
            half.scaleBy(x: sign, y: 1)
            half.fill(leaf, with: shade(0xB1DE6A, 0x4FA364, 6))
            half.fill(petal, with: shade(0xFFCEDD, 0xE41D68, -8))
            half.stroke(petal, with: .color(.pond(0xFFE4DF, 0.82)), lineWidth: 0.8)
            half.fill(fold, with: shade(0xFF95BE, 0xC61959, -2))
            half.stroke(fold, with: .color(.pond(0xFFBDDA)), lineWidth: 0.8)
        }
        g.fill(central.applying(CGAffineTransform(scaleX: 0.58, y: 0.54)).offsetBy(dx: 0, dy: 5),
               with: shade(0xFFF1BD, 0xF84B82, -2))
    }

    func dragonfly(_ ctx: GraphicsContext, t: Double, side: Bool) {
        let amount = Tide.visit(t)
        guard amount > 0 else { return }
        var g = local(ctx)
        g.opacity = amount
        let drift = 1.65 * sin(t * 0.93)
        g.translateBy(x: side ? 0 : drift, y: side ? drift : 0)
        g.rotate(by: .degrees((side ? -22 : 19) + 5 * sin(t * 0.72)))
        let wing = Path { p in
            p.move(to: CGPoint(x: 0, y: -3))
            p.addCurve(to: CGPoint(x: 14, y: -8), control1: CGPoint(x: 5, y: -8), control2: CGPoint(x: 11, y: -11))
            p.addCurve(to: CGPoint(x: 0, y: -3), control1: CGPoint(x: 16, y: -4), control2: CGPoint(x: 8, y: -3))
            p.closeSubpath()
        }
        for sign in [1.0, -1.0] {
            var half = g
            half.scaleBy(x: sign * (0.9 + 0.07 * cos(2.2*t)), y: 1)
            for angle in [0.0, 33.0] {
                var w = half
                w.rotate(by: .degrees(angle))
                w.fill(wing, with: .linearGradient(Gradient(colors: [.pond(0x4CDFD5), .pond(0xE3FFFF)]),
                                                   startPoint: .zero, endPoint: CGPoint(x: 13, y: -7)))
                w.stroke(wing, with: .color(.pond(0xEAFFFA)), lineWidth: 0.7)
            }
            half.fill(Path(ellipseIn: CGRect(x: 0, y: -11, width: 3.6, height: 4)), with: .color(.pond(0xFBBA50)))
        }
        g.fill(Path(roundedRect: CGRect(x: -1.25, y: -5, width: 2.5, height: 19), cornerRadius: 1.25),
               with: .color(.pond(0xFFC055)))
        g.fill(Path(ellipseIn: CGRect(x: -2, y: -8, width: 4, height: 8)), with: .color(.pond(0xFFED97)))
    }
}
