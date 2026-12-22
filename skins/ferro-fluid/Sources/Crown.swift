import SwiftUI

extension Bath {
    func space(around r: CGRect) -> (left: Double, right: Double, above: Double, below: Double) {
        var left = r.minX, right = c.size.width - r.maxX
        var above = r.minY, below = c.size.height - r.maxY
        for other in c.tiles + controls where other != r {
            if other.maxX <= r.minX { left = min(left, r.minX - other.maxX) }
            if other.minX >= r.maxX { right = min(right, other.minX - r.maxX) }
            if other.maxY <= r.minY { above = min(above, r.minY - other.maxY) }
            if other.minY >= r.maxY { below = min(below, other.minY - r.maxY) }
        }
        return (max(0, left), max(0, right), max(0, above), max(0, below))
    }

    // Draw the active plate slightly inside the padding already around the text.
    // The top never moves, and the shoulders have room to grow in the open.
    func plate(_ r: CGRect, strength: Double) -> CGRect {
        let dx = min(4, 5.2 * unit, r.width * 0.095) * strength
        let dy = min(6.2, 7.8 * unit, r.height * 0.145) * strength
        return CGRect(x: r.minX + dx, y: r.minY, width: r.width - 2 * dx, height: r.height - dy)
    }

    // Coordinates run from the outside of each shoulder towards the middle.
    // Heights always point up, even when the liquid comes from a side edge.
    struct Fan {
        let outside, base, sign, gutter, apron, reach: Double
        let rise, second, lean, growth: Double
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: outside + sign * x, y: base - y)
        }
        var inner: Double { reach - gutter }
        var tall: CGPoint { point(gutter * lean, rise) }
        var short: CGPoint { point(gutter * 0.97, second) }
        var small: CGPoint { point(gutter + inner * 0.30, apron * 0.99) }
        var last: CGPoint { point(gutter + inner * 0.66, apron * (sign > 0 ? 0.72 : 0.82)) }

        var silhouette: Path {
            let p = point
            let w = gutter, a = apron, d = inner
            var shape = Path()
            shape.move(to: p(0, a * 0.38))
            // Broad conical flanks with small concave saddles between tips.
            shape.addQuadCurve(to: tall, control: p(0, rise * 0.65))
            shape.addCurve(to: p(w * 0.63, a * 0.83), control1: p(w * 0.46, rise * 0.71),
                           control2: p(w * 0.47, a * 0.83))
            shape.addQuadCurve(to: short, control: p(w * 0.75, a * 0.83))
            shape.addCurve(to: p(w + d * 0.15, a * 0.51), control1: p(w + d * 0.01, second * 0.62),
                           control2: p(w + d * 0.045, a * 0.51))
            shape.addQuadCurve(to: small, control: p(w + d * 0.21, a * 0.51))
            shape.addCurve(to: p(w + d * 0.47, a * 0.35), control1: p(w + d * 0.33, a * 0.57),
                           control2: p(w + d * 0.36, a * 0.35))
            shape.addQuadCurve(to: last, control: p(w + d * 0.56, a * 0.35))
            shape.addCurve(to: p(reach, a * 0.24), control1: p(w + d * 0.69, a * 0.34),
                           control2: p(reach, a * 0.46))
            // Roll the underside back into a bulb, leaving daylight under the
            // tapered end and a gap between the two pools.
            shape.addCurve(to: p(w, 0), control1: p(reach, -a * 0.10),
                           control2: p(w + d * 0.48, a * 0.29))
            shape.addCurve(to: p(0, a * 0.38), control1: p(w * 0.42, -a * 0.05),
                           control2: p(0, a * 0.06))
            shape.closeSubpath()
            return shape
        }
    }

    func fans(_ r: CGRect, _ s: Double) -> [Fan] {
        let room = space(around: r)
        let white = plate(r, strength: s)
        let last = c.tiles.last == r && c.separator != nil
        let clearance = !bottom && last ? 1.5 : 0.55
        let base = r.maxY + min(max(0, room.below - clearance), 10 * unit)
        let height = base - white.maxY
        return [true, false].map { left in
            let sign = left ? 1.0 : -1.0
            let gap = min(left ? room.left : max(0, room.right - (bottom && last ? 1.5 : 0)), 11 * unit)
            let high = bottom ? left : left == (c.edge == .left)
            let outside = (left ? r.minX : r.maxX) - sign * gap * (bottom || high ? 0.98 : 0.58)
            let w = abs(outside - (left ? white.minX : white.maxX))
            let wave = sin(time * 1.65 + (left ? 0 : 2.3))
            let delay = bottom ? 0 : (high ? 0 : 0.34)
            let growth = max(0, (s - delay) / (1 - delay))
            let lift = min(r.height * (high ? 0.42 : 0.325), w * (high ? 1.94 : 1.55))
            let rise = (height + lift * (1 + 0.05 * wave)) * growth
            let second = (height + min(radius(white) * 0.76, lift * 0.60)) * growth
            let reach = w + min(27 * unit, white.width * (high ? 0.48 : 0.38)) * sqrt(growth)
            return Fan(outside: outside, base: base, sign: sign, gutter: w, apron: height * growth,
                       reach: reach, rise: rise, second: second, lean: 0.14 + 0.045 * wave, growth: growth)
        }
    }

    // Leave space between clusters. A wide tile has room for a low triple
    // crest of its own, lifted directly from the bottom edge.
    func middle(_ fans: [Fan]) -> Path? {
        guard bottom else { return nil }
        let start = fans[0].outside + fans[0].gutter + 27 * unit
        let end = fans[1].outside - fans[1].gutter - 27 * unit
        let width = min(54 * unit, (end - start) * 0.73)
        guard width >= 32 * unit else { return nil }
        let height = fans[0].apron
        let offset = (start + end - width) / 2 + 1.2 * unit * sin(time * 1.3)
        func p(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: offset + x * width, y: fans[0].base - y * height)
        }
        var crest = Path()
        crest.move(to: p(0,0))
        crest.addCurve(to: p(0.23,0.67), control1: p(0,0.27), control2: p(0.2,0.10))
        crest.addCurve(to: p(0.47,0.98), control1: p(0.32,0.18), control2: p(0.39,0.09))
        crest.addCurve(to: p(0.73,0.79), control1: p(0.53,0.18), control2: p(0.62,0.08))
        crest.addCurve(to: p(1,0), control1: p(0.75,0.11), control2: p(0.98,0.34))
        crest.addQuadCurve(to: p(0,0), control: p(0.43,-0.035))
        return crest
    }

    // A compact lobe pinches off the outer edge, travels under the plate
    // and merges with the far fan. Its length never spans the whole Dock.
    func transfer(_ r: CGRect, _ s: Double) -> CGRect? {
        guard !bottom, s > 0, s < 0.82 else { return nil }
        let t = s / 0.82
        let pulse = sin(.pi * t)
        let apron = r.maxY - plate(r, strength: s).maxY + min(2 * unit, space(around: r).below)
        let width = min(breadth * 0.34, 3.3 * apron) * pulse
        let height = apron * 0.91 * pulse
        let x = width / 2 + (breadth - width) * t * t * (3 - 2 * t)
        return CGRect(x: (c.edge == .left ? x : breadth - x) - width / 2,
                      y: plate(r, strength: s).maxY + (apron - height) / 2,
                      width: width, height: height)
    }

    func crown(_ g: inout GraphicsContext, _ r: CGRect, _ s: Double) {
        let shoulders = fans(r, s)
        if let crest = middle(shoulders) {
            g.fill(crest, with: .color(.black))
            let box = crest.boundingRect
            let spot = CGRect(x: box.minX + box.width * 0.425, y: box.midY,
                              width: box.width * 0.064, height: box.height * 0.13)
            g.fill(Path(ellipseIn: spot), with: .color(.white.opacity(0.65 * s)))
        }
        if let drop = transfer(r, s) {
            bead(&g, drop)
        }
        for fan in shoulders where fan.growth > 0 {
            let pool = fan.silhouette
            g.fill(pool, with: .color(.black))
            var gloss = g
            gloss.clip(to: pool)
            let w = fan.gutter, a = fan.apron
            func glint(_ x: Double, _ y: Double, _ width: Double, _ height: Double) {
                let center = fan.point(x, y)
                let spot = Path(ellipseIn: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
                let pose = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: 0.36)
                gloss.fill(spot.applying(pose), with: .color(.white.opacity(0.76 * fan.growth)))
            }
            glint(w * 0.27, fan.rise * 0.49, w * 0.17, a * 0.26)
            glint(w * 0.91, fan.second * 0.49, w * 0.18, a * 0.19)
            glint(w + fan.inner * 0.28, a * 0.41, fan.inner * 0.10, a * 0.12)
        }
    }
}
