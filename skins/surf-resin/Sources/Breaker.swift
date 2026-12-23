import SwiftUI

struct Breaker: View {
    let panel: Panel
    let fixed, pressed: Bool
    @State private var travel: CGFloat = 0
    @State private var squeeze: CGFloat = 0

    var body: some View {
        let timing = Tide(width:panel.rect.width)
        let area = panel.outline.insetBy(dx:-9,dy:-9)
        Water(panel:panel, origin:area.origin, time:fixed ? timing.middle : travel,
              squeeze:fixed ? (pressed ? 1 : 0) : squeeze)
            .frame(width:area.width,height:area.height)
            .offset(x:area.minX,y:area.minY)
            .onAppear {
                guard !fixed else { return }
                withAnimation(.linear(duration:timing.end)) { travel = timing.end }
                withAnimation(.easeOut(duration:0.3)) { squeeze = pressed ? 1 : 0 }
            }
            .onChange(of: pressed) { _, value in
                guard !fixed else { return }
                withAnimation(.easeInOut(duration:0.3)) { squeeze = value ? 1 : 0 }
            }
    }
}

struct Tide {
    let width: CGFloat
    var crossing: CGFloat { min(2.4,0.9 + max(0,width-45)*0.7/180) }
    var middle: CGFloat { crossing/2+0.10 }
    var end: CGFloat { crossing+1.25 }
    func position(_ t:CGFloat, lower:Bool) -> CGFloat {
        (t - (lower ? 0.20 : 0))/crossing
    }
    func run(_ n:Int) -> CGFloat { min(24, max(12, width * (n == 1 ? 0.24 : 0.32))) }
    func onset(_ n:Int) -> CGFloat {
        [0.08,0.17,0.38,0.54][n]*crossing + (n%2 == 1 ? 0.20 : 0)
    }
}

struct Water: View, Animatable {
    let panel: Panel
    let origin: Pt
    var time, squeeze: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(time,squeeze) }
        set { time = newValue.first; squeeze = newValue.second }
    }

    var body: some View {
        Canvas { g, _ in
            g.translateBy(x:-origin.x,y:-origin.y)
            let outside = panel.contour(panel.small ? -0.12 : -0.45)
            var rim = outside
            rim.addPath(panel.contour(1))
            let r = panel.outline
            let timing = Tide(width:panel.rect.width)
            var f = g
            f.clip(to:rim,style:FillStyle(eoFill:true))
            // Warm reflected light remains on the curve once the crest has passed.
            f.stroke(panel.contour(0.56),with:.color(ink(0xffb434,0.64)),lineWidth:panel.unit*2.1)
            for lower in [false,true] {
                var ctx = f
                ctx.translateBy(x:r.minX,y:lower ? r.maxY : r.minY)
                if lower {ctx.scaleBy(x:1,y:-1)}
                let t = timing.position(time,lower:lower)
                let x = r.width*t
                let span = min(r.width*0.82,113*panel.unit)
                crest(&ctx, x:x, span:span, height:r.height*0.5)
                if squeeze > 0 {
                    for sign in [-1.0,1.0] {
                        let center = r.width*(0.5+sign*squeeze*0.46)
                        crest(&ctx,x:center,span:span*0.53*squeeze,height:r.height*0.5)
                    }
                }
            }
            for n in 0..<4 {
                let age = time - timing.onset(n)
                if age > 0 && age < 1 { drop(&g,n:n,age:age) }
            }
        }
    }

    func crest(_ g:inout GC,x:CGFloat,span:CGFloat,height:CGFloat) {
        var f = g
        f.translateBy(x:x,y:0)
        f.scaleBy(x:span/100,y:1)
        let box = CGRect(x:-70,y:-4,width:118,height:height*2+8)
        let padding = min(13,height*0.8)
        let fade = ramp([.white,.white,.clear],Pt(x:0,y:height-padding),Pt(x:0,y:height+padding))
        f.clipToLayer { layer in layer.fill(Path(box),with:fade) }
        f.fill(Path(box),with:ramp([ink(0x118695,0),ink(0x005977,0.98),ink(0x00beb8),ink(0x6dfbe4),ink(0xffe5aa,0)],Pt(x:-59,y:0),Pt(x:31,y:8)))
        var roll = Path()
        roll.move(to:Pt(x:-65,y:1))
        roll.addCurve(to:Pt(x:-2,y:0),control1:Pt(x:-28,y:11),control2:Pt(x:-26,y:-9))
        roll.addCurve(to:Pt(x:22,y:min(15,height)),control1:Pt(x:13,y:5),control2:Pt(x:22,y:9))
        roll.addCurve(to:Pt(x:-65,y:1),control1:Pt(x:2,y:-8),control2:Pt(x:-18,y:10))
        f.fill(roll,with:ramp([ink(0xcbffff,0),ink(0xeafffb,0.85),ink(0x8df6f5,0.35)],Pt(x:-60,y:0),Pt(x:19,y:0)))
        var lip = Path()
        lip.move(to:Pt(x:-29,y:1))
        lip.addCurve(to:Pt(x:13,y:3.1),control1:Pt(x:1,y:-9),control2:Pt(x:21,y:-2))
        lip.addCurve(to:Pt(x:-29,y:1),control1:Pt(x:15,y:-1),control2:Pt(x:0,y:-2))
        f.fill(lip,with:.color(ink(0xedfff9,0.94)))
        var glint = Path()
        glint.move(to:Pt(x:-18,y:-2))
        glint.addQuadCurve(to:Pt(x:-48,y:min(16,height)), control:Pt(x:-41,y:4))
        glint.addQuadCurve(to:Pt(x:-5,y:-2),control:Pt(x:-27,y:2))
        f.fill(glint,with:.color(ink(0xedfff9,0.62)))
    }

    func drop(_ g:inout GC,n:Int,age:CGFloat) {
        let beadMotion = Beading(panel:panel, n:n, age:age)
        let size = beadMotion.diameter
        var f = g
        f.translateBy(x:beadMotion.center.x,y:beadMotion.center.y)
        f.rotate(by:.radians(beadMotion.angle))
        f.scaleBy(x:size*(1.37+beadMotion.release*0.38),y:size)
        var bead = Path()
        bead.move(to:Pt(x:-0.65,y:0))
        bead.addCurve(to:Pt(x:0.52,y:0),control1:Pt(x:-0.23,y:-0.64),control2:Pt(x:0.51,y:-0.67))
        bead.addCurve(to:Pt(x:-0.65,y:0),control1:Pt(x:0.53,y:0.58),control2:Pt(x:-0.22,y:0.66))
        bead.closeSubpath()
        f.fill(bead.offsetBy(dx:0.06,dy:0.14),with:.color(ink(0x00384f,0.6)))
        f.fill(bead,with:.radialGradient(Gradient(colors:[ink(0xedfff2),ink(0x34ddd7),ink(0x006383),ink(0xabfff4)]),center:Pt(x:0.09,y:0.22),startRadius:0,endRadius:0.79))
        f.fill(Path(ellipseIn:CGRect(x:-0.32,y:-0.35,width:0.42,height:0.27)),with:.color(.white))
    }
}

// Track a point on the face's parallel curve. Water leaves in the
// direction of the local normal, including at the rounded shoulders.
struct Beading {
    let diameter, angle, release: CGFloat
    let center: Pt
    init(panel:Panel,n:Int,age:CGFloat) {
        let timing = Tide(width:panel.rect.width)
        let run = timing.run(n)
        let u = panel.unit
        let r = panel.face
        let lower = n%2 == 1
        let sign: CGFloat = lower ? 1 : -1
        let progress = min(1,max(0,(age-0.2)/0.8))
        release = max(0,(progress-0.7)/0.3)
        let height: CGFloat = [6.2,5.3,4.4,6.1][n] * u
        let base = panel.small ? min(4.25*u,height) : height
        diameter = base * min(1,age*5) * (1-release*release)
        let radius = panel.radius
        let offset = base*0.62 + release*(panel.small ? 0.94 : (panel.side ? 2.5 : 4.8))*u
        let track = radius+offset
        let line = r.width - 2*radius
        let length = line + track * .pi
        let t = progress*(0.36+0.64*progress)
        let fractions: [CGFloat] = panel.small ? [0.1,0.17,0.56,0.61] : [0.14,0.24,0.4,0.54]
        let start = min(length-run-5*u, fractions[n]*length)
        let along = start + t*run - track * .pi/2
        let straight = max(0,min(line,along))
        let a = (along-straight)/track
        let x = r.minX + radius + straight + track*sin(a)
        let y = r.midY + sign*(r.height/2-radius+track*cos(a))
        center = Pt(x:x,y:y)
        angle = sign * (-a + 0.11 + 0.54*release)
    }
}
