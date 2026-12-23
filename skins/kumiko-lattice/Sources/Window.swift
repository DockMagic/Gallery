import SwiftUI

struct Joinery: Equatable {
    let frame: CGRect
    let face: CGRect
    let reach: CGFloat
    let scale: CGFloat
    let width: CGFloat

    init(size: CGSize, side: Bool, unit u: CGFloat) {
        let scale = min(1.28, u, min(size.width, size.height) / 54)
        let square = !side && size.width < 1.4 * size.height
        let dx = side ? 5.0 * scale : -min(2.5, 1.8 * scale)
        let width = (side ? 5.55 : 4.2) * scale
        // Short side tiles and compact bottom gauges need a taller opening.
        let clearance = (size.height - 46 * scale) / 2 - width
        let dy = side ? max(-1.75, min(2.65 * scale, clearance)) : (square ? 0.8 : 4.3) * scale
        let f = CGRect(origin: CGPoint(x: 4, y: 4), size: size).insetBy(dx: dx, dy: dy)
        frame = f
        face = f.insetBy(dx: width, dy: width)
        self.width = width
        self.scale = scale
        reach = min((side ? 10.6 : (square ? 10 : 8.25))*scale, min(face.width, face.height) * 0.36)
    }

    static func lift(_ phase: CGFloat, corner: Int) -> CGFloat {
        let t = max(0, min(1, (phase - CGFloat(corner) * 0.23) / 0.31))
        return t*t*(3-2*t)
    }
}

struct Window: View, Animatable {
    let joint: Joinery
    var opening: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(opening, pressure) }
        set { opening = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, _ in
            let f = joint.frame
            let u = joint.scale
            let p = joint.face
            let lit = max(0, min(1, opening * 1.40))
            g.fill(Path(f.insetBy(dx: -1.1*u, dy: -1.1*u).offsetBy(dx: 0, dy: 0.8*u)), with: .color(woodColor(0x341406, 0.85)))
            g.fill(Path(f), with: .color(woodColor(0x673115)))
            g.wash(Path(p), [0xF8E7C8, 0xFFF7E3, 0xFFF3D9], p.origin, CGPoint(x: p.minX, y: p.maxY))
            if lit > 0 || pressure > 0 {
                var lamp = g
                lamp.opacity = max(lit, pressure)
                lamp.wash(Path(p), [0xFFB137, 0xFFDB84, 0xFFCA56, 0xFF9F21],
                          CGPoint(x: p.midX, y: p.minY + (1-lit)*p.height), CGPoint(x: p.midX, y: p.maxY))
                lamp.fill(Path(p), with: .color(woodColor(0xF7840B, pressure * 0.40)))
            }
            let shade = (3.1 + pressure * 3.0) * u
            let corners = [f.origin, CGPoint(x: f.maxX, y: f.minY),
                           CGPoint(x: f.maxX, y: f.maxY), CGPoint(x: f.minX, y: f.maxY)]
            for (i, start) in corners.enumerated() {
                var edge = g
                edge.translateBy(x: start.x, y: start.y)
                edge.rotate(by: .degrees(Double(i) * 90))
                let length = i.isMultiple(of: 2) ? f.width : f.height
                let w = joint.width
                let a = CGPoint(x: w, y: w)
                let b = CGPoint(x: w, y: w+shade)
                let alpha = (i == 0 || i == 3) ? 0.31 : 0.15
                edge.fill(Path(CGRect(x: w, y: w, width: length-2*w, height: shade)),
                          with: .linearGradient(Gradient(colors: [woodColor(0x833E10, alpha), woodColor(0x803E10, 0)]), startPoint: a, endPoint: b))
                let rail = Path { path in
                    path.move(to: .zero)
                    path.addLine(to: CGPoint(x: length, y: 0))
                    path.addLine(to: CGPoint(x: length-w, y: w))
                    path.addLine(to: a)
                    path.closeSubpath()
                }
                var grain = edge
                let colors = i == 0 || i == 3
                    ? [0xFFF0BC, 0xF8D39B, 0xDFA461, 0x85401C, 0x3F1809, 0x9C5429, 0xFFE5AD, 0xE9AB65, 0x975127]
                    : [0xAE692F, 0xFFD998, 0xE4A563, 0x7E411D, 0x47200B, 0xC28443, 0xFFEBB7, 0xF5C686, 0xBA753F]
                grain.wash(rail, colors, .zero, CGPoint(x: 0, y: w))
                grain.clip(to: rail)
                // Long, tapered latewood on the exposed face of each rail.
                for pass in [0.18, 0.78] {
                    var streak = Path()
                    let y = pass*w
                    let a = length * (0.42 + 0.23 * sin(length + CGFloat(i) + pass*9))
                    streak.move(to: CGPoint(x: 0, y: y))
                    streak.addQuadCurve(to: CGPoint(x: length, y: y + 0.09*w),
                                        control: CGPoint(x: a, y: y-0.14*w))
                    streak.addQuadCurve(to: CGPoint(x: 0, y: y),
                                        control: CGPoint(x: a, y: y+0.14*w))
                    grain.fill(streak, with: .color(woodColor(0xB16424, 0.36)))
                }
                if lit > 0 {
                    grain.fill(Path(CGRect(x: 0, y: w*0.6, width: length, height: w*0.4)),
                               with: .color(woodColor(0xFFAD1C, lit*0.57)))
                }
                edge.stroke(Path { $0.strip(.zero, a) }, with: .color(woodColor(0x723B18)), lineWidth: 0.85*u)
            }
            if lit > 0 {
                g.stroke(Path(f), with: .color(woodColor(0xFFBC4E, lit)), lineWidth: 1.35*u)
            }
            for (i, start) in corners.enumerated() {
                var detail = g
                detail.translateBy(x: start.x, y: start.y)
                detail.rotate(by: .degrees(Double(i) * 90))
                detail.translateBy(x: joint.width, y: joint.width)
                corner(detail, lift: Joinery.lift(opening, corner: i))
            }
        }
    }

    // The two braces have fixed lengths. Their tips separate as they pivot
    // past the inner rails, exposing the amber paper in the corner.
    static func tip(reach: CGFloat, lift: CGFloat) -> CGPoint {
        let angle = CGFloat.pi/4 - 1.31 * lift
        let length = reach * sqrt(0.5)
        return CGPoint(x: reach - cos(angle)*length, y: sin(angle)*length)
    }

    private func corner(_ g: GraphicsContext, lift: CGFloat) {
        let u = joint.scale
        let r = joint.reach
        let pivot = CGPoint(x: r, y: 0)
        let foot = CGPoint(x: 0, y: r)
        let tip = Self.tip(reach: r, lift: lift)
        let other = CGPoint(x: tip.y, y: tip.x)
        let hub = CGPoint(x: max(0, tip.y), y: max(0, tip.y))
        var fold = Path()
        fold.move(to: .zero)
        fold.addLine(to: pivot)
        fold.addLine(to: hub)
        fold.addLine(to: foot)
        fold.closeSubpath()
        g.fill(fold, with: .color(woodColor(0x743515, 1-lift)))
        var strips = Path()
        strips.strip(pivot, tip)
        strips.strip(foot, other)
        strips.strip(.zero, hub)
        g.slats(strips, 2.4*u, lift > 0.55 ? 0xFFDF92 : 0xF4C584)
    }
}
