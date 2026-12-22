import SwiftUI

struct Cane {
    let rim: Color
    let body: Color
    let glow: Color
    let stripe: Color
    init(_ rim: Int, _ body: Int, _ glow: Int, _ stripe: Int) {
        self.rim = ink(rim)
        self.body = ink(body)
        self.glow = ink(glow)
        self.stripe = ink(stripe)
    }
    static let glass = [
        Cane(0x002432,0x0097A2,0x6FFFF0,0xF9FFC3),
        Cane(0x690E13,0xFF421F,0xFFAE59,0xFFF3A8),
        Cane(0x11134D,0x3154DC,0x64DEFF,0xDDFFFF),
        Cane(0x5E0944,0xE52586,0xFFA1B0,0xFFE6A6)
    ]
}

extension GraphicsContext {
    // A tapered reflection catches the light in the narrow runs. Sample
    // along the channel so it follows each turn instead of cutting across it.
    func reflection(_ route: Course, at d: Double, style: Int, width: CGFloat, strength: Double = 1) {
        guard d > 0, strength > 0 else { return }
        let glass = Cane.glass[style % Cane.glass.count]
        let span = min(28,d)
        for i in 0..<4 {
            let start = d - span + Double(i)*span/4
            let segment = Path { path in
                path.move(to:route.at(start))
                for j in 1...4 { path.addLine(to:route.at(start + CGFloat(j)*span/16)) }
            }
            let t = CGFloat(i+1)/4
            line(segment,glass.body.opacity(t*strength),width*(0.54+0.38*t))
            line(segment,glass.glow.opacity(t*strength*0.9),width*0.32)
        }
    }

    func marble(_ p: CGPoint, radius r: CGFloat, style: Int, angle: Double) {
        guard r > 0 else { return }
        let c = Cane.glass[style % Cane.glass.count]
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:r,y:r)
        func disc(_ x: Double, _ y: Double, _ radius: Double) -> Path {
            Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
        }
        let shadow = CGPoint(x:0.13,y:0.29)
        g.fill(disc(shadow.x,shadow.y,1.36),with:.radialGradient(
            Gradient(colors:[ink(0x411807,0.74),ink(0x521908,0.46),ink(0x683414,0)]),
            center:shadow,startRadius:0.4,endRadius:1.36))
        let lens = disc(0,0,0.96)
        g.fill(lens,with:.radialGradient(Gradient(colors:[c.glow,c.body,c.rim]),
                                        center:CGPoint(x:0.16,y:0.46),startRadius:0,endRadius:1.34))
        g.line(lens,c.rim,0.08)
        var core = g
        core.rotate(by:.radians(angle))
        var ribbon = Path()
        ribbon.move(to:CGPoint(x:-0.89,y:0.15))
        ribbon.addCurve(to:CGPoint(x:0.89,y:-0.22),control1:CGPoint(x:-0.15,y:-1.28),control2:CGPoint(x:0.13,y:0.78))
        ribbon.addCurve(to:CGPoint(x:-0.89,y:0.15),control1:CGPoint(x:0.45,y:1.14),control2:CGPoint(x:-0.58,y:-0.61))
        core.wash(ribbon,[c.glow,c.stripe,c.body])
        if r > 3.5 {
            var twist = Path()
            twist.move(to:CGPoint(x:-0.69,y:0.49))
            twist.addCurve(to:CGPoint(x:0.55,y:0.51),control1:CGPoint(x:-0.44,y:-0.02),control2:CGPoint(x:0.15,y:0.68))
            core.line(twist,ink(0xFFFFEA,0.8),0.085)
            g.line(disc(0,0,0.83),ink(0xFFFFFF,0.34),0.048)
            g.fill(disc(0.43,0.54,0.135),with:.color(c.glow))
            g.fill(disc(0.05,-0.67,0.095),with:.color(.white))
        }
        g.fill(disc(-0.33,-0.46,0.225),with:.color(.white))
    }

    // A striped hinged blade folds up out of the channel. Its leading edge
    // recedes toward the brass pivot, exposing the marble's exit.
    func flap(_ plan: RailPlan, index: Int, open: Double) {
        let pivot = plan.point(plan.stops[plan.switchStop(index)],plan.breadth*0.16)
        let r = plan.clearance(pivot,limit:6)*0.90
        let length = plan.breadth*0.31 * cos(open * 1.08)
        var g = self
        g.translateBy(x:pivot.x,y:pivot.y)
        if plan.side { g.rotate(by:.degrees(-90)) }
        let blade = capsule(CGRect(x:-r*0.86,y:0,width:1.72*r,height:length),1.4)
        g.line(blade,ink(0x6B240D),0.8)
        g.wash(blade,[ink(0xB72A0B),ink(0xFF7831),ink(0xE53513)],across:true)
        for t in [0.55,0.84] {
            let y = length*t
            g.line(Path { $0.move(to:CGPoint(x:-r*0.65,y:y+0.6))
                $0.addLine(to:CGPoint(x:r*0.65,y:y-0.6)) },ink(0xFFF1BC),min(1.9,length*0.18))
        }
        let hub = Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r))
        g.line(hub,ink(0x682911),0.9)
        g.wash(hub,[ink(0xFFF7AC),ink(0xEE8A20),ink(0xB04C10)])
        g.line(Path { $0.move(to:CGPoint(x:-r*0.44,y:r*0.27))
            $0.addLine(to:CGPoint(x:r*0.44,y:-r*0.27)) },ink(0x753511),1.1)
    }
}
