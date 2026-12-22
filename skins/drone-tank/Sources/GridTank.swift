import SwiftUI

struct GridTank {
    let bounds: CGRect
    let side: Bool
    let light: Light
    let focus: CGRect?

    var width: CGFloat { bounds.width }
    var height: CGFloat { bounds.height }
    var unit: CGFloat { side ? width : height }

    // Project the mesh onto a local convex lens. Displacement goes smoothly
    // to zero at its rim, so there is no seam where the grid flattens out.
    func warp(_ p: CGPoint) -> CGPoint {
        guard let r = focus else { return p }
        let x = p.x - r.midX, y = p.y - r.midY
        let a = x / (r.width * 0.66), b = y / (r.height * 0.8)
        let d = max(0, 1 - a*a - b*b)
        return CGPoint(x: p.x + x*d*d*0.67, y: p.y + y*d*d*0.75)
    }

    func line(_ path: inout Path, _ p: CGPoint, _ q: CGPoint) {
        path.move(to: warp(p))
        if let r = focus {
            let region = r.insetBy(dx: -r.width*0.18, dy: -r.height*0.32)
            let dx = q.x - p.x, dy = q.y - p.y
            let useX = abs(dx) > abs(dy)
            let start = useX ? p.x : p.y
            let span = useX ? dx : dy
            let low = useX ? region.minX : region.minY
            let high = useX ? region.maxX : region.maxY
            if abs(span) > 3 {
                let u = (low-start)/span, v = (high-start)/span
                let from = max(0, min(u,v)), to = min(1, max(u,v))
                if from < to {
                    let n = max(1, Int(ceil(abs(span)*(to-from)/3)))
                    for i in 0...n {
                        let f = from + (to-from)*CGFloat(i)/CGFloat(n)
                        path.addLine(to: warp(CGPoint(x:p.x+dx*f,y:p.y+dy*f)))
                    }
                }
            }
        }
        path.addLine(to: warp(q))
    }

    func paint(_ g: inout GraphicsContext) {
        guard unit > 0, !bounds.isEmpty else { return }
        let void = Color(red: 0.007, green: 0.021, blue: 0.075)
        let water = Color(red: 0.022, green: 0.066, blue: 0.16)
        let start = CGPoint.zero
        let end = CGPoint(x: side ? width : 0, y: side ? 0 : height)
        let rect = Path(bounds)
        g.fill(rect, with: .color(void))
        g.fill(rect, with: .linearGradient(Gradient(colors: [light.deep.opacity(0.73),water,void,water,light.deep.opacity(0.92)]),
                                           startPoint: start, endPoint: end))
        let length = side ? height : width
        // Reflected light at both windows, including the control end.
        for f in [0.04, 0.51, 0.98] {
            let across = f == 0.51 ? 0.08 : 0.95
            glow(&g, center: CGPoint(x: width*(side ? across : f), y: height*(side ? f : across)),
                 rx: side ? unit : unit*2.8, ry: side ? unit*2.1 : unit,
                 color: light.beam.opacity(0.26))
        }
        if let r = focus {
            glow(&g, center: r.center, rx: r.width*0.76, ry: r.height*0.92, color: light.beam.opacity(0.63))
        }
        func mesh(_ path: Path, _ opacity: Double) {
            g.stroke(path, with: .color(light.beam.opacity(opacity)), lineWidth: 0.72)
            if let r = focus {
                var ctx = g
                ctx.clip(to: Path(r.insetBy(dx: -r.width*0.2, dy: -r.height*0.3)))
                let shade = GraphicsContext.Shading.radialGradient(Gradient(colors: [light.ice.opacity(0.9),light.beam.opacity(0.0)]), center:r.center, startRadius: min(r.width,r.height)*0.25, endRadius:max(r.width,r.height)*0.69)
                ctx.stroke(path, with: shade, lineWidth: 1.1)
            }
        }

        // The back wall is a finer lattice far behind two perspective planes.
        let step = max(7, unit*0.205)
        var back = Path()
        for x in stride(from: width/2 - ceil(width/2/step)*step, through: width, by: step) {
            line(&back, CGPoint(x:x,y:0), CGPoint(x:x,y:height))
        }
        for y in stride(from: height/2 - ceil(height/2/step)*step, through: height, by: step) {
            line(&back, CGPoint(x:0,y:y), CGPoint(x:width,y:y))
        }
        mesh(back, 0.17)

        // On side Docks the planes are the tank's two side walls. Both
        // converge toward a point above centre, leaving the vertical axis upright.
        for near in [false,true] {
            var plane = Path()
            let depth = unit * (side ? 0.28 : near ? 0.37 : 0.24)
            let pitch = unit * (side ? 0.51 : 0.59)
            func point(_ s: CGFloat, _ z: CGFloat) -> CGPoint {
                let cross = near ? unit - z*depth : z*depth
                return side ? CGPoint(x: cross,y:s) : CGPoint(x:s,y:cross)
            }
            for z in [0.03,0.49,0.79,1.0] {
                line(&plane,point(0,z),point(length,z))
            }
            let eye = length * (side ? 0.34 : 0.48)
            let inset = side ? 0.24 : 0.19
            for s in stride(from: eye - ceil(length/pitch)*pitch, through: length*1.5, by:pitch) {
                line(&plane,point(s,0),point(s+(eye-s)*inset,1))
            }
            mesh(plane, near ? 0.52 : 0.37)
        }
    }
}
