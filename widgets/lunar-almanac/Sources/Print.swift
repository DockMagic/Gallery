import SwiftUI

let ink = Color(red:0.235,green:0.119,blue:0.064)
let rust = Color(red:0.57,green:0.205,blue:0.079)
let cream = Color(red:1,green:0.94,blue:0.76)
struct Paper: View {
    var body: some View {
        RadialGradient(colors:[cream,Color(red:0.89,green:0.746,blue:0.52)],center:.center,startRadius:0,endRadius:360)
            .overlay {
                Canvas { g,z in
                    var seed: UInt64 = 713
                    func rand() -> CGFloat {
                        seed = seed &* 1664525 &+ 1013904223
                        return CGFloat((seed >> 23) % 65536)/65536
                    }
                    var flecks = Path()
                    for _ in 0..<Int(z.width*z.height/14) {
                        flecks.addEllipse(in:CGRect(x:rand()*z.width,y:rand()*z.height,width:rand()*2.1,height:rand()*1.1))
                    }
                    g.fill(flecks,with:.color(ink.opacity(0.125)))
                }
            }.drawingGroup()
    }
}

struct Portrait: View {
    var body: some View {
        Canvas { g,z in
            let u = min(z.width,z.height)/100
            g.translateBy(x:z.width/2,y:z.height/2)
            g.scaleBy(x:u,y:u)
            func disk(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(color))
            }
            func stroke(_ pts:[CGPoint],_ w:CGFloat) {
                var path = Path()
                path.move(to:pts[0])
                if pts.count==3 { path.addQuadCurve(to:pts[2],control:pts[1]) }
                else { path.addLines(pts) }
                g.stroke(path,with:.color(ink),style:StrokeStyle(lineWidth:w,lineCap:.round))
            }
            disk(0,0,48,ink)
            disk(0,0,44,cream)
            for i in 0..<76 {
                let a = CGFloat(i)*2*CGFloat.pi/76
                let r = 38+4*cos(a)+CGFloat(i%3)
                stroke([CGPoint(x:43*cos(a),y:43*sin(a)),CGPoint(x:r*cos(a+0.035),y:r*sin(a+0.035))],1.6)
            }
            for sign:CGFloat in [-1,1] {
                func p(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:sign*x+3,y:y) }
                stroke([p(5,-10),p(14,-22),p(26,-12)],3.7)
                stroke([p(6,-4),p(15,-11),p(23,-4)],2.8)
                stroke([p(6,-4),p(15,4),p(23,-4)],1.6)
                disk(14*sign+4,-4,3.9,ink)
                for j in 0..<4 {
                    let x = CGFloat(j)*3
                    stroke([p(16+x,6),p(12+x,11)],1.4)
                }
            }
            stroke([.init(x:6,y:-9),.init(x:11,y:8),.init(x:2,y:9)],2.7)
            stroke([.init(x:-10,y:15),.init(x:4,y:23),.init(x:16,y:14)],3.2)
            stroke([.init(x:-1,y:23),.init(x:4,y:25),.init(x:8,y:22)],1.8)
        }.aspectRatio(1,contentMode:.fit)
    }
}

struct Phase: View, Animatable {
    var angle:Double
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    var body: some View {
        Canvas { g,z in
            let r = min(z.width,z.height)/2-1
            g.translateBy(x:z.width/2,y:z.height/2)
            let circle = Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r))
            g.fill(circle,with:.color(cream))
            g.stroke(circle,with:.color(ink),lineWidth:1.4)
            g.clip(to:circle)
            var shadow = Path()
            let side = sin(angle)>=0 ? 1.0 : -1.0
            for i in 0...60 {
                let t = Double(i)*Double.pi/60
                let point = CGPoint(x:side*r*cos(angle)*sin(t),y:-r*cos(t))
                if i==0 { shadow.move(to:point) } else { shadow.addLine(to:point) }
            }
            shadow.addLine(to:CGPoint(x:-side*r,y:r))
            shadow.addLine(to:CGPoint(x:-side*r,y:-r))
            shadow.closeSubpath()
            g.fill(shadow,with:.color(ink))
            g.clip(to:shadow)
            var cuts = Path()
            for i in -18...18 {
                let y = CGFloat(i)*2.6
                cuts.move(to:CGPoint(x:-r,y:y+3))
                cuts.addQuadCurve(to:CGPoint(x:r,y:y-3),control:CGPoint(x:0,y:y+2))
            }
            g.stroke(cuts,with:.color(cream.opacity(0.33)),lineWidth:0.6)
        }.aspectRatio(1,contentMode:.fit)
    }
}
