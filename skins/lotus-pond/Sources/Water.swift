import SwiftUI

extension Shore {
    func water(_ ctx: GraphicsContext) {
        guard breadth > 0, !bounds.isEmpty else { return }
        var g = ctx
        g.clip(to: bank)
        let b = breadth
        let length = side ? bounds.height : bounds.width
        func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            side ? CGPoint(x: v*b, y: u*b) : CGPoint(x: u*b, y: v*b)
        }
        let colors: [Color] = [.pond(0x0A5C56), .pond(0x053C42), .pond(0x022F37), .pond(0x0B635C)]
        g.fill(bank, with: .linearGradient(Gradient(colors: colors),
                                            startPoint: .zero, endPoint: point(0, 1)))
        // Curved currents, with long intermittent glints on the crests.
        for i in 0..<14 {
            let row = CGFloat(i) / 13
            var p = Path()
            var x = -0.75
            let offset = Double(i) * 0.7
            func crest(_ u: Double) -> Double {
                row + 0.055 * sin(4.6 * u + offset) + 0.04 * cos(2 * u - offset)
            }
            p.move(to: point(x, crest(x)))
            while x * b < length {
                let next = x + 0.55
                p.addCurve(to: point(next, crest(next)),
                           control1: point(x + 0.2, crest(x + 0.2)),
                           control2: point(next - 0.2, crest(next - 0.2)))
                x = next
            }
            g.stroke(p, with: .color(.pond(i % 2 == 0 ? 0x41ECD4 : 0x001725, 0.13)),
                     lineWidth: b * (i % 3 == 0 ? 0.058 : 0.024))
            g.stroke(p, with: .color(.pond(0x8FFDE7, i % 3 == 0 ? 0.45 : 0.24)),
                     style: StrokeStyle(lineWidth: b * 0.013, lineCap: .round,
                                        dash: [0.17*b, 0.09*b, 0.07*b, 1.21*b], dashPhase: offset*b))
        }
        g.stroke(bank, with: .color(.pond(0x001E2D, 0.48)), lineWidth: b * 0.1)
        g.stroke(bank, with: .color(.pond(0x93F8CB, 0.63)), lineWidth: b * 0.035)
    }

    func ripples(_ ctx: GraphicsContext, at r: CGRect, age: Double, spread: CGFloat) {
        var g = ctx
        g.clip(to: Path(clearWater))
        for i in 0..<3 {
            guard let phase = Tide.phase(age, delay: Double(i) * 1.1) else { continue }
            let across = breadth * (0.025 + 0.24 * phase)
            let along = min(spread, breadth * 0.05) * (1 - phase) + spread * phase
            let ring = Path(ellipseIn: r.insetBy(dx: side ? -across : -along, dy: side ? -along : -across))
            let alpha = min(1, (1 - phase) * 2, phase * 12) * (1 - Double(i) * 0.15)
            g.stroke(ring, with: .color(.pond(0x35F5EA, 0.24 * alpha)), lineWidth: breadth * 0.055)
            g.stroke(ring, with: .color(.pond(0xBBFFF5, 0.89 * alpha)), lineWidth: breadth * 0.02)
        }
    }
}
