import SwiftUI

struct Glint {
    let frame: CGRect

    // Reserve the complete bounding rectangle, including both vertical tips.
    static func positions(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect]) -> [Glint] {
        let bounds = CGRect(origin:.zero,size:size)
        let occupied = tiles + controls
        var stars: [Glint] = []
        let spacing = side ? min(18,size.width*0.30) : 18
        func place(_ center: CGPoint, width: CGFloat, height: CGFloat) -> Bool {
            guard width >= 5.5, height >= 7 else { return false }
            let box = CGRect(x:center.x-width/2,y:center.y-height/2,width:width,height:height)
            guard bounds.contains(box), !occupied.contains(where: { $0.intersects(box) }),
                  !stars.contains(where: { $0.frame.insetBy(dx:-spacing,dy:-spacing).intersects(box) })
            else { return false }
            stars.append(Glint(frame: box))
            return true
        }
        if side {
            let first = tiles.map(\.minY).min() ?? 26
            let last = tiles.map(\.maxY).max() ?? size.height-36
            let x = min(12,size.width*0.218)
            for (cx,cy) in [(x,first/2),(size.width-x,first/2),(size.width-7.5,last+9),(7.5,last+9),(size.width-5.5,last+8),(5.5,last+8)] {
                for diameter in [16.0,14.0,12.0,10.0,8.0] {
                    if place(CGPoint(x:cx,y:cy), width:diameter*0.88, height:diameter) { break }
                }
                if stars.count == 3 { break }
            }
        } else {
            let xs = tiles.sorted { $0.minX < $1.minX }
            let mid = size.height/2
            let end = controls.map(\.maxX).max() ?? xs.last?.maxX ?? 0
            let w = min(14,size.width-end-1)
            _ = place(CGPoint(x:size.width-(size.width-end)/2,y:mid),width:w,height:17)
            if let first = xs.first {
                _ = place(CGPoint(x: first.minX/2, y: mid), width:min(10,first.minX-0.5),height:15)
            }
            if let last = xs.last, xs.count < 3 {
                let available = (controls.map(\.minX).min() ?? size.width)-last.maxX
                _ = place(CGPoint(x:last.maxX+available/2,y:size.height*0.29),
                          width:min(10,available-0.2),height:12)
            }
            for fraction in [0.19,0.59].prefix(xs.count < 3 ? 1 : 2) {
                let pairs = zip(xs,xs.dropFirst()).sorted {
                    abs($0.0.maxX-size.width*fraction) < abs($1.0.maxX-size.width*fraction)
                }
                for (a,b) in pairs {
                    let center = CGPoint(x:(a.maxX+b.minX)/2, y: size.height*(fraction < 0.5 ? 0.31 : 0.69))
                    if place(center,width:min(10,b.minX-a.maxX-0.1),height:14) { break }
                }
            }
        }
        return stars.sorted { side ? $0.frame.midY < $1.frame.midY : $0.frame.midX < $1.frame.midX }
    }

    func draw(_ g: inout GraphicsContext, pulse: Double) {
        let center = CGPoint(x:frame.midX,y:frame.midY)
        let rx = frame.width/2
        let ry = frame.height/2
        func shape(_ scale: CGFloat) -> Path {
            let x = (rx-0.55)*scale, y = (ry-0.55)*scale
            func p(_ a: CGFloat,_ b: CGFloat) -> CGPoint { CGPoint(x:center.x+a*x,y:center.y+b*y) }
            var path = Path()
            path.move(to:p(0,-1))
            path.addQuadCurve(to:p(1,0),control:p(0.16,-0.13))
            path.addQuadCurve(to:p(0,1),control:p(0.16,0.13))
            path.addQuadCurve(to:p(-1,0),control:p(-0.16,0.13))
            path.addQuadCurve(to:p(0,-1),control:p(-0.16,-0.13))
            return path
        }
        let flare = shape(0.91 + pulse*0.09)
        g.fill(flare,with:.color(.white))
        g.stroke(flare,with:.color(ink(0x2f2766,1-pulse*0.42)),
                 style:StrokeStyle(lineWidth:1.05,lineJoin:.round))
        if pulse > 0 {
            let halo = Gradient(colors:[.white.opacity(pulse),.white.opacity(pulse*0.7),.clear])
            g.fill(Path(ellipseIn:frame),with:.radialGradient(halo,center:center,startRadius:0,endRadius:rx))
        }
    }
}
