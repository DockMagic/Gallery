import SwiftUI

let enamel = Color(red:0.035, green:0.18, blue:0.18)
let ivory = Color(red:1, green:0.95, blue:0.81)
let brass = Color(red:0.97, green:0.75, blue:0.42)
let scarlet = Color(red:0.86, green:0.09, blue:0.05)

struct Probe: View {
    let s: Settings
    var large = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var angle: Double { s.targetAngle ?? -130 }
    private let steel = Color(red:0.27,green:0.32,blue:0.37)
    private var chrome: LinearGradient {
        LinearGradient(colors:[steel,.white,.gray,steel,.white,.gray,.white,steel],startPoint:.topLeading,endPoint:.bottomTrailing)
    }
    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let d = min(geo.size.width,h * (large ? 0.68 : 0.63))
            let tilt = large ? 22.0 : 0
            let length = (h-d/2-0.3)/cos(tilt * .pi/180)
            ZStack {
                stem(d,length).offset(y:length/2).rotationEffect(.degrees(tilt))
                dial(d)
            }.frame(width:d,height:d).position(x:geo.size.width/2,y:d/2)
        }.accessibilityHidden(true)
    }

    func hexagon(_ n: CGFloat) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:0,y:n/2))
        p.addLine(to:CGPoint(x:n/4,y:0))
        p.addLine(to:CGPoint(x:n*0.75,y:0))
        p.addLine(to:CGPoint(x:n,y:n/2))
        p.addLine(to:CGPoint(x:n*0.75,y:n))
        p.addLine(to:CGPoint(x:n/4,y:n))
        p.closeSubpath()
        return p
    }

    func stem(_ d: CGFloat,_ length: CGFloat) -> some View {
        let w = max(1.15,d*0.037)
        let nut = max(1.6,d*0.185)
        let metal = LinearGradient(colors:[steel,.white,.white,.gray,steel],startPoint:.leading,endPoint:.trailing)
        return ZStack(alignment:.top) {
            Path { p in
                p.move(to:.zero)
                p.addLine(to:CGPoint(x:w,y:0))
                p.addLine(to:CGPoint(x:w,y:length-min(w*2,d*0.23)))
                p.addLine(to:CGPoint(x:w/2,y:length))
                p.addLine(to:CGPoint(x:0,y:length-min(w*2,d*0.23)))
                p.closeSubpath()
            }.fill(metal).frame(width:w,height:length)
            ZStack {
                Rectangle().fill(metal).frame(width:nut*0.68,height:nut*1.12)
                hexagon(nut).fill(chrome).frame(width:nut,height:nut)
                Rectangle().fill(metal).frame(width:nut*0.5,height:nut*0.85)
            }.offset(y:d*0.46)
        }.frame(width:nut,height:length,alignment:.top)
    }

    func dial(_ d: CGFloat) -> some View {
        let tiny = d < 16
        return ZStack {
            Circle().fill(chrome)
            Circle().strokeBorder(.white.opacity(0.7),lineWidth:d*0.009)
            Circle().fill(steel).padding(d*0.049)
            Circle().fill(RadialGradient(colors:[ivory,ivory,brass],center:.center,startRadius:0,endRadius:d*0.46)).padding(d*0.062)
            Canvas { ctx,size in
                if let start = s.targetAngle {
                    var zone = Path()
                    zone.addArc(center:CGPoint(x:d/2,y:d/2),radius:d*(large ? 0.405 : 0.362),
                                startAngle:.degrees(start-90),endAngle:.degrees(30),clockwise:false)
                    ctx.stroke(zone,with:.color(Color(red:0.035,green:0.65,blue:0.33)),lineWidth:d*(large ? 0.048 : 0.14))
                }
                if !tiny {
                    let count = large ? 40 : 8
                    for i in 0...count {
                        let a = (-120 + 240*Double(i)/Double(count))*Double.pi/180
                        func point(_ r: Double) -> CGPoint {
                            CGPoint(x:d*(0.5+r*sin(a)),y:d*(0.5-r*cos(a)))
                        }
                        let major = i % (large ? 5 : 2) == 0
                        var path = Path()
                        path.move(to:point(0.421))
                        path.addLine(to:point(major ? (large ? 0.356 : 0.31) : 0.391))
                        ctx.stroke(path,with:.color(enamel),lineWidth:max(0.65,d*(major ? 0.012 : 0.005)))
                        if major && large {
                            let n = s.f ? 120+i*2 : 50+i
                            ctx.draw(Text(String(n)).font(.system(size:d*0.064,weight:.bold,design:.rounded)).foregroundColor(enamel),at:point(0.281))
                        }
                    }
                }
                if large {
                    ctx.draw(Text(s.unit).font(.system(size:17,weight:.bold,design:.serif)).foregroundColor(enamel),at:CGPoint(x:d/2,y:d*0.73))
                    ctx.draw(Text("MINIMUM").font(.system(size:10,weight:.bold)).tracking(1).foregroundColor(enamel),at:CGPoint(x:d/2,y:d*0.818))
                }
            }
            Path { p in
                p.move(to:CGPoint(x:d/2,y:d*(large ? 0.30 : 0.17)))
                let half = max(d*0.04,0.85)
                p.addLine(to:CGPoint(x:d/2+half,y:d*0.59))
                p.addLine(to:CGPoint(x:d/2-half,y:d*0.59))
                p.closeSubpath()
            }.fill(scarlet).rotationEffect(.degrees(angle))
                .animation(reduce ? nil : .spring(duration:0.64,bounce:0.15),value:angle)
            if large, let reading = s.readingAngle {
                Capsule().fill(.black).frame(width:2.4,height:d*0.203)
                    .offset(y:-d*0.1015).rotationEffect(.degrees(reading))
            }
            Circle().fill(enamel).frame(width:d*0.117,height:d*0.117)
            Circle().fill(chrome).frame(width:d*0.075,height:d*0.075)
            Circle().trim(from:0.57,to:0.69).stroke(.white.opacity(0.32),style:StrokeStyle(lineWidth:d*0.046,lineCap:.round)).padding(d*0.117)
            Circle().trim(from:0.55,to:0.77).stroke(.white.opacity(0.55),style:StrokeStyle(lineWidth:d*0.026,lineCap:.round)).padding(d*0.075)
        }.frame(width:d,height:d)
    }
}
