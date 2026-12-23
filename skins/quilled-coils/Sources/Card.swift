import SwiftUI

struct Curl {
    let reach, x, y, radius, depth, turns: Double
}

struct Card {
    let box: CGRect
    let breadth: Double
    let side: Bool

    var unit: Double { min(1.42, breadth / 77) }
    var small: Bool { box.width < (side ? 0.84 : 1.12) * breadth }
    // A short slot can contain a circular gauge. Reserve its disc plus
    // eight points of card all the way round, even as the tip moves.
    var guardRadius: Double { Double(min(box.width, box.height)) * 0.37 + 8 }
    var inset: Double {
        let room = (side ? 11.8 : 15.4) * unit
        if small { return max(3.6, min(room, breadth/2 - guardRadius - 0.35)) }
        return room
    }
    var end: Double {
        if small { return max(-2.75, min(-0.8, box.width/2 - guardRadius - 0.6)) }
        return (side ? 1.5 : -0.65) * unit
    }
    var corner: Double { min((side ? 9.1 : 7.9) * unit, box.width * 0.151) }
    var start: Double { side ? corner * 0.74 : corner * 0.5 }
    var face: CGRect {
        CGRect(x: box.minX + end, y: inset, width: box.width - end*2, height: breadth - inset*2)
    }

    func draw(_ g: inout GraphicsContext) {
        // Three bent strips. The bends fan apart at the corners and tuck
        // beneath the big rolls, which also hold the outer scrollwork.
        let pitchX = side ? (small ? 0.79 : 1.39) : 1.42
        let pitchY = small && !side ? 1.04 : 1.62
        let radius = min(box.width * 0.29, (small ? 15.5 : 10.8) * unit)
        let dyes: [Dye] = [.saffron, .vermilion, .lagoon]
        for n in (0...2).reversed() {
            let dx = (0.68 + Double(n) * pitchX)*unit
            let dy = (0.68 + Double(n) * pitchY)*unit
            let rect = face.insetBy(dx: -dx, dy: -dy)
            let p = Path(roundedRect: rect, cornerRadius: radius + dx)
            g.fill(p, with: .color(dyes[n].dark))
            strip(&g, p, dyes[n], 1.49*unit, height: 0.85*unit)
        }
        let sheet = Path(roundedRect: face, cornerRadius: radius)
        g.fill(sheet, with: .color(cream))
        var inner = g
        inner.clip(to: sheet)
        for (width, opacity) in [(5.0, 0.07), (2.7, 0.12), (1.1, 0.18)] {
            line(&inner, shifted(sheet, 0.38, 0.62), ink(0x7C401B).opacity(opacity), width*unit)
        }
    }

    func curl(open: Double, press: Double) -> Curl {
        let r = corner
        let reach = min(80, max(0, box.width * 0.5 - start - r*(small && !side ? 1.19 : 1.01)))
        let t = open * (1 - press * 0.22)
        let x = start + reach*t
        let away = min(1, (x-start) / max(1, r*1.8))
        let radius = r * (1 - (small && !side ? 0.45 : 0.29)*t - 0.10*press)
        let margin = 1.45 * max(unit, 0.9)
        var depth = min(radius, r + (inset*0.5 - margin - r)*away)
        var y = (r + margin) * (1-away) + inset*0.5*away
        if small {
            depth = radius
            y = depth + margin
            let dx = box.width/2 - x
            // Project the winding onto the radial line from the gauge.
            for _ in 0..<5 {
                let dy = breadth/2 - y
                let distance = max(1, hypot(dx, dy))
                let projected = hypot(radius*dx, depth*dy)/distance
                let overlap = guardRadius + unit - distance + projected
                if overlap <= 0 { break }
                depth = max(1.15, depth - overlap*0.55)
                y = depth + margin
            }
        }
        return Curl(reach: reach, x: x, y: y, radius: radius,
                    depth: max(1.15, depth), turns: 2.65 - 1.48*open + press*0.5)
    }

    func corners(_ g: inout GraphicsContext, open: Double, press: Double) {
        let f = curl(open: open, press: press)
        for far in [false, true] {
            for lower in [false, true] {
                var ctx = g
                ctx.translateBy(x: far ? box.maxX : box.minX, y: lower ? breadth : 0)
                ctx.scaleBy(x: far ? -1 : 1, y: lower ? -1 : 1)
                let paper: Dye = far == lower ? .vermilion : .saffron
                let r = corner
                let d = f.x - start
                let center = CGPoint(x: f.x, y: f.y)
                let foot = CGPoint(x: end - (side && small ? 1.47 : 2.1)*unit, y: r*2.55)
                let lift = min(1, d/(r*2.05))
                let bend = r*0.63 + (2.28*unit-r*0.63)*lift
                // Feather the fixed end into the middle wall.
                var ribbon = Path()
                ribbon.move(to: foot)
                ribbon.addCurve(to: CGPoint(x: start, y: bend),
                                control1: CGPoint(x: foot.x, y: r*1.54),
                                control2: CGPoint(x: start-r*0.8, y: bend))
                ribbon.addCurve(to: CGPoint(x: f.x, y: f.y + f.depth),
                                control1: CGPoint(x: start + d*0.59, y: bend),
                                control2: CGPoint(x: start + d*0.40, y: f.y + f.depth))
                // A second, reverse curl splits off the rising length of paper.
                if d > 0.1 {
                    let size = min(r*0.74, d*0.31, (small && !side ? 0.86 : 0.37)*inset)
                    let bud = CGPoint(x: start + d*(small ? 0.12 : 0.25), y: bend + size*1.03)
                    var back = Path()
                    back.move(to: CGPoint(x: foot.x, y: r*1.85))
                    back.addCurve(to: CGPoint(x: bud.x, y: bud.y + size),
                                  control1: CGPoint(x: foot.x, y: r*1.14),
                                  control2: CGPoint(x: start, y: bud.y + size))
                    back.addPath(spiral(bud, size*1.28, size, .pi/2, 1.36, -1))
                    strip(&ctx, back, .lagoon, 2.4 * unit)
                    line(&ctx, back, Dye.mint.lit, 0.87 * unit)
                }
                strip(&ctx, ribbon, paper, 2.15 * unit)
                roll(&ctx, at: center, rx: f.radius, ry: f.depth, dye: paper,
                     angle: .pi/2, turns: f.turns, sign: -1, weight: 1.53*unit)
            }
        }
    }
}
