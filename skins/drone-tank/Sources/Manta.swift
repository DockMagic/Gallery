import SwiftUI

struct Projection {
    let ca: Double
    let sa: Double
    let depth: Double
    let cycle: Double
    let size: Double

    init(_ ray: Ray, side: Bool, t: Double) {
        cycle = t*(1.14 + ray.phase*0.04) + ray.phase
        ca = cos(ray.heading)
        sa = sin(ray.heading)
        depth = side ? 0.79 : 0.53
        size = ray.size
    }

    func point(_ x: Double, _ y: Double) -> CGPoint {
        let flap = 0.113*x*x*sin(cycle - 1.8*abs(x))
        return CGPoint(x: size*(ca*x-sa*y), y:size*((sa*x+ca*y)*depth+flap))
    }

    func tip(_ sign: Double) -> CGPoint { point(sign*0.98,-0.30+0.075*sin(cycle-0.8)) }
    var tailEnd: CGPoint { point(0.19*sin(cycle-1.6),1.02) }
}

extension Ray {
    // Dorsal mesh in body space. Yaw the whole ray before projecting depth,
    // then flex the tips and let the tail lag the wing stroke.
    func draw(_ ctx: inout GraphicsContext, light: Light, side: Bool, t: Double) {
        var g = ctx
        g.translateBy(x: center.x, y: center.y)
        g.opacity = min(1, brightness*0.95 + 0.05)
        let view = Projection(self,side:side,t:t)
        let point = view.point
        func poly(_ points: [CGPoint], closed: Bool = false) -> Path {
            var p = Path()
            p.addLines(points)
            if closed { p.closeSubpath() }
            return p
        }
        let small = size < 16
        let weight = min(1.4,max(0.85,size/28))
        let beam = light.beam
        let ice = Color(red:0.97-light.day*0.25, green:0.88+0.12*light.day,blue:1)
        glow(&g,center:.zero,rx:size*1.45,ry:size*0.84,color:beam.opacity(0.43))
        let root = point(0,0.33)
        let nose = point(0,-0.45)
        let keel = point(0,-0.07)
        var edge = Path(), lattice = Path(), ribs = Path()
        var tail = Path()
        tail.move(to:root)
        tail.addCurve(to:view.tailEnd,
                      control1:point(0,0.67),control2:point(0.18*sin(view.cycle),0.76))
        g.stroke(tail,with:.color(beam.opacity(0.42)),lineWidth:2.5*weight)
        g.stroke(tail,with:.color(ice),lineWidth:weight)
        for sign in [-1.0,1.0] {
            func v(_ x: Double, _ y: Double) -> CGPoint { point(x*sign,y) }
            let brow = v(0.16,-0.51)
            let shoulder = v(0.31,-0.35)
            let joint = v(0.58,-0.26)
            let tip = view.tip(sign)
            let outer = v(0.72,0.03)
            let inner = v(0.43,0.19)
            let heel = v(0.19,0.45)
            let hub = v(0.23,0.02)
            let contour = [nose,brow,shoulder,joint,tip,outer,inner,heel,root]
            let wing = poly(contour,closed:true)
            g.fill(wing,with:.linearGradient(Gradient(colors:[light.deep,beam.opacity(0.15),light.deep.opacity(0.58)]),
                                           startPoint:keel,endPoint:tip))
            g.fill(poly([brow,hub,tip,shoulder],closed:true),with:.color(beam.opacity(0.31)))
            g.fill(poly([keel,hub,heel],closed:true),with:.color(beam.opacity(0.52)))
            edge.addPath(poly(contour))
            ribs.addPath(poly([nose,hub,root]))
            ribs.addPath(poly([hub,tip]))
            if !small {
                lattice.addPath(poly([brow,hub,outer,joint,inner,hub,shoulder,keel,heel]))
                lattice.addPath(poly([keel,hub,joint]))
            } else {
                lattice.addPath(poly([joint,hub,inner]))
            }
        }
        g.stroke(edge,with:.color(beam.opacity(0.36)),style:StrokeStyle(lineWidth:weight*3.9,lineJoin:.round))
        g.stroke(lattice,with:.color(beam),lineWidth:0.89*weight)
        g.stroke(ribs,with:.color(ice),lineWidth:1.03*weight)
        g.stroke(edge,with:.color(ice),style:StrokeStyle(lineWidth:1.46*weight,lineJoin:.round))
        let spine = poly([nose,point(0.105,-0.08),root,point(-0.105,-0.08)],closed:true)
        g.fill(spine,with:.color(beam))
        g.stroke(spine,with:.color(ice),lineWidth:weight)
        glow(&g,center:keel,rx:weight*6,ry:weight*6,color:ice)
        g.fill(Path(ellipseIn:CGRect(x:keel.x-weight*1.6,y:keel.y-weight*1.6,width:weight*3.2,height:weight*3.2)),with:.color(.white))
    }
}
