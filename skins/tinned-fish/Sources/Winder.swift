import SwiftUI

struct Winder: View, Animatable {
    let tin: TinSize
    var roll: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(roll,pressure) }
        set { roll = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, _ in
            g.translateBy(x:6,y:6)
            draw(&g)
        }
    }
    func draw(_ g: inout GraphicsContext) {
        let t = tin
        let y = t.axis(roll,pressure)
        if roll > 0 {
            var metal = g
            metal.opacity *= min(1,roll*6)
            drawCurl(&metal, y:y)
        }
        drawKey(&g,t.joint,y,t.handle)
    }

    func drawCurl(_ g: inout GraphicsContext, y:CGFloat) {
        let t = tin
        let s = t.keyScale
        let x = t.start + 3*s*pressure
        let b = t.joint
        let radius = t.curl(roll)
        let width = b-x
        let flare = min(1.28*s,width/10)*roll
        let barrel = CGRect(x:x,y:y-radius,width:width,height:2*radius+flare)
        let gold = [0xb86405,0xffbf19,0xffe481,0xffac0c,0xeb8702,0xffd654,0xa64d02]
        // The sheet peels away along the shaft, leaving rounded shoulders.
        let margin = min(t.radius*0.55,t.w*0.15)
        let l = max(1.8*s,x-margin*0.38)
        let r = b+min(6*s,margin)
        let base = t.axis(0,0) + (t.lip-t.axis(0,0))*min(1,roll*1.7)
        var exposed = Path()
        exposed.move(to:point(l,y))
        exposed.addQuadCurve(to:point(l+margin,base),control:point(l,base))
        exposed.addLine(to:point(r-margin*0.74,base))
        exposed.addQuadCurve(to:point(r,y),control:point(r,base))
        exposed.closeSubpath()
        g.fill(exposed,with:ramp(gold,point(l,0),point(r,2)))
        g.stroke(exposed,with:.color(ink(0x7c4005)),lineWidth:0.92)
        var shade = g
        shade.clip(to:exposed)
        let wash = Gradient(colors:[.black.opacity(0.47),.clear,.white.opacity(0.15),.black.opacity(0.23)])
        shade.fill(exposed,with:.linearGradient(wash,startPoint:point(0,y+radius),endPoint:point(0,base)))

        let steel = [0x263136,0xacb7be,0xffffff,0xe7eeef,0x919c9f,0x515b5f,0x252c2d,0x92938b]
        // The coil fattens at the free end. Keep its outer tangent inside the wrap.
        var tube = Path()
        tube.move(to:point(x,y-radius))
        tube.addQuadCurve(to:point(b,y-radius*0.72),control:point(x+width*0.6,y-radius))
        tube.addLine(to:point(b,y+radius*0.72))
        tube.addCurve(to:point(x,y+radius+flare),control1:point(b-width*0.35,y+radius),
                      control2:point(x+width*0.22,y+radius*0.68))
        tube.closeSubpath()
        g.fill(tube.applying(.init(translationX:0, y:1.1*s)),with:.color(ink(0x202425,0.46)))
        g.fill(tube,with:down(barrel,steel))
        var gloss = g
        gloss.clip(to:tube)
        let stripe = Gradient(colors:[.clear,.white.opacity(0.38),.clear,.black.opacity(0.23),.clear,.white.opacity(0.32),.clear])
        gloss.fill(tube,with:.linearGradient(stripe,startPoint:point(x,y-3),endPoint:point(b,y+4)))
        g.stroke(tube,with:.color(ink(0x182224)),lineWidth:0.85)
        if roll > 0.03 {
            // End-on view of the coiled sheet and its dark core.
            var spiral = Path()
            let cx = x+radius*0.38 + t.coilExtra(roll)
            let center = y+flare*0.5 + t.coilExtra(roll)
            let rim = radius + flare*0.5 + t.coilExtra(roll)
            let disc = CGRect(x:cx-rim*0.86,y:center-rim,width:rim*1.72,height:rim*2)
            g.fill(Path(ellipseIn:disc),with:down(disc,[0xfdfaf1,0x514639,0x191d20,0x88867d]))
            g.stroke(Path(ellipseIn:disc),with:.color(ink(0x34312b)),lineWidth:0.82)
            for n in 0...44 {
                let f = CGFloat(n)/44
                let angle = (t.wide ? 7.7 : 7.15)*f - t.angle(roll)
                let rad = (rim-0.44*s)*(1-0.84*f)
                let p = point(cx+rad*cos(angle)*0.87,center+rad*sin(angle))
                if n == 0 { spiral.move(to:p) } else { spiral.addLine(to:p) }
            }
            g.stroke(spiral,with:.color(ink(0x262b29)),lineWidth:1.36*s)
            g.stroke(spiral,with:.color(ink(0xffedc2)),lineWidth:t.wide ? 1.02*s : 1.26*s)
        }
    }

    func drawKey(_ g: inout GraphicsContext,_ x: CGFloat,_ y: CGFloat,_ s: CGFloat) {
        var k = g
        k.translateBy(x:x-3.6*pressure*s,y:y)
        k.scaleBy(x:s,y:s)
        let turn = tin.angle(roll) + pressure*1.14
        let depth = tin.projection(turn)
        let shift = (tin.bowHeight(turn)-y)/s
        // A cranked shank connects the loop to the tongue as the coil lifts.
        var stem = Path()
        stem.move(to:point(-1,0))
        stem.addCurve(to:point(5,shift),control1:point(3,0),control2:point(1,shift))
        k.stroke(stem,with:.color(ink(0x402609)),style:StrokeStyle(lineWidth:5,lineCap:.round))
        k.stroke(stem,with:ramp([0x975212,0xffed98,0xffb835,0x975212],point(-1,-1),point(4,2)),
                 style:StrokeStyle(lineWidth:3.3,lineCap:.round))
        let slot = CGRect(x:-3.3,y:-0.59,width:3.94,height:1.18)
        k.fill(rounded(slot,0.5),with:.color(ink(0x4c371c)))
        // Rounded triangular bow, narrowing into the neck of the winding key.
        var loop = Path()
        loop.move(to:point(4,0))
        loop.addCurve(to:point(14,-4.2),control1:point(5.6,-2.6),control2:point(11,-4.2))
        loop.addCurve(to:point(14,4.2),control1:point(19.4,-4.2),control2:point(19.4,4.2))
        loop.addCurve(to:point(4,0),control1:point(11,4.2),control2:point(5.6,2.6))
        let bow = loop.applying(.init(a:1,b:0,c:0,d:depth,tx:0,ty:shift))
        let lighting = ramp([0x73400c,0xffd779,0xb16c16,0xffec9f,0xe7a743],
                            point(5,-4*depth),point(15,5*depth))
        k.fill(bow,with:.color(ink(0x29190e,0.38)))
        k.stroke(bow.applying(.init(translationX:0,y:0.8)),with:.color(ink(0x382616,0.68)),lineWidth:4)
        k.stroke(bow,with:.color(ink(0x452603)),lineWidth:3.8)
        k.stroke(bow,with:lighting,lineWidth:2.65)
        k.stroke(bow.applying(.init(translationX:0,y:-0.66*cos(turn))),with:.color(ink(0xfff6c6,0.94)),lineWidth:0.76)
    }
}

extension TinSize {
    var lip: CGFloat {
        if side { return min(0.158*h, 9.25*keyScale) }
        return wide ? 8.6*keyScale : min(0.113*h,6.5*keyScale)
    }
    func coilExtra(_ roll:CGFloat) -> CGFloat {
        if wide { return 0 }
        // A wider end view keeps the spiral distinct from the gold below it.
        return min(1.55,(side ? 0.96 : 1.37)*keyScale)*min(1,roll*1.6)
    }
    func curl(_ roll:CGFloat) -> CGFloat {
        let growth: CGFloat = side ? 0.95 : (wide ? 1.75 : 1.3)
        return (1.7 + growth*roll)*keyScale
    }
    func axis(_ roll:CGFloat,_ press:CGFloat) -> CGFloat {
        let startY = (side ? 5.45 : (wide ? 5.1 : 3.85))*keyScale
        let finishY = curl(1) - (side ? 1.48 : 5.14)
        return startY + (finishY-startY)*(1-(1-roll)*(1-roll)) + press*0.6
    }
    func projection(_ turn:CGFloat) -> CGFloat {
        let flat:CGFloat = side ? 0.9 : 1
        return flat * (0.18 + 0.82*abs(cos(turn)))
    }
    func bowHeight(_ turn: CGFloat) -> CGFloat {
        if side {
            return box.minY + (6.15 + 0.64*sin(turn))*handle
        }
        let projected = (4.2*projection(turn)+2)*handle
        let offset:CGFloat = wide ? 2.75 : 1.35
        return max(projected-(wide ? 5.35 : 3.8), (offset + 1.35*sin(turn))*handle)
    }
    func angle(_ roll:CGFloat) -> CGFloat {
        roll * 1.19 * .pi + [0.16,-0.18,0.28][index%3]
    }
}
