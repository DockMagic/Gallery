import SwiftUI

// Sample the curved centreline once, then offset along its local normal.
struct Vein {
    var points: [CGPoint] = []
    var widths: [CGFloat] = []
    static func thickness(_ height: CGFloat) -> CGFloat {
        let t = min(1,max(0,height))
        return 2 + 4.8*t*t*(3-2*t)
    }

    init(_ path: Path, rib: CGFloat, crown: CGFloat, trunk: Bool = false) {
        var samples = [CGPoint]()
        path.forEach { element in
            switch element {
            case let .move(to:p), let .line(to:p): samples.append(p)
            case let .curve(to:end,control1:a,control2:b):
                guard let start = samples.last else { return }
                for n in 1...16 {
                    let t = CGFloat(n)/16, u = 1-t
                    func value(_ x: CGFloat,_ y: CGFloat,_ z: CGFloat,_ w: CGFloat) -> CGFloat {
                        u*u*u*x + 3*u*u*t*y + 3*u*t*t*z + t*t*t*w
                    }
                    samples.append(CGPoint(x:value(start.x,a.x,b.x,end.x),y:value(start.y,a.y,b.y,end.y)))
                }
            default: break
            }
        }
        points = samples
        widths = samples.enumerated().map { i,p in
            if trunk { return 2*(rib-crown)*max(0,1-pow(CGFloat(max(0,i-1))/16,1.35)) }
            return Self.thickness((p.y-crown)/max(1,rib-crown))
        }
    }

    func ribbon(_ scale: CGFloat) -> Path {
        var left = [CGPoint](), right = [CGPoint]()
        for i in points.indices {
            let a = points[max(0,i-1)], b = points[min(points.count-1,i+1)]
            let dx = b.x-a.x, dy = b.y-a.y
            let s = widths[i]*scale*0.5/max(0.01,hypot(dx,dy))
            left.append(CGPoint(x:points[i].x-dy*s,y:points[i].y+dx*s))
            right.append(CGPoint(x:points[i].x+dy*s,y:points[i].y-dx*s))
        }
        var path = Path()
        path.addLines(left + right.reversed())
        path.closeSubpath()
        return path
    }
}
