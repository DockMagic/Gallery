import SwiftUI

func ink(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(.sRGB, red: Double((hex>>16)&255)/255, green: Double((hex>>8)&255)/255,
          blue: Double(hex&255)/255, opacity: alpha)
}
let ivory = ink(0xffedcd), gold = ink(0xf3ca84), bronze = ink(0x93602c)
let metal = [0x71380f,0xfada8a,0xffedb0,0xb57227,0x6d3713,0xd69842,0xffdf91,0x844517]

extension CGPoint {
    func shift(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x:self.x+x,y:self.y+y) }
    func polar(_ a: Double,_ r: Double,_ tilt: Double = 1) -> CGPoint { shift(cos(a)*r,sin(a)*r*tilt) }
    func distance(_ p: CGPoint) -> Double { hypot(x-p.x,y-p.y) }
    func circle(_ r: Double,_ tilt: Double = 1) -> Path {
        Path(ellipseIn: CGRect(x:x-r,y:y-r*tilt,width:2*r,height:2*r*tilt))
    }
}
func alloy(_ p: CGPoint,_ r: Double,_ palette: [Int] = metal) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:palette.map { ink($0) }),startPoint:p.shift(-r*0.77,-r*0.65),endPoint:p.shift(r*0.77,r*0.65))
}
func glow(_ p: CGPoint,_ r: Double,_ colors: [Color]) -> GraphicsContext.Shading {
    .radialGradient(Gradient(colors:colors),center:p,startRadius:0,endRadius:r)
}
extension GraphicsContext {
    func line(_ p: CGPoint,_ q: CGPoint,_ w: CGFloat,_ color: Color) {
        var path = Path()
        path.move(to:p)
        path.addLine(to:q)
        stroke(path,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round))
    }
    func stud(_ p: CGPoint,_ r: Double, slot: Double? = nil) {
        fill(p.shift(0,1).circle(r+0.6), with:.color(ink(0x110901,0.85)))
        fill(p.circle(r),with:glow(p.shift(-r*0.34,-r*0.49),r*1.55,[ivory,ink(0xe2a447),ink(0x6e3512),gold]))
        if let slot {
            line(p.polar(slot,-r*0.68),p.polar(slot,r*0.68),r*0.29,ink(0x40210b))
        }
    }
    func star(_ p: CGPoint,_ r: Double,_ color: Color) {
        var path = Path()
        for n in 0..<8 {
            let v = p.polar(Double(n)*turn/8,n%2 == 0 ? r:r*0.26)
            if n == 0 { path.move(to:v) } else { path.addLine(to:v) }
        }
        path.closeSubpath()
        fill(path,with:.color(color))
    }
    func bar(_ p: CGPoint,_ q: CGPoint,_ w: Double) {
        let a = atan2(q.y-p.y,q.x-p.x)
        line(p.shift(0,w*0.55),q.shift(0,w*0.55),w+1,ink(0x090501,0.75))
        let v = a + .pi/2
        var edge = Path()
        edge.move(to:p)
        edge.addLine(to:q)
        let gradient = Gradient(colors:[ink(0x74401d),ink(0xffdf89),ink(0xffedbe),ink(0xc48331),ink(0x8d5016)])
        stroke(edge,with:.linearGradient(gradient,startPoint:p.polar(v,-w/2),endPoint:p.polar(v,w/2)),
               style:StrokeStyle(lineWidth:w,lineCap:.round))
    }

    func globe(_ i: Int,_ p: CGPoint,_ r: Double) {
        let ball = p.circle(r)
        let color = ink(Planet.all[i].color)
        fill(p.shift(1,r*0.32).circle(r*1.5),with:glow(p.shift(1,r*0.32),r*1.5,[.black,.black.opacity(0.84),.clear]))
        var ring = self
        ring.translateBy(x:p.x,y:p.y)
        ring.rotate(by:.degrees(-22))
        func rings() {
            ring.stroke(CGPoint.zero.circle(r*1.55,0.26),with:.color(ink(0xedbd77)),lineWidth:r*0.29)
            ring.stroke(CGPoint.zero.circle(r*1.84,0.26),with:.color(ink(0xffe7ab)),lineWidth:r*0.09)
        }
        if i == 5 { rings() }
        fill(ball,with:.color(color))
        var detail = self
        detail.clip(to:ball)
        detail.translateBy(x:p.x,y:p.y)
        detail.scaleBy(x:r,y:r)
        detail.rotate(by:.degrees(i == 5 ? -22 : 12))
        if i == 2 {
            for pts in [[-0.84,-0.8,-0.36,-0.77,-0.15,-0.41,-0.45,-0.23,-0.56,0.09,-0.86,-0.12],
                        [-0.58,0.02,-0.29,0.06,-0.06,0.23,-0.21,0.48,-0.37,0.87,-0.48,0.54],
                        [0.11,-0.41,0.32,-0.76,0.94,-0.47,0.98,0.19,0.63,0.21,0.49,0.58,0.14,0.19,0.04,-0.13,0.3,-0.28]] {
                var land = Path()
                land.move(to:CGPoint(x:pts[0],y:pts[1]))
                for n in stride(from:2,to:pts.count,by:2) { land.addLine(to:CGPoint(x:pts[n],y:pts[n+1])) }
                detail.fill(land,with:.color(ink(0x86d793)))
            }
        } else if [1,4,5,7].contains(i) {
            detail.opacity = i == 4 ? 0.86 : 0.34
            for (j,y) in [-0.72,-0.5,-0.31,-0.16,0.06,0.29,0.51,0.65].enumerated() {
                var path = Path()
                path.move(to:CGPoint(x:-1,y:y))
                path.addQuadCurve(to:CGPoint(x:1,y:y),control:CGPoint(x:0,y:y+0.21))
                detail.stroke(path,with:.color(j%2 == 0 ? ivory:ink(i == 7 ? 0x123187:0xb05d33)),lineWidth:j%3 == 0 ? 0.17:0.09)
            }
            if i == 4 { detail.fill(CGPoint(x:0.31,y:0.38).circle(0.25,0.55),with:.color(ink(0xbc4a2b))) }
        } else if i != 6 {
            for (x,y,s) in [(-0.35,0.29,0.26),(0.4,-0.31,0.16),(0.28,0.54,0.11)] {
                detail.fill(CGPoint(x:x,y:y).circle(s),with:.color(.black.opacity(0.17)))
            }
        }
        let light = p.shift(-r*0.39,-r*0.52)
        fill(ball,with:glow(light,1.7*r,[.white.opacity(0.83),.white.opacity(0.13),.clear,.black.opacity(0.23),.black.opacity(0.74),.black.opacity(0.4)]))
        stroke(ball,with:.color(ivory.opacity(0.45)),lineWidth:0.6)
        if i == 5 {
            ring.clip(to:Path(CGRect(x:-2*r,y:0,width:4*r,height:r)))
            rings()
        }
    }

    func sun(_ p: CGPoint,_ r: Double,_ rays: Bool) {
        fill(p.circle(r*2.5),with:glow(p,r*2.5,[ink(0xffcd3d,0.85),ink(0xff9c18,0.31),.clear]))
        if rays {
            for n in 0..<32 {
                let a = Double(n)*turn/32
                line(p.polar(a,r*1.13),p.polar(a,r*(n%4 == 0 ? 1.49:n%2 == 0 ? 1.34:1.22)),1.1,gold)
            }
        }
        fill(p.circle(r),with:glow(p.shift(-r*0.35,-r*0.48),r*1.64,
                                   [ink(0xfffee1),ink(0xffef86),ink(0xffc024),ink(0xf78808),ink(0xb04406),gold]))
        stroke(p.circle(r),with:.color(ink(0xffdf68)),lineWidth:r*0.065)
        fill(p.shift(-0.36*r,-0.48*r).circle(r*0.32),with:glow(p.shift(-0.36*r,-0.48*r),r*0.32,[.white.opacity(0.83),.white.opacity(0)]))
    }
}

struct Walnut: View {
    var body: some View {
        Canvas { g,s in
            let rect = CGRect(origin:.zero,size:s)
            let p = CGPoint(x:s.width*0.4,y:s.height*0.42)
            g.fill(Path(rect),with:glow(p,470,[ink(0x733c21),ink(0x492415),ink(0x24100c)]))
            var grain = g
            grain.clip(to:Path(CGRect(x:0,y:61,width:s.width,height:s.height-112)))
            for n in 35...540 {
                let y = Double(n)
                var path = Path()
                for k in 0...36 {
                    let x = Double(k)*20
                    let bend = 10*sin(x/141+y/64) + 4*cos(x/54+y/35) + 2*sin(x/27+y/13)
                    let v = CGPoint(x:x,y:y+bend+sin(y*89.5+x*0.009))
                    if k == 0 { path.move(to:v) } else { path.addLine(to:v) }
                }
                let shade = 0.065*sin(y*1.47) + 0.073*cos(y*12.79) + 0.07*sin(y*0.076)
                grain.stroke(path,with:.color(shade < 0 ? .black.opacity(-shade*1.8):ink(0xe69551,shade)),lineWidth:1.24)
            }
            for y in [61.0,s.height-51] {
                g.line(CGPoint(x:11,y:y),CGPoint(x:s.width-11,y:y),0.7,gold.opacity(0.33))
            }
            for d in [7.0,10.0] {
                g.stroke(Path(roundedRect:rect.insetBy(dx:d,dy:d),cornerRadius:15-d*0.55),with:.color(gold.opacity(d == 7 ? 0.51:0.22)),lineWidth:0.8)
            }
        }
        .drawingGroup()
    }
}

struct Movement: View, Animatable {
    var day: Double
    var animatableData: Double {
        get { day }
        set { day = newValue }
    }
    static let hub = CGPoint(x:124,y:72)
    var body: some View {
        Canvas { g,s in
            let p = Self.hub, q = p.shift(-76,0), a = Crank.angle(day)
            for (c,r) in [(q,35.0),(p,57.0)] {
                g.fill(c.circle(r),with:glow(c,r,[ink(0x412b1c),ink(0x0c0705)]))
                g.stroke(c.circle(r),with:alloy(c,r),lineWidth:1.4)
            }
            gear(g,q,14,Crank.pinion(a))
            gear(g,p,24,a)
            g.stud(q,6,slot:Crank.pinion(a))
            let tip = p.polar(a,46)
            g.bar(p,tip,12)
            g.line(p,tip,1.2,ink(0x60260a,0.68))
            g.stud(p,10,slot:a)
            g.stud(tip,15)
            g.fill(tip.shift(0,-2).circle(12),with:glow(tip.shift(-4,-8),20,
                [ink(0xffddb3),ink(0xc05125),ink(0x82230f),ink(0x330e09),ink(0x902d10)]))
            g.fill(tip.shift(-3,-8).circle(2.2,0.7),with:.color(ivory.opacity(0.79)))
        }
    }

    func gear(_ g: GraphicsContext,_ p: CGPoint,_ teeth: Int,_ angle: Double) {
        // Both gears have module 4. Tooth centres face gaps at the pitch point.
        let r = 2*Double(teeth), step = turn/Double(teeth)
        var shape = Path()
        for n in 0..<teeth {
            for (t,h) in [(-0.5,-4.6),(-0.32,-4.6),(-0.24,0.0),(-0.135,3.8),(0.135,3.8),(0.24,0.0),(0.32,-4.6)] {
                let pt = p.polar(angle+(Double(n)+t)*step,r+h)
                if shape.isEmpty { shape.move(to:pt) } else { shape.addLine(to:pt) }
            }
        }
        shape.closeSubpath()
        for n in 0..<6 { shape.addPath(p.polar(angle+Double(n)*turn/6,r*0.54).circle(r*0.19)) }
        var shadow = g
        shadow.translateBy(x:0,y:2)
        shadow.fill(shape,with:.color(ink(0x552908)),style:FillStyle(eoFill:true))
        g.fill(shape,with:alloy(p,r),style:FillStyle(eoFill:true))
        g.stroke(shape,with:.color(ink(0xffdf94,0.88)),lineWidth:0.8)
        g.stroke(p.circle(r-6.7),with:.color(ink(0x653211)),lineWidth:1)
        g.stroke(p.circle(r-7.7),with:.color(gold),lineWidth:0.65)
        g.stroke(p.circle(r*0.29),with:.color(ink(0x653211)),lineWidth:1)
    }
}
