import SwiftUI

struct Pond {
    let w: Channel
    let size: CGSize
    let controls: [CGRect]
    var extent: CGFloat { w.side ? size.height : size.width }

    func bed(_ g: inout GraphicsContext) {
        let width = w.width
        let bounds = Path(CGRect(origin:.zero,size:size))
        let palette = [0x6fb3b5,0xa0dfdc,0xd3f4ea,0xabe6df,0x71c5cb,0x389ea9]
        g.fill(bounds,with:.linearGradient(Gradient(colors:palette.map{ pigment($0) }),
                                         startPoint:w.point(0,0),endPoint:w.point(0,width)))
        let unit = min(94,width)
        guard unit > 0 else { return }
        for i in 0...Int(extent / (unit * 1.45)) {
            let offset = CGFloat(i) * unit * 1.45
            let opposite = i % 2 == 0
            let pt = w.point(offset + unit * 0.28,opposite ? width*0.24 : width*0.83)
            let glow = pigment(i % 3 == 1 ? 0x379fb4 : 0xfffbd7,0.56)
            g.fill(bounds,with:.radialGradient(Gradient(colors:[glow, glow.opacity(0)]),
                                                center:pt,startRadius:0,endRadius:unit))
        }

        // A pale eddy behind the button end, continuous with the rest of the pool.
        let eddy = w.point(extent-unit*0.17,width*0.34)
        let light = Gradient(colors:[pigment(0xe3ffee,0.1),pigment(0x209ca8,0.36),.clear])
        g.fill(bounds,with:.radialGradient(light,center:eddy,startRadius:0,endRadius:unit*1.1))
        for factor: CGFloat in [0.32,0.54,0.79] {
            let radius = factor * unit
            let oval = CGRect(x:eddy.x-radius,y:eddy.y-radius*0.83,width:radius*2,height:radius*1.66)
            g.stroke(Path(ellipseIn:oval),with:.color(.white.opacity(0.56)),lineWidth:1.65)
        }

        // Small groups of river stones, composed in screen coordinates for either bank.
        let stride = unit * 1.33
        let n = max(1,Int(extent / stride))
        let colors = [0x467b83,0x7e968e,0x708690,0x91afa3,0x487c88,0xa7ab93]
        for i in 0..<n {
            let seed = CGFloat(i) * 31.56
            let base = (CGFloat(i)+0.46+0.12*cos(seed*2.4)) * extent / CGFloat(n)
            for j in 0..<(i % 3 == 0 ? 4 : 3) {
                let a = base + [0.0,0.29,-0.245,-0.31][j] * unit
                let r = max(5.8,unit * [0.176,0.124,0.105,0.086][j] * (1 + 0.17 * sin(seed + CGFloat(j))))
                let inset = max(r * 1.2 + 2.1, r + unit * [0.054,0.104,0.033,0.24][j])
                let b = (i % 2 == 0) ? width-inset : inset
                let at = w.point(a,b)
                let safe = CGRect(origin:.zero,size:size).insetBy(dx:r*1.18+2,dy:r*1.18+2)
                let footprint = CGRect(x:at.x-r*1.17,y:at.y-r*1.17,width:2.34*r,height:2.34*r)
                if safe.contains(at) && !controls.contains(where: { $0.intersects(footprint) }) {
                    stone(g,at,r,seed + CGFloat(j)*1.4,colors[(i*2+j)%colors.count])
                }
            }
        }
        // A loose network of sunlit caustics. Adjacent cells share curved edges.
        let cell = unit * 0.66
        func vertex(_ i: Int, _ j: Int) -> CGPoint {
            let q = CGFloat(17*i + 53*j)
            let along = CGFloat(i) + 0.26*cos(q*1.26)
            let cross = CGFloat(j)*0.64 + 0.18*sin(q*0.98)
            return w.point(along*cell, cross*cell)
        }
        var rays = Path(), glints = Path()
        for i in -1...Int(extent/cell)+1 {
            for j in -1...Int(width/(cell*0.64))+1 {
                let pt = vertex(i,j)
                for next in [vertex(i+1,j),vertex(i,j+1)] {
                    let dx = next.x-pt.x, dy = next.y-pt.y
                    let bend = 0.33*sin(CGFloat(i*3-j*8)+dy*0.54)
                    let q = CGPoint(x:pt.x+dx*0.56-dy*bend,y:pt.y+dy*0.56+dx*bend)
                    rays.move(to:pt)
                    rays.addQuadCurve(to:next,control:q)
                    glints.move(to:pt)
                    glints.addQuadCurve(to:next,control:q)
                    glints.addQuadCurve(to:pt,control:CGPoint(x:q.x+2.8,y:q.y-3.6))
                }
            }
        }
        g.stroke(rays,with:.color(.white.opacity(0.12)),lineWidth:4)
        g.fill(glints,with:.color(.white.opacity(0.36)))
    }

    private func stone(_ context: GraphicsContext,_ at: CGPoint,_ r: CGFloat,_ turn: CGFloat,_ color: Int) {
        var g = context
        g.translateBy(x:at.x,y:at.y)
        g.scaleBy(x:r,y:r)
        var pebble = Path()
        pebble.move(to:CGPoint(x:-1,y:0.12))
        pebble.addCurve(to:CGPoint(x:0.35,y:-0.8),control1:CGPoint(x:-1.08,y:-0.41),control2:CGPoint(x:-0.36,y:-0.85))
        pebble.addCurve(to:CGPoint(x:0.84,y:0.51),control1:CGPoint(x:0.96,y:-0.75),control2:CGPoint(x:1.2,y:0.1))
        pebble.addCurve(to:CGPoint(x:-1,y:0.12),control1:CGPoint(x:0.38,y:1.02),control2:CGPoint(x:-0.94,y:0.86))
        pebble = pebble.applying(.init(rotationAngle:turn))
        g.fill(pebble.offsetBy(dx:0.06,dy:0.16),with:.color(pigment(0x175864,0.34)))
        let wash = Gradient(colors:[pigment(0xe9eed7),pigment(color,0.84),pigment(0x21516a,0.9)])
        g.fill(pebble,with:.radialGradient(wash,center:CGPoint(x:-0.38,y:-0.57),startRadius:0,endRadius:1.52))
        g.stroke(pebble,with:.color(.white.opacity(0.39)),lineWidth:0.075)
    }

    struct Leaf {
        let center: CGPoint
        let radius, angle: CGFloat
    }

    func floatingLeaves(time: Double) -> [Leaf] {
        guard w.width >= 28, w.span > 36 else { return [] }
        let count = min(5, max(1,Int(w.span / (w.width * 3.7))+1))
        var floating = [Leaf]()
        for i in 0..<count {
            let t = time * 0.26 + CGFloat(i)*2.34
            let r = min(19, w.width * (i % 2 == 0 ? 0.23 : 0.2), w.span * 0.23)
            let anchor = (CGFloat(i) + (i % 2 == 0 ? 0.32 : 0.66)) / CGFloat(count)
            let a = w.start + r + (w.span-2*r)*anchor + 0.6*r*sin(t)
            let b = w.width * (i % 2 == 0 ? 0.78 : 0.22) + r * 0.4 * cos(1.3*t)
            let at = w.point(max(w.start+r,min(w.end-r,a)), max(r+1,min(w.width-r-1,b)))
            let angle = 0.56 + CGFloat(i)*1.48 + 0.26*cos(t)
            floating.append(Leaf(center:at,radius:r,angle:angle))
        }
        return floating
    }

    func leaves(_ context: GraphicsContext, time: Double) {
        for (i,fallen) in floatingLeaves(time:time).enumerated() {
            let at = fallen.center
            let r = fallen.radius
            var g = context
            g.translateBy(x:at.x,y:at.y)
            g.rotate(by:.radians(fallen.angle))
            g.scaleBy(x:r,y:r)
            var leaf = Path()
            leaf.move(to:CGPoint(x:-0.62,y:0))
            leaf.addQuadCurve(to:CGPoint(x:0.96,y:-0.14),control:CGPoint(x:-0.14,y:-0.88))
            leaf.addQuadCurve(to:CGPoint(x:-0.62,y:0),control:CGPoint(x:0.24,y:0.83))
            g.fill(leaf.offsetBy(dx:0,dy:0.1),with:.color(pigment(0x163d40,0.32)))
            let shades = i % 2 == 0 ? [0xc64908,0xffaf13,0xffed7d] : [0x9d220c,0xf75714,0xffbf4b]
            g.fill(leaf,with:.linearGradient(Gradient(colors:shades.map{pigment($0)}),
                                            startPoint:CGPoint(x:0,y:0.35),endPoint:CGPoint(x:0,y:-0.42)))
            var stem = Path()
            stem.move(to:CGPoint(x:-0.98,y:0.16))
            stem.addQuadCurve(to:CGPoint(x:0.75,y:-0.12),control:CGPoint(x:-0.19,y:-0.1))
            g.stroke(stem,with:.color(pigment(0x924224)),lineWidth:0.08)
        }
    }
}

func ripple(_ ctx: GraphicsContext, center: CGPoint, radius: CGFloat, strength: CGFloat) {
    var g = ctx
    g.opacity = strength
    let box = CGRect(x:center.x-radius,y:center.y-radius*0.81,width:radius*2,height:radius*1.62)
    g.stroke(Path(ellipseIn:box.offsetBy(dx:0,dy:1.2)),with:.color(pigment(0x0b8593,0.64)),lineWidth:1.7)
    g.stroke(Path(ellipseIn:box),with:.color(.white),lineWidth:1.8)
}
