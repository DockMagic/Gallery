import SwiftUI

struct Lace {
    struct Mark {
        let point: CGPoint
        let size: CGFloat
        var limit: CGFloat
        let distance: Double

        func render(_ g: inout GraphicsContext, _ strength: Double) {
            let d = min(limit, size * (1 + 0.6 * strength))
            let box = CGRect(x:point.x-d/2,y:point.y-d/2,width:d,height:d)
            g.fill(Path(ellipseIn:box),with:.color(.white.opacity(0.55+0.45*strength)))
        }
    }

    var marks: [Mark] = []
    var panel = Path()

    static func flower(_ centre: CGPoint, radius: CGFloat, add: (CGPoint,CGFloat)->Void) {
        add(centre,1.25)
        for j in 0..<6 {
            let t = CGFloat(j) * .pi / 3
            add(.init(x:centre.x+radius*cos(t),y:centre.y+radius*sin(t)),1.2)
        }
    }

    init(_ r: CGRect, side: Bool) {
        let half = min(r.width,r.height)/2
        let diagonal = hypot(r.width/2,r.height/2)
        var dots: [Mark] = []
        func place(_ p: CGPoint, _ d: CGFloat) {
            let radial = hypot(p.x-r.midX,p.y-r.midY)
            let distance = max(0,min(1,(radial-half+7)/(diagonal-half+7)))
            let inset = min(p.x-r.minX,r.maxX-p.x,p.y-r.minY,r.maxY-p.y)
            let limit = min(d*1.6,2*(8-inset))
            dots.append(Mark(point:p,size:d,limit:limit,distance:distance))
        }
        for i in 0..<4 {
            let long = (i%2 == 1) == side
            let w = i%2 == 0 ? r.width : r.height
            func point(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
                switch i {
                case 0: return .init(x:r.minX+a,y:r.minY+b)
                case 1: return .init(x:r.maxX-b,y:r.minY+a)
                case 2: return .init(x:r.maxX-a,y:r.maxY-b)
                default: return .init(x:r.minX+b,y:r.maxY-a)
                }
            }
            let margin = min(8,w/5)
            let count = max(1,Int(((w-2*margin)/13).rounded()))
            let pitch = (w-2*margin)/CGFloat(count)
            let base: CGFloat = long ? (side ? 3.25 : 1.24) : (side ? 1.9 : 0.1)
            let depth: CGFloat = long ? (side ? 3.65 : 4.35) : (side ? 4.4 : 4.05)
            let radius = pitch*pitch/(8*depth)+depth/2
            let angle = acos(1-depth/radius)
            let divisions = max(6,Int((angle*radius/2.2).rounded())*2)
            let start = point(margin,base)
            if i == 0 { panel.move(to:start) }
            else { panel.addLine(to:start) }
            let previous: CGFloat = long ? (side ? 1.9 : 0.1) : (side ? 3.25 : 1.24)
            let cornerCount = max(2,Int((hypot(margin-previous,margin-base)/2.2).rounded()))
            for k in 1..<cornerCount {
                let f = CGFloat(k)/CGFloat(cornerCount)
                place(point(previous+(margin-previous)*f,margin+(base-margin)*f),1.35)
            }
            place(start,1.35)
            for j in 0..<count {
                let x = margin+(CGFloat(j)+0.5)*pitch
                for k in 1...divisions {
                    let t = angle*(2*CGFloat(k)/CGFloat(divisions)-1)
                    let a = x+radius*sin(t)
                    let b = base+depth-radius*(1-cos(t))
                    let p = point(a,b)
                    panel.addLine(to:p)
                    place(p,1.6)
                    if long && !side {
                        let offset = t-angle/CGFloat(divisions)
                        if abs(offset) < 0.68 {
                            let extra: CGFloat = r.width < r.height*1.18 ? 1.24 : 1.61
                            let outer = x+(radius+extra)*sin(offset)
                            let inner = base+depth-radius+(radius+extra)*cos(offset)
                            place(point(outer,inner),1.27)
                        }
                    } else if long && side && abs(t) > 0.44 && abs(t) < 0.95 {
                        place(point(a+2*sin(t),min(7,b+1.6*cos(t))),1.27)
                    }
                }
                let centre = long ? (side ? 4.15 : 2.58) : (side ? 2.88 : 1.05)
                let petal: CGFloat = long ? (side ? 1.61 : 1.74) : (side ? 1.64 : 1.55)
                Self.flower(.init(x:x,y:centre),radius:petal) { p,d in
                    place(point(p.x,p.y),d)
                }
                for sign: CGFloat in [-1,1] {
                    let y: CGFloat = long ? (side ? 3.23 : 1.32) : (side ? 1.52 : -0.54)
                    place(point(x+sign*pitch*0.29,y),1.2)
                }
            }
        }
        panel.closeSubpath()
        // Reserve a visible gap even when a press lights every dot at once.
        dots.sort { $0.point.x < $1.point.x }
        for i in dots.indices {
            for j in (i+1)..<dots.count {
                let dx = dots[j].point.x-dots[i].point.x
                if dx > 3.1 { break }
                let gap = hypot(dx,dots[j].point.y-dots[i].point.y)-0.42
                dots[i].limit = min(dots[i].limit,gap)
                dots[j].limit = min(dots[j].limit,gap)
            }
        }
        marks = dots.filter { $0.limit > 0.72 }
    }
}
