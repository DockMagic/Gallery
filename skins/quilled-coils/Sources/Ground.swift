import SwiftUI

extension PaperLayout {
    func ground(_ g: inout GraphicsContext) {
        let u = min(1.42, breadth / 77)
        let stock = CGRect(x: 4*u, y: 5.5*u, width: length - 8*u, height: breadth - 11*u)
        let base = Path(roundedRect: stock, cornerRadius: 11*u)
        g.fill(base, with: .color(hollow))
        strip(&g, base, .lagoon, 2.6*u)

        // Pack unequal rolls into each run. Rescale the final group together
        // so even the last winding is whole, including on the return edges.
        func fringe(_ ctx: inout GraphicsContext, length span: Double, seed: UInt64) {
            guard span > 7 else { return }
            var random = Variation(state: seed)
            var weights = [Double]()
            var total = 0.0
            while total < span - 6*u {
                let width = (10.4 + random.next()*10.6 + (random.next() < 0.24 ? 10 : 0)) * u
                total += width
                weights.append(width)
            }
            var x = 0.0
            var color = 0
            let dyes: [Dye] = [.sea, .lagoon, .mint, .lagoon, .sea, .vermilion, .saffron, .lagoon]
            for w in weights {
                let width = span*w/max(0.01,total)
                let radius = min(width*0.465, 7.8*u)
                let height = radius * (0.72 + 0.23*random.next())
                let y = height + 1.42 + random.next()*0.99*u
                let c = CGPoint(x: x+width/2, y: y)
                if random.next() > 0.27 { color = (color + 1) % dyes.count }
                let angle = (0.08 + random.next()*0.78)*Double.pi
                if width > 20*u {
                    // One end of the strip is pinched into a long scroll.
                    var scroll = ctx
                    scroll.translateBy(x: c.x, y: c.y)
                    if random.next() < 0.5 { scroll.scaleBy(x: -1, y: 1) }
                    let a = width*0.49
                    let b = height
                    let core = CGPoint(x: -a+b, y: 0)
                    var loop = Path()
                    loop.move(to: CGPoint(x: core.x, y: -b))
                    loop.addCurve(to: CGPoint(x: a, y: b*0.55),
                                  control1: CGPoint(x: a*0.35, y: -b),
                                  control2: CGPoint(x: a*0.62, y: b*0.2))
                    loop.addCurve(to: CGPoint(x: core.x, y: b),
                                  control1: CGPoint(x: a*0.4, y: b*0.41),
                                  control2: CGPoint(x: 0, y: b))
                    loop.addArc(center: core, radius: b, startAngle: .degrees(90),
                                endAngle: .degrees(270), clockwise: false)
                    scroll.fill(loop, with: .color(dyes[color].dark))
                    strip(&scroll, loop, dyes[color], 1.62*u)
                    let coil = spiral(core, b*1.24, b, .pi/2, 1.86, -1)
                    strip(&scroll, coil, dyes[color], 1.45*u)
                } else {
                    roll(&ctx, at: c, rx: width*0.48, ry: height, dye: dyes[color],
                         angle: angle, turns: 1.42+random.next()*0.63,
                         sign: random.next() < 0.48 ? 1 : -1, weight: 1.5*u)
                }
                x += width
            }
        }
        for end in [false,true] {
            var edge = g
            edge.translateBy(x: 2*u, y: end ? breadth : 0)
            edge.scaleBy(x: 1, y: end ? -1 : 1)
            fringe(&edge, length: length - 4*u, seed: end ? 47 : 281)
            var tip = g
            tip.translateBy(x: end ? length : 0, y: 11*u)
            tip.scaleBy(x: end ? -1 : 1, y: 1)
            tip.concatenate(swapAxes)
            fringe(&tip, length: breadth - 22*u, seed: end ? 381 : 89)
        }
        // The same rolls form the backing for the hardware at either end.
        // The cream button wells and the divider are laid over them last.
        if !side {
            for (box, _, _) in buttons {
                for right in [false,true] {
                    let x = right ? box.maxX + 3*u : box.minX - 5*u
                    let y = box.midY + (right ? -1 : 1) * u
                    let rx = min(8.9*u, min(x, length-x) - 1.6)
                    let ry = min(10.2*u, min(y, breadth-y) - 1.6)
                    if min(rx, ry) > 3 {
                        roll(&g, at: CGPoint(x: x, y: y), rx: rx, ry: ry,
                             dye: right ? .lagoon : .sea, angle: right ? 2.4 : 0.55,
                             turns: right ? 2.48 : 2.18, sign: right ? -1 : 1, weight: 1.7*u)
                    }
                }
            }
        }
        if let divider {
            var bed = g
            bed.translateBy(x: divider.midX + 1.8*u, y: 8*u)
            bed.concatenate(swapAxes)
            fringe(&bed, length: breadth-16*u, seed: 605)
            if !side {
                var other = g
                other.translateBy(x: divider.midX - 1.8*u, y: 8*u)
                other.scaleBy(x: -1, y: 1)
                other.concatenate(swapAxes)
                fringe(&other, length: breadth-16*u, seed: 122)
            }
            let spine = Path(roundedRect: divider.insetBy(dx: -2.1*u, dy: -1.35*u), cornerRadius: 2.4*u)
            strip(&g, spine, .saffron, 1.42*u)
            g.fill(spine, with: .color(cream))
        }
    }

    func seat(_ g: inout GraphicsContext, _ box: CGRect, _ down: Bool, _ over: Bool) {
        let u = min(1.42, breadth/77)
        if side && box.midX < length/2 && box.width < breadth*0.25 {
            for k in [-1.0, 1.0] {
                let c = CGPoint(x: box.midX, y: box.midY+k*(box.height/2+7.6*u))
                roll(&g, at: c, rx: 7.8*u, ry: 6.4*u, dye: .lagoon, angle: k, turns: 1.9, sign: k, weight: 1.48*u)
            }
        }
        let circle = Path(ellipseIn: box.insetBy(dx: 0.15, dy: 0.15))
        let surround = Path(ellipseIn: box.insetBy(dx: -1.65, dy: -1.65))
        strip(&g, surround, over || down ? .vermilion : .lagoon, 2.2)
        strip(&g, circle, .saffron, 1.65)
        g.fill(circle, with: .color(down ? ink(0xEDC486) : cream))
    }
}
