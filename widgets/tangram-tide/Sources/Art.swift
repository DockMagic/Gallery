import SwiftUI

func pigment(_ n:Int)->Color {
    Color(red:Double(n>>16)/255,green:Double(n>>8&255)/255,blue:Double(n&255)/255)
}
let sea = pigment(0x145956), ink = pigment(0x453124), cream = pigment(0xfff5de)
let woods = [0xd39962,0xf2ce97,0xc98b57,0xe5ba80,0xb47347,0xffdfa7]
func timber(_ context:GraphicsContext,_ f:Figure,_ i:Int,wet:Bool = false,lift:Bool = false) {
    var c = context
    let p = f.parts[i], a = f.anchors[i]
    var shade = c
    shade.addFilter(.shadow(color:ink.opacity(lift ? 0.52 : 0.34),radius:lift ? 11 : 3,x:lift ? 6 : 1,y:lift ? 15 : 4))
    shade.fill(p,with:.color(ink))
    c.stroke(p,with:.color(pigment(0x734627)),style:StrokeStyle(lineWidth:2,lineJoin:.round))
    c.clip(to:p)
    let base = pigment(woods[i])
    c.fill(p,with:.linearGradient(Gradient(colors:[cream,base,pigment(0x93582f)]),startPoint:point(a.x-70,a.y-110),endPoint:point(a.x+60,a.y+125)))
    c.stroke(p,with:.color(cream.opacity(0.76)),lineWidth:4)
    c.translateBy(x:a.x,y:a.y)
    c.rotate(by:.degrees(Double([65,-24,40,-65,16,75][i])))
    for j in -52...52 {
        let v = Double(j)*3.15 + sin(Double(j)*8)
        var grain = Path()
        for k in -21...21 {
            let x = Double(k)*8
            let y = v + sin(x/19+v/14)*2 + sin(x/7+v)*0.55 + 9*sin(v/8)*exp(-(x*x+v*v)/1000)
            if k == -21 {grain.move(to:point(x,y))} else {grain.addLine(to:point(x,y))}
        }
        c.stroke(grain,with:.color((j%3 == 0 ? .white : ink).opacity(j%3 == 0 ? 0.38 : 0.17)),lineWidth:0.9+0.53*cos(v))
    }
    for j in 1...4 {
        let w = Double(j)*4
        c.stroke(Path(ellipseIn:CGRect(x:-w,y:-w/4,width:2*w,height:w/2)),with:.color(ink.opacity(0.24)),lineWidth:1)
    }
    if wet {
        c.fill(Path(CGRect(x:-170,y:-170,width:340,height:340)),with:.linearGradient(Gradient(colors:[sea.opacity(0.32),.white.opacity(0.62),.clear,sea.opacity(0.28)]),startPoint:point(-90,-80),endPoint:point(90,80)))
    }
}
struct Sand: View {
    var body:some View {
        Canvas { c,size in
            let r = CGRect(origin:.zero,size:size)
            c.fill(Path(r),with:.linearGradient(Gradient(colors:[pigment(0xe3b47d),pigment(0xffe3b4),pigment(0xe9bb80)]),startPoint:.zero,endPoint:point(540,460)))
            for i in 1...6800 {
                let t = Double(i)
                let x = abs(sin(t*432.34)*38271).truncatingRemainder(dividingBy:size.width)
                let y = abs(sin(t*93.19)*29273).truncatingRemainder(dividingBy:size.height)
                let d = i%19 == 0 ? 2.3 : 1.1
                c.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d*0.76)),with:.color(i%2 == 0 ? ink.opacity(0.16) : .white.opacity(0.5)))
            }
        }.drawingGroup()
    }
}
struct Surf: View, Animatable {
    var progress:Double
    var animatableData:Double {
        get { progress }
        set { progress = newValue }
    }
    var body:some View {
        Canvas { c,size in
            for j in 0...3 {
                var p = Path()
                p.move(to:point(0,-2))
                for x in 0...Int(size.width) {
                    let u = Double(x)
                    let edge:Double = 20 - u*0.14 + 520*sin(progress * .pi)
                    let y = edge + 8*sin(u/41+progress*9) + 3*cos(u/13+Double(j)) - Double(j)*5
                    p.addLine(to:point(u,y))
                }
                p.addLine(to:point(size.width,-2))
                p.closeSubpath()
                c.fill(p,with:.color([sea.opacity(0.18),.white.opacity(0.72),pigment(0x66c6bc).opacity(0.57),sea.opacity(0.51)][j]))
                c.stroke(p,with:.color(.white.opacity(0.6)),lineWidth:1.5)
            }
        }.allowsHitTesting(false)
    }
}
func shine(_ c:GraphicsContext,_ f:Figure) {
    var g = c
    g.clip(to:f.outline)
    for j in 0..<90 {
        let x = Double((j*71)%286)-143, y = Double((j*j*13+37*j)%291)-145
        let d:Double = j%5 == 0 ? 7 : 2
        g.fill(polygon([point(x,y-d),point(x+d/4,y-d/4),point(x+d,y),point(x+d/4,y+d/4),point(x,y+d),point(x-d/4,y+d/4),point(x-d,y),point(x-d/4,y-d/4)]),with:.color(.white))
    }
}
