import SwiftUI

struct Plate {
    var g: GraphicsContext
    func line(_ a:CGPoint,_ b:CGPoint,_ alpha:Double = 1,_ width:Double = 0.7) {
        var p = Path()
        p.move(to:a)
        p.addLine(to:b)
        g.stroke(p,with:.color(.white.opacity(alpha)),lineWidth:width)
    }
    func stars(_ size: CGSize, _ count:Int) {
        for i in 1...count {
            let x = Double((i*277)%997)/997*size.width
            let y = Double((i*i*37)%991)/991*size.height
            let d = i%9 == 0 ? min(2.6,size.height*0.06) : 0.65
            guard x > d+2, x < size.width-d-2, y > d*1.4+2, y < size.height-d*1.4-1 else { continue }
            line(.init(x:x-d,y:y),.init(x:x+d,y:y),0.65)
            line(.init(x:x,y:y-d*1.4),.init(x:x,y:y+d*1.4),0.65)
        }
    }
    func body(_ x:Double,_ y:Double,_ r:Double,_ kind:Int,_ angle:Double = 0) {
        var c = g
        c.translateBy(x:x,y:y)
        c.rotate(by:.radians(angle))
        c.scaleBy(x:r,y:r)
        var p = Path()
        if kind < 0 {
            p.addEllipse(in:CGRect(x:-1,y:-1,width:2,height:2))
        } else {
            for i in 0..<24 {
                let t = Double(i)*Double.pi/12
                let a = 0.9 + 0.1*sin(3*t+Double(kind)) + 0.06*cos(7*t) + 0.045*sin(11*t)
                let pt = CGPoint(x:cos(t)*a,y:sin(t)*a*0.87)
                if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
            }
            p.closeSubpath()
        }
        c.fill(p,with:.color(.white))
        c.stroke(p,with:.color(.white),lineWidth:0.8/r)
        c.clip(to:p)
        if kind == -1 {
            var land = Path()
            for (i,q) in [(-1.0,-0.62),(-0.48,-0.83),(-0.18,-0.65),(-0.36,-0.38),(-0.14,-0.23),(-0.5,0.04),(-0.22,0.1),(0.04,0.32),(-0.32,0.87),(-0.47,0.32),(-0.73,-0.1),(-1,-0.25)].enumerated() {
                let pt = CGPoint(x:q.0,y:q.1)
                if i == 0 { land.move(to:pt) } else { land.addLine(to:pt) }
            }
            land.addEllipse(in:CGRect(x:0.27,y:-0.32,width:0.72,height:0.9))
            land.addEllipse(in:CGRect(x:0.18,y:-0.72,width:1,height:0.52))
            c.fill(land,with:.color(.black))
        } else {
            for (a,b,d) in [(-0.46,-0.43,0.18),(0.24,-0.24,0.29),(-0.23,0.24,0.27),(-0.63,0.05,0.08),(0.02,-0.59,0.08),(0.46,0.36,0.13)] {
                c.fill(Path(ellipseIn:CGRect(x:a-d,y:b-d*0.8,width:d*2,height:d*1.6)),with:.color(.black))
                c.fill(Path(ellipseIn:CGRect(x:a-d*0.58,y:b-d*0.36,width:d*1.5,height:d)),with:.color(.white))
            }
        }
        for i in -9...10 {
            let t = Double(i)/9
            var h = Path()
            h.move(to:CGPoint(x:-1,y:t+0.56))
            h.addQuadCurve(to:CGPoint(x:1.1,y:t-0.36),control:CGPoint(x:0.5,y:t+0.23))
            c.stroke(h,with:.color(.black.opacity(t < -0.22 ? 0.4 : 1)),lineWidth:max(0.021,0.055+t*0.075))
        }
    }
}
