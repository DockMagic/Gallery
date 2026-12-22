import SwiftUI

private extension Path {
    mutating func curve(_ a: CGPoint, _ b: CGPoint, _ end: CGPoint) {
        addCurve(to: end, control1: a, control2: b)
    }
}

struct Humpback {
    let t: Double
    let gaze: CGPoint?
    let turn: Double
    let span: Double
    var beat: Double { sin(1.03*t) }
    var fin: Double { sin(1.03*t-1.2) }
    var back: Color { .sea(0x54c6f4) }
    var skin: Color { .sea(0x228edb) }
    var shade: Color { .sea(0x153d94) }
    var pearl: Color { .sea(0x86c6e2) }

    static func pupil(_ eye: CGPoint, toward target: CGPoint?) -> CGPoint {
        guard let target else { return CGPoint(0.55,0.28) }
        let x = target.x-eye.x, y = target.y-eye.y
        let k = 2.85/max(4,hypot(x,y))
        return CGPoint(x*k,y*k)
    }

    func eye(_ g: inout GraphicsContext, _ p: CGPoint) {
        let offset = Humpback.pupil(p,toward:gaze)
        let center = CGPoint(p.x+offset.x,p.y+offset.y)
        g.dot(p,9.6,0x083169)
        g.dot(p,8,0x8fcce4)
        g.dot(center,5.3,0x021334)
        g.dot(CGPoint(center.x+1.7,center.y-1.7),1.8,0x96cee5)
    }

    func draw(_ g: inout GraphicsContext, side: Bool) {
        if side { vertical(&g) } else { horizontal(&g) }
    }

    // The tail sweeps behind the head as the whale turns toward the viewer.
    func horizontal(_ g: inout GraphicsContext) {
        let k = abs(turn)
        let sweep = 8*beat
        func p(_ x: Double, _ y: Double, _ frontX: Double, _ frontY: Double) -> CGPoint {
            CGPoint(mix(frontX,x+min(0,x+30)*(span-1),k),mix(frontY,y,k))
        }
        var tail = Path()
        tail.move(to:p(-180,4,-16,3))
        tail.curve(p(-206,-5+sweep,-8,9), p(-186,-37+sweep,12,4), p(-161,-38+sweep,23,-10))
        tail.curve(p(-167,-24+sweep,10,-8), p(-182,-22+sweep,0,3), p(-194,-20+sweep,0,0))
        tail.curve(p(-210,-31+sweep,-5,-8), p(-222,-34+sweep,-12,-12), p(-240,-32+sweep,-23,-11))
        tail.curve(p(-229,-12+sweep,-16,2), p(-209,-10+sweep,-8,1), p(-201,-10+sweep,-4,3))
        tail.curve(p(-197,2+sweep,-2,6), p(-188,9,-12,7), p(-180,11,-15,7))
        g.wash(tail,CGPoint(0,-38+sweep),CGPoint(0,10),[back,skin,shade])
        g.ink(tail,0x82cffa,1.6,0.65)

        var body = Path()
        body.move(to:p(-195,-7+sweep,-51,1))
        body.curve(p(-158,17+sweep*0.4,-51,-21),p(-141,-10,-35,-39),p(-105,-17,-18,-40))
        body.curve(p(-64,-25,-8,-42),p(-50,-42,0,-42),p(7,-42,10,-41))
        body.curve(p(49,-42,35,-40),p(76,-28,51,-26),p(78,-7,51,1))
        body.curve(p(79,24,51,24),p(38,39,32,39),p(-7,39,0,39))
        body.curve(p(-82,39,-26,39),p(-102,17,-39,30),p(-151,17,-46,19))
        body.curve(p(-175,17,-49,14),p(-190,8+sweep,-51,7),p(-195,-7+sweep,-51,1))
        g.wash(body,CGPoint(0,-42),CGPoint(0,38),[back,skin,.sea(0x1c63bb),shade])
        g.ink(body,0x72cfff,1.7,0.72)
        var glow = Path()
        glow.move(to:p(-108,-16,-38,-23))
        glow.curve(p(-58,-28,-11,-46),p(-9,-57,24,-43),p(49,-33,40,-23))
        glow.curve(p(-10,-43,14,-34),p(-67,-25,-16,-35),p(-108,-16,-38,-23))
        g.paint(glow,0x85cbeb,0.49)
        var belly = Path()
        let lip = p(77,-4,46,7)
        let chin = p(-51,34,0,39)
        belly.move(to:lip)
        belly.curve(p(47,14,32,19),p(15,8,-32,19),p(-3,16,-46,7))
        belly.curve(p(-29,27,-44,24),p(-71,25,-30,39),chin)
        belly.curve(p(-9,46,30,39),p(73,38,45,25),lip)
        g.wash(belly,CGPoint(0,6),CGPoint(0,39),[pearl,.sea(0x58b0da)])
        for i in 0..<4 {
            let j = Double(i)
            var fold = Path()
            fold.move(to:p(67-14*j,6+2.4*j,29-j*18,15))
            fold.addQuadCurve(to:p(25-18*j,34+j,17-j*10,36),
                              control:p(53-15*j,27+j*2,27-j*17,29))
            g.ink(fold,0x14508e,2,0.66)
        }
        var smile = Path()
        smile.move(to:lip)
        smile.curve(p(59,7,34,20),p(31,14,-34,20),p(7,8,-46,7))
        g.ink(smile,0x063261,2.8)
        for i in 0..<5 {
            let j = Double(i)
            g.dot(p(-53-11*j,-10+4*sin(j*2),-3+j*6,-21+3*sin(j)),3.4-0.32*j,0x8bddf9,0.62)
        }
        var flipper = Path()
        let dip = fin*4
        flipper.move(to:p(-47,6,-40,3))
        flipper.curve(p(-82,1,-63,3),p(-91,31+dip,-71,28),p(-127,38+dip,-75,35+dip))
        flipper.curve(p(-109,47+dip,-60,40+dip),p(-60,34+dip,-42,23),p(-47,6,-40,3))
        g.wash(flipper,CGPoint(0,7),CGPoint(0,41+dip),[.sea(0x1553a1),skin,back])
        g.ink(flipper,0x68cff1,1.8)
        if k < 0.5 {
            var far = g
            far.opacity = smooth(1-k*2)
            far.scaleBy(x:-75/mix(75,30+97*span,k),y:1)
            far.wash(flipper,CGPoint(0,7),CGPoint(0,41+dip),[shade,skin,back])
            far.ink(flipper,0x68cff1,1.8)
            far = g
            far.opacity = smooth(1-k*2)
            eye(&far,CGPoint(30,-5))
        }
        eye(&g,p(-14,-2,-30,-5))
    }

    // On a narrow Dock the head stays upright while the spine bows into
    // a dive or an ascent. Only the flukes pass behind the body.
    func vertical(_ g: inout GraphicsContext) {
        let d = turn*(45+65*span)/110
        let h = -d*85
        let swish = beat*5
        var tail = Path()
        tail.move(to:CGPoint(-31,h))
        tail.curve(CGPoint(-43+swish,h-d*14),CGPoint(-54+swish,h-d*16),CGPoint(-50+swish,h-d*23))
        tail.curve(CGPoint(-38+swish,h-d*22),CGPoint(-30,h-d*18),CGPoint(-26,h-d*11))
        tail.curve(CGPoint(-21,h-d*24),CGPoint(-11+swish,h-d*24),CGPoint(-2+swish,h-d*22))
        tail.curve(CGPoint(-12,h-d*6),CGPoint(-19,h-d*5),CGPoint(-23,h))
        tail.closeSubpath()
        g.wash(tail,CGPoint(-50,h),CGPoint(-3,h),[back,skin,back])
        var body = Path()
        body.move(to:CGPoint(-30,h-d*4))
        body.curve(CGPoint(-22,h+d*10),CGPoint(-59,-48*d),CGPoint(-49,-13*d))
        body.curve(CGPoint(-45,15*d),CGPoint(-24,34*d),CGPoint(-6,35*d))
        body.curve(CGPoint(13,37*d),CGPoint(34,27*d),CGPoint(34,0))
        body.curve(CGPoint(34,-37*d),CGPoint(-13,-40*d),CGPoint(-21,-59*d))
        body.addQuadCurve(to:CGPoint(-30,h-d*4),control:CGPoint(-24,-77*d))
        g.wash(body,CGPoint(-49,0),CGPoint(14,0),[back,skin,shade])
        g.ink(body,0x69cfff,1.5)
        var head = Path()
        head.move(to:CGPoint(35,0))
        head.curve(CGPoint(35,-42),CGPoint(-44,-56),CGPoint(-46,-2))
        head.curve(CGPoint(-47,44),CGPoint(32,48),CGPoint(35,0))
        g.wash(head,CGPoint(0,-36),CGPoint(0,34),[back,skin,.sea(0x195db5),shade])
        var throat = Path()
        throat.move(to:CGPoint(34,0))
        throat.curve(CGPoint(25,12),CGPoint(9,10),CGPoint(1,11))
        throat.addQuadCurve(to:CGPoint(-34,22),control:CGPoint(-14,20))
        throat.curve(CGPoint(-13,44),CGPoint(31,33),CGPoint(34,0))
        g.wash(throat,CGPoint(0,7),CGPoint(0,34),[pearl,.sea(0x56b0dd)])
        for j in [0.0,1,2] {
            var fold = Path()
            fold.move(to:CGPoint(25-9*j,9+2*j))
            fold.addQuadCurve(to:CGPoint(7-12*j,30),control:CGPoint(23-11*j,23))
            g.ink(fold,0x14508e,1.8,0.7)
        }
        var mouth = Path()
        mouth.move(to:CGPoint(6,8))
        mouth.addQuadCurve(to:CGPoint(34,0),control:CGPoint(21,13))
        g.ink(mouth,0x062856,2.5)
        var wing = Path()
        wing.move(to:CGPoint(-24,6))
        wing.addQuadCurve(to:CGPoint(-51,34+fin*5),control:CGPoint(-42,10))
        wing.addQuadCurve(to:CGPoint(-24,6),control:CGPoint(-25,30))
        g.wash(wing,CGPoint(-24,6),CGPoint(-51,35),[shade,skin,back])
        g.ink(wing,0x60dfff,1.6)
        for j in [0.0,1,2] {
            g.dot(CGPoint(-31+7*j,-12-4*sin(2*j)),2.25,0x90ddff,0.68)
        }
        eye(&g,CGPoint(-6,-3))
    }
}
