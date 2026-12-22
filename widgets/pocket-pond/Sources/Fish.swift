import SwiftUI

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(.sRGB,red:Double(rgb >> 16)/255,green:Double((rgb >> 8)&255)/255,
          blue:Double(rgb&255)/255,opacity:alpha)
}
let outline = ink(0x132f39)
let ivory = ink(0xfff3cf)
let persimmon = ink(0xe74325)
let yolk = ink(0xffb62e)

extension GraphicsContext {
    func paint(_ p: Path, _ color: Color, edge: Color? = nil, width: Double = 1) {
        fill(p,with:.color(color))
        if let edge { stroke(p,with:.color(edge),lineWidth:width) }
    }
    func disc(_ p: CGPoint, _ r: Double, _ color: Color) {
        paint(Path(ellipseIn: CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)),color)
    }
    func line(_ p: Path, _ color: Color, _ w: Double) {
        stroke(p,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
    }
}

// A moving spine, with markings and fin roots in the same local coordinates.
// The wave reaches the caudal fin last. Curve it inward near the stone.
struct FishPrint {
    let pose: Pose
    let pattern: Pattern
    let beat: Double
    let scale: Double
    var detail = true
    var bounded = true

    func point(_ x: Double, _ y: Double) -> CGPoint {
        let u = (x-42)/110
        let swing = (u < 0 ? 12.0 : 34.0)*u*u*sin(beat-3.9*u)
        let offset = CGPoint(x:48-x+u*u*5, y:y+swing)
        let forward = CGPoint.unit(pose.heading)
        let lateral = CGPoint(x:-forward.y,y:forward.x)
        let raw = pose.center + (forward*offset.x + lateral*offset.y)*scale
        guard bounded else { return raw }
        let r = raw.length
        if r <= 139 { return raw }
        return raw * ((139 + 32*tanh((r-139)/32))/r)
    }
    func draw(_ canvas: GraphicsContext) {
        let g = canvas
        let gold = pattern == .sun
        let dark = pattern == .night
        let base = dark ? ink(0x213845) : gold ? yolk : ivory
        let accent = gold ? ink(0xff7f19) : dark ? ink(0x749ba0) : persimmon
        let bone = dark ? ink(0xb0c9bb) : gold ? ink(0xffde77) : ivory
        let key = detail ? 1.5 : 2.4
        var body = Path()
        body.move(to:point(0,0))
        body.addCurve(to:point(39,21),control1:point(1,15),control2:point(18,20))
        body.addCurve(to:point(113,5),control1:point(71,22),control2:point(92,6))
        body.addQuadCurve(to:point(113,-5),control:point(118,0))
        body.addCurve(to:point(39,-21),control1:point(92,-6),control2:point(71,-22))
        body.addCurve(to:point(0,0),control1:point(18,-20),control2:point(1,-15))
        body.closeSubpath()

        var tail = Path()
        tail.move(to:point(104,0))
        tail.addCurve(to:point(157,-24), control1:point(113,-11), control2:point(133,-24))
        tail.addCurve(to:point(157,24), control1:point(135,-2),control2:point(135,3))
        tail.addCurve(to:point(104,0),control1:point(133,24),control2:point(115,12))
        tail.closeSubpath()
        var fins = Path()
        for d in [-1.0,1.0] {
            let fan = d*(37+3*cos(beat))
            fins.move(to:point(30,d*16))
            fins.addCurve(to:point(55,fan),control1:point(31,d*32),control2:point(44,fan+5*d))
            fins.addQuadCurve(to:point(45,d*14),control:point(57,d*27))
            if detail {
                fins.move(to:point(72,d*10))
                fins.addQuadCurve(to:point(91,d*21),control:point(80,d*23))
                fins.addQuadCurve(to:point(81,d*6),control:point(92,d*13))
            }
        }
        if detail && bounded {
            var shadow = g
            shadow.translateBy(x:3,y:8)
            var shape = body
            shape.addPath(tail)
            shape.addPath(fins)
            shadow.paint(shape,ink(0x021d31,0.38))
        }
        g.paint(tail,bone,edge:outline,width:key*scale)
        g.paint(fins,bone,edge:outline,width:key*scale)
        if detail {
            for d in [-1.0,1.0] {
                var rays = Path()
                for j in 0...3 {
                    let n = Double(j)
                    rays.move(to:point(36+n*2,d*18))
                    rays.addQuadCurve(to:point(42+n*3,d*(34+n*0.35+2*cos(beat))),control:point(38+n*3,d*29))
                    rays.move(to:point(112,d*2))
                    rays.addQuadCurve(to:point(138+n*3,d*(3+n*5)),control:point(128,d*(4+n*4)))
                }
                g.line(rays,ink(0x85462e,0.55),0.9*scale)
            }
        }
        g.paint(body,base)
        var skin = g
        skin.clip(to:body)
        func patch(_ x: Double,_ y: Double,_ r: Double,_ h: Double,_ color: Color) {
            var p = Path()
            for j in 0..<13 {
                let a = 2*Double.pi*Double(j)/13
                let s = 1+0.14*sin(4*a+x)+0.08*cos(5*a-y)
                let v = point(x+r*cos(a)*s,y+h*sin(a)*s)
                if j==0 { p.move(to:v) } else { p.addLine(to:v) }
            }
            p.closeSubpath()
            skin.paint(p,color)
        }
        switch pattern {
        case .poppy, .calico:
            patch(16,-3,15,15,accent)
            patch(45,10,18,21,accent)
            patch(64,-8,14,13,accent)
            patch(95,4,12,11,accent)
            if pattern == .calico {
                patch(28,-14,11,12,outline)
                patch(56,7,10,12,outline)
                patch(81,-7,12,13,outline)
            }
        case .sun:
            patch(19,1,13,11,ink(0xffde74))
            patch(41,-12,16,14,outline)
            patch(60,12,13,11,outline)
            patch(83,-6,11,10,outline)
            patch(100,6,8,6,accent)
        case .cap:
            skin.disc(point(18,0),13*scale,persimmon)
        case .night:
            patch(12,0,9,10,yolk)
            patch(48,10,12,16,ivory)
            patch(84,-3,11,9,yolk)
        }
        if detail {
            var shade = Path()
            shade.move(to:point(0,3))
            shade.addCurve(to:point(112,2),control1:point(30,27),control2:point(73,9))
            shade.addLine(to:point(100,40))
            shade.addLine(to:point(0,40))
            skin.paint(shade,ink(0x5e3420,0.21))
            var scales = Path()
            for j in 0..<8 {
                for k in -2...2 {
                    let x = 38+Double(j)*8
                    let y = Double(k)*7+Double(j%2)*3.5
                    scales.move(to:point(x,y-3.5))
                    scales.addQuadCurve(to:point(x,y+3.5),control:point(x+5.5,y))
                }
            }
            skin.line(scales,dark ? ivory.opacity(0.46) : ink(0x60271d,0.29),0.85*scale)
            var dorsal = Path()
            dorsal.move(to:point(38,0))
            dorsal.addQuadCurve(to:point(87,0),control:point(54,-8))
            dorsal.addQuadCurve(to:point(38,0),control:point(59,1))
            skin.paint(dorsal,bone.opacity(0.76),edge:outline.opacity(0.56),width:0.9*scale)
        }
        g.line(body,outline,key*scale)
        if !detail {
            for d in [-1.0,1.0] {
                g.disc(point(14,d*13),3.3*scale,dark ? ivory : outline)
            }
        } else {
            for d in [-1.0,1.0] {
                var marks = Path()
                marks.move(to:point(25,16*d))
                marks.addQuadCurve(to:point(29,8*d),control:point(31,15*d))
                marks.move(to:point(2,d*6))
                marks.addQuadCurve(to:point(6,d*16),control:point(-5,d*11))
                g.line(marks,dark ? bone : outline,1.2*scale)
                let eye = point(13,d*14)
                g.disc(eye,3.6*scale,bone)
                g.disc(eye,2.65*scale,outline)
                g.disc(point(12,d*13.4),0.9*scale,ivory)
            }
        }
    }
}
