import DockMagicKit
import SwiftUI

enum Ornament {
    // Broad tone-on-tone corner washes. All linework is outside the tile mask.
    static func wash(_ g: inout GraphicsContext, _ rect: CGRect, active: Bool) {
        if active {
            // Echo the narrow stems in the paper tint without bringing ink into the text area.
            for sign: CGFloat in [-1, 1] {
                let edge = sign < 0 ? rect.minX : rect.maxX
                func p(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                    CGPoint(x: edge - sign * min(17, rect.width*0.19)*u, y: rect.minY + rect.height*v)
                }
                let y: CGFloat = sign < 0 ? 0.235 : 0.285
                var shadow = Path()
                shadow.move(to: p(0, 0))
                shadow.addCurve(to: p(0.78, y), control1: p(0, 0.13), control2: p(0.78, y-0.095))
                shadow.addCurve(to: p(0, 0.49), control1: p(0.78, y+0.08), control2: p(0, 0.39))
                shadow.addCurve(to: p(0.53, 0.76), control1: p(0, 0.67), control2: p(0.53, 0.66))
                shadow.addCurve(to: p(0, 1), control1: p(0.53, 0.85), control2: p(0, 0.90))
                shadow.closeSubpath()
                g.fill(shadow, with: .color(Ink.olive.opacity(0.18)))
            }
            return
        }
        let reach = min(rect.width * 0.77, 132)
        let height = min(rect.height * 0.37, 36)
        for top in [true, false] {
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: top ? rect.minX + reach*x : rect.maxX - reach*x,
                        y: top ? rect.minY + height*y : rect.maxY - height*y)
            }
            var shade = Path()
            shade.move(to: p(0, 1))
            shade.addCurve(to: p(1, 0), control1: p(0.17, -0.32), control2: p(0.48, 0.67))
            shade.addLine(to: p(0, 0))
            shade.closeSubpath()
            g.fill(shade, with: .color((top ? Ink.olive : Ink.rose).opacity(0.105)))
        }
    }

    static func jewel(_ g: inout GraphicsContext, at p: CGPoint, radius r: CGFloat, rose: Bool) {
        guard r >= 1.4 else { return }
        func disc(_ scale: CGFloat) -> Path {
            let d = r * scale
            return Path(ellipseIn: CGRect(x: p.x - d, y: p.y - d, width: 2*d, height: 2*d))
        }
        g.fill(disc(1), with: .color(Ink.dark))
        g.fill(disc(0.83), with: .color(Ink.gilt))
        let n = r < 5 ? 4 : 8
        for i in 0..<n {
            let a = Double(i) * 2 * .pi / Double(n) - .pi/2
            let h = 2.65 / Double(n)
            var wedge = Path()
            wedge.move(to: p)
            wedge.addArc(center: p, radius: 0.74*r, startAngle: .radians(a-h),
                         endAngle: .radians(a+h), clockwise: false)
            wedge.closeSubpath()
            g.fill(wedge, with: .color(i % 2 == 0 ? (rose ? Ink.wine : Ink.olive) : Ink.gold))
        }
        g.fill(disc(0.36), with: .color(Ink.cream))
        g.fill(disc(0.23), with: .color(rose ? Ink.olive : Ink.rose))
    }

    static func radius(_ box: CGRect, vertical: Bool) -> CGFloat {
        let width = vertical ? box.height : box.width
        let length = vertical ? box.width : box.height
        return min(11, width * 0.495, length * 0.16)
    }

    // Upright buds fill the pockets beside the pin and foot controls.
    static func caps(_ g: inout GraphicsContext, _ c: SkinContext) {
        guard c.edge != .bottom else { return }
        let buttons = [c.addButton, c.settingsButton].compactMap { $0 }
        let foot = buttons.reduce(CGRect.null) { $0.union($1) }
        let width = c.size.width
        for box in [c.pinButton, foot].compactMap({ $0 }) where !box.isNull {
            for sign: CGFloat in [-1, 1] {
                let room = sign < 0 ? box.minX : width - box.maxX
                let scale = min(room - 9, box.height * 1.35)
                guard scale > 6 else { continue }
                let x = sign < 0 ? box.minX - room * 0.47 : box.maxX + room * 0.47
                func p(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                    CGPoint(x: x + u * scale * sign, y: box.midY + v * scale)
                }
                for d: CGFloat in [-1, 1] {
                    var stem = Path()
                    stem.move(to: p(0, 0.37))
                    stem.addCurve(to: p(0.36*d, -0.33), control1: p(0.56*d, 0.22), control2: p(0.67*d, -0.39))
                    stem.addQuadCurve(to: p(0.35*d, -0.18), control: p(0.23*d, -0.27))
                    g.line(stem, Ink.dark, 1.6)
                    g.line(stem, Ink.gold, 0.75)
                }
                for i in -1...1 {
                    let j = CGFloat(i)
                    var petal = Path()
                    petal.move(to: p(0, 0.42))
                    petal.addCurve(to: p(j * 0.47, -0.48 + abs(j)*0.24),
                                   control1: p(0.12, 0.16), control2: p(j*0.45 + 0.21, -0.22))
                    petal.addCurve(to: p(0, 0.42), control1: p(j*0.45 - 0.21, -0.22),
                                   control2: p(-0.12, 0.16))
                    g.fill(petal, with: .color(i == 0 ? Ink.rose : Ink.olive))
                    g.line(petal, Ink.dark, 0.9)
                }
                jewel(&g, at: p(0, 0.25), radius: 0.15 * scale, rose: false)
            }
        }
    }
}
