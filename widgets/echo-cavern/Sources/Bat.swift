import SwiftUI

// The same round eyes appear alone on the Dock and under the bat's ears.
private func drawEyes(_ context: GraphicsContext, center: CGPoint, spacing: CGFloat, radius: CGFloat, shut: Bool) {
    var g = context
    g.addFilter(.shadow(color: pearl.opacity(0.68), radius: max(1, radius*0.65)))
    let width = max(1, min(1.8, radius*0.33))
    for side: CGFloat in [-1,1] {
        let x = center.x + side * spacing
        let y = center.y
        var lid = Path()
        if shut {
            lid.move(to:CGPoint(x:x-radius,y:y))
            lid.addQuadCurve(to:CGPoint(x:x+radius,y:y), control:CGPoint(x:x,y:y+radius*0.6))
        } else {
            lid.addEllipse(in:CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2))
        }
        g.stroke(lid, with:.color(.white),style:StrokeStyle(lineWidth:width,lineCap:.round))
        if !shut && radius >= 2.8 {
            let shine = radius * 0.39
            let glint = CGRect(x:x-shine,y:y-shine,width:shine,height:shine)
            g.fill(Path(ellipseIn:glint),with:.color(.white))
        }
    }
}

struct EchoEyes: View {
    var phase: Double? = nil
    var body: some View {
        Canvas { g, size in
            let center = CGPoint(x:size.width/2,y:size.height/2)
            let rx = min(center.x-0.6, size.height*1.5)
            let ry = min(center.y-0.6, rx)
            let small = ry < 7
            let radius = min(rx*0.25,ry*(small ? 0.62 : 0.52))
            let spacing = rx*0.365
            // The resting contours keep the echo visible with Reduce Motion.
            func ring(_ scale: CGFloat, _ alpha: Double) {
                let a = rx*scale, b = ry*scale
                let rect = CGRect(x:center.x-a,y:center.y-b,width:2*a,height:2*b)
                var path = Path(ellipseIn:rect)
                if small {
                    path = Path()
                    for sign: CGFloat in [-1,1] {
                        let x = center.x+sign*a
                        path.move(to:CGPoint(x:x-sign*a*0.19,y:center.y-b*0.8))
                        path.addQuadCurve(to:CGPoint(x:x-sign*a*0.19,y:center.y+b*0.8),
                                          control:CGPoint(x:x+sign*a*0.15,y:center.y))
                    }
                }
                g.stroke(path,with:.color(pearl.opacity(alpha)),lineWidth:small ? 0.8 : 0.9)
            }
            if !small { ring(0.79,0.38) }
            ring(1,small ? 0.56 : 0.23)
            if let phase {
                let t = min(1,max(0,phase))
                ring(0.71+0.29*t, 0.8*sin(.pi*t))
            }
            drawEyes(g,center:center,spacing:spacing,radius:radius,shut:(phase ?? 1) < 0.2)
        }.accessibilityHidden(true)
    }
}

struct BatInk: View {
    var player = false
    var body: some View {
        Canvas { g, size in
            let large = size.width > 65
            let sx = min(size.width/212,size.height/(player ? 172 : 110))
            let sy = player ? sx*1.58 : sx
            let pen: CGFloat = player ? min(1.85,max(1.2,size.width*0.049)) : large ? 1.55 : 1.1
            let center = CGPoint(x:size.width/2,y:size.height/2)
            let color = player ? Color.white : pearl
            func stroke(_ path:Path, _ alpha:Double = 1, _ weight:CGFloat = 1) {
                g.stroke(path,with:.color(color.opacity(alpha)),style:StrokeStyle(lineWidth:pen*weight,lineCap:.round,lineJoin:.round))
            }
            if player {
                g.addFilter(.shadow(color:pearl.opacity(0.5),radius:1.6))
            }
            for side: CGFloat in [-1,1] {
                func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                    CGPoint(x:center.x+side*x*sx,y:center.y+y*sy)
                }
                // High wrists, scalloped membranes and a hooked outer finger.
                var wing = Path()
                wing.move(to:p(15,1))
                wing.addQuadCurve(to:p(64,-43),control:p(46,-14))
                wing.addCurve(to:p(102,12),control1:p(87,-41),control2:p(105,-15))
                wing.addQuadCurve(to:p(72,23),control:p(82,-3))
                wing.addQuadCurve(to:p(40,33),control:p(54,8))
                wing.addQuadCurve(to:p(0,48),control:p(14,23))
                g.fill(wing,with:.color(.black))
                stroke(wing)
                if large {
                    var ribs = Path()
                    for (x,y) in [(72.0,23.0),(40,33),(12,36)] {
                        ribs.move(to:p(64,-42))
                        ribs.addQuadCurve(to:p(x,y),control:p((64+x)/2-10,-2))
                    }
                    ribs.move(to:p(23,4))
                    ribs.addQuadCurve(to:p(65,-36),control:p(46,-10))
                    ribs.addQuadCurve(to:p(97,4),control:p(89,-30))
                    ribs.addQuadCurve(to:p(85,-6),control:p(93,-3))
                    stroke(ribs,0.75,0.65)
                    for j in 0..<5 {
                        let a = CGFloat(j)*3
                        var crease = Path()
                        crease.move(to:p(66+a,-28+a*0.42))
                        crease.addLine(to:p(67+a,-15-a*0.38))
                        stroke(crease,0.48,0.52)
                    }
                }
                // Rounded, fluted ears rise well above the leading wing edge.
                var ear = Path()
                ear.move(to:p(4,-6))
                ear.addCurve(to:p(34,-47),control1:p(3,-30),control2:p(21,-54))
                ear.addCurve(to:p(17,6),control1:p(47,-38),control2:p(34,-6))
                g.fill(ear,with:.color(.black))
                stroke(ear)
                if large {
                    var folds = Path()
                    folds.move(to:p(10,-9))
                    folds.addCurve(to:p(29,-41),control1:p(9,-26),control2:p(21,-44))
                    folds.addQuadCurve(to:p(20,-2),control:p(43,-36))
                    for i in 0..<5 {
                        let d = CGFloat(i)*4
                        folds.move(to:p(34-d*0.32,-33+d))
                        folds.addQuadCurve(to:p(23-d*0.32,-30+d),control:p(28-d*0.32,-36+d))
                    }
                    stroke(folds,0.76,0.64)
                }
            }
            if large {
                var head = Path()
                head.addEllipse(in:CGRect(x:center.x-23*sx,y:center.y-10*sy,width:46*sx,height:38*sy))
                g.fill(head,with:.color(.black))
                stroke(head)
                var nose = Path()
                nose.addRoundedRect(in:CGRect(x:center.x-9*sx,y:center.y+11*sy,width:18*sx,height:11*sy),
                                    cornerSize:CGSize(width:5*sx,height:5*sy))
                stroke(nose,1,0.8)
                for sign: CGFloat in [-1,1] {
                    var nostril = Path()
                    nostril.move(to:CGPoint(x:center.x+sign*5*sx,y:center.y+15*sy))
                    nostril.addLine(to:CGPoint(x:center.x+sign*3*sx,y:center.y+18*sy))
                    stroke(nostril)
                }
            }
            drawEyes(g,center:CGPoint(x:center.x,y:center.y+4*sy),spacing:large ? 10*sx : 13*sx,
                     radius:large ? 4.6*sx : max(0.55,5*sx),shut:false)
        }.accessibilityHidden(true)
    }
}
