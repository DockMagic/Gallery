import SwiftUI

struct Climber: View {
    let tile: CGRect
    let layout: Layout
    let instant: Bool
    @State private var grown = false
    var body: some View {
        let pair = [-1.0, 1.0].map { Vine(tile: tile, sign: CGFloat($0), layout: layout) }
        Vines(pair: pair, layout: layout, length: instant || grown ? 1 : 0)
            .onAppear {
                if !instant { withAnimation(.easeInOut(duration: 1.08)) { grown = true } }
            }
    }
}

struct Vine {
    let points: [CGPoint]
    let widths: [CGFloat]
    let leaf: Path
    let petal: Path
    let startOfCoil: Int
    let bud: Path

    init(tile: CGRect, sign: CGFloat, layout: Layout) {
        let side = layout.side
        let h = tile.height
        let edge = sign < 0 ? tile.minX : tile.maxX
        let gap = layout.gaps.first { rect in
            sign < 0 ? rect.maxX == edge : rect.minX == edge
        }
        let dx = side ? layout.clear : min(gap?.width ?? 9, 14)
        let above = side ? min(layout.gaps.first { $0.maxY == tile.minY }?.height ?? 7, 10) : layout.clear
        let below = side ? min(layout.gaps.first { $0.minY == tile.maxY }?.height ?? 7, 10) : layout.clear
        let reach = min(tile.width * 0.31, 38)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: edge + sign*x, y: tile.minY + y)
        }
        var nodes = [p(-reach, -above*0.32)]
        var sizes = [CGFloat(1.15)]
        func curve(_ a: CGPoint, _ b: CGPoint, _ end: CGPoint, _ width: CGFloat) {
            let start = nodes.last!, w = sizes.last!
            for i in 1...22 {
                let t = CGFloat(i)/22, u = 1-t
                let k = u*u*u, l = 3*u*u*t, m = 3*u*t*t, n = t*t*t
                nodes.append(CGPoint(x: start.x*k + a.x*l + b.x*m + end.x*n,
                                     y: start.y*k + a.y*l + b.y*m + end.y*n))
                sizes.append(w + (width-w)*t)
            }
        }
        let stroke = min(4.6, dx*0.57)
        let bend: CGFloat = sign < 0 ? 0.235 : 0.285
        curve(p(-reach*0.48, -above*1.16), p(dx*0.696, -above*0.83),
              p(dx*0.696, 0.025*h), stroke)
        curve(p(dx*0.696, 0.16*h), p(dx*0.085, (bend-0.12)*h),
              p(dx*0.085, bend*h), stroke*0.53)
        curve(p(dx*0.085, (bend+0.15)*h), p(dx*0.744, 0.35*h),
              p(dx*0.744, 0.48*h), stroke*0.83)
        let rx = side ? min(8.7, tile.width*0.13) : dx*0.383
        let ry = side ? below*0.405 : min(h*0.17, 9.2)
        let cx = side ? -rx*1.34 : dx*0.50
        let cy = side ? h + below*0.50 : h - ry*0.58
        if side {
            curve(p(dx*0.744, h*0.65), p(dx*0.04, h*0.65), p(dx*0.62, h-3), stroke*0.66)
            curve(p(dx*0.66, h+below*0.85), p(cx*0.24, cy+ry), p(cx, cy+ry), 1.75)
        } else {
            curve(p(dx*0.744, 0.64*h), p(cx-rx, cy-ry*1.13), p(cx-rx, cy), 2.35)
        }
        startOfCoil = nodes.count-1
        for i in 1...80 {
            let f = CGFloat(i)/80
            let angle = f * 3.10 * .pi
            let r = 1-0.89*f
            let u = side ? -sin(angle) : -cos(angle)
            let v = side ? cos(angle) : sin(angle)
            nodes.append(p(cx + rx*r*u, cy + ry*r*v))
            sizes.append((side ? 1.75 : 2.35) * (1-0.72*f))
        }
        points = nodes
        widths = sizes

        // A lancet leaf sprouts from the turn, leaving the middle of the lower edge open.
        let base = side ? cx-rx*0.82 : dx*0.71
        let tip = -min(tile.width*0.40, side ? 33 : 27)
        func blade(_ spread: CGFloat, _ fraction: CGFloat) -> Path {
            func q(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                p(base + (tip-base)*u*fraction, h+below*(0.47+spread*v))
            }
            var path = Path()
            path.move(to: q(0, 0.16))
            path.addCurve(to: q(1,-0.34), control1: q(0.35,-0.86), control2: q(0.67,0.02))
            path.addCurve(to: q(0,0.16), control1: q(0.63,0.60), control2: q(0.22,0.61))
            return path
        }
        leaf = blade(1, 1)
        petal = blade(0.55, 0.69)
        var flower = Path()
        flower.move(to: p(-reach*0.90, -above*0.36))
        flower.addCurve(to: p(-reach*0.26, -above*0.22),
                        control1: p(-reach*0.77, -above*1.08), control2: p(-reach*0.36, -above*0.84))
        flower.addQuadCurve(to: p(-reach*0.90, -above*0.36), control: p(-reach*0.53, above*0.10))
        bud = flower
    }

    // Offset the sampled centreline along its normals for a continuous taper into the spiral.
    func ribbon(_ growth: CGFloat, expansion: CGFloat = 0) -> Path {
        let progress = max(0, min(growth, 1))
        let split = CGFloat(startOfCoil)
        let n = progress < 0.72 ? split * progress/0.72 : split + (progress-0.72)/0.28*80
        let end = min(points.count-1, Int(n.rounded()))
        guard end > 0 else { return Path() }
        var path = Path(), returns = [CGPoint]()
        for i in 0...end {
            let a = points[max(0, i-1)], b = points[min(i+1, points.count-1)]
            let x = b.x-a.x, y = b.y-a.y
            let scale = (0.5*widths[i] + expansion) / max(hypot(x,y), 0.001)
            let left = CGPoint(x: points[i].x - scale*y, y: points[i].y + scale*x)
            if i == 0 { path.move(to: left) } else { path.addLine(to: left) }
            returns.append(CGPoint(x: points[i].x + scale*y, y: points[i].y - scale*x))
        }
        for point in returns.reversed() { path.addLine(to: point) }
        path.closeSubpath()
        return path
    }
}

struct Vines: View, Animatable {
    let pair: [Vine]
    let layout: Layout
    var length: CGFloat
    var animatableData: CGFloat {
        get { length }
        set { length = newValue }
    }

    var body: some View {
        Canvas { g, _ in
            g.clip(to: layout.excluded, options: .inverse)
            for (i, vine) in pair.enumerated() {
                let t: CGFloat = min(1, length * (i == 0 ? 1.08 : 1))
                if t > 0 {
                    var bud = g
                    bud.opacity = min(1, Double(t)*6)
                    bud.line(vine.bud, Ink.dark, 1.5)
                    bud.fill(vine.bud, with: .color(Ink.rose))
                }
                g.fill(vine.ribbon(t, expansion: 0.67), with: .color(Ink.cream))
                g.fill(vine.ribbon(t), with: .linearGradient(
                    Gradient(colors: [Ink.dark, Ink.olive, layout.pressed ? Ink.olive : Ink.wine]),
                    startPoint: vine.points[0], endPoint: vine.points.last!))
                if t > 0.73 {
                    var leaf = g
                    leaf.opacity = min(1, (Double(t)-0.73)*5)
                    leaf.line(vine.leaf, Ink.cream, 2.3)
                    leaf.fill(vine.leaf, with: .color(Ink.olive))
                    leaf.line(vine.leaf, Ink.dark, 0.75)
                    leaf.fill(vine.petal, with: .color(Ink.gold))
                }
            }
        }
    }
}
