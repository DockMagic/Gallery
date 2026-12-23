import SwiftUI

let gilt = Color(rgb:0xffd78e)
let night = Color(rgb:0x110916)
let wine = Color(rgb:0x50142d)

struct Velvet: View {
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[wine,night,Color(rgb:0x1d1026),.black]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            for side in [false,true] {
                var c = g
                if side { c.translateBy(x:w,y:0); c.scaleBy(x:-1,y:1) }
                let a = min(w*0.16,h*0.22)
                for i in 0..<5 {
                    let t = CGFloat(5-i)/5
                    var p = Path()
                    p.move(to:.zero)
                    p.addLine(to:CGPoint(x:a*t,y:0))
                    p.addQuadCurve(to:CGPoint(x:a*t*0.28,y:h*0.66),control:CGPoint(x:a*t*0.8,y:h*0.47))
                    p.addQuadCurve(to:CGPoint(x:a*t*0.57,y:h),control:CGPoint(x:a*t*0.5,y:h*0.8))
                    p.addLine(to:CGPoint(x:0,y:h))
                    p.closeSubpath()
                    c.fill(p,with:.linearGradient(Gradient(colors:[Color(rgb:0x30051a),Color(rgb:0xa22142),Color(rgb:0x46081e),Color(rgb:0x921233),Color(rgb:0x29091b)]),startPoint:.zero,endPoint:CGPoint(x:a*t,y:0)))
                    c.stroke(p,with:.color(Color(rgb:0xe34759).opacity(0.36)),lineWidth:0.6)
                }
                var tie = Path()
                tie.move(to:CGPoint(x:0,y:h*0.64))
                tie.addLine(to:CGPoint(x:a*0.31,y:h*0.67))
                c.stroke(tie,with:.color(gilt),lineWidth:max(1,h*0.014))
            }
        }
    }
}

struct Cone: Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:r.width*0.4,y:0))
        p.addLine(to:CGPoint(x:r.width*0.6,y:0))
        p.addLine(to:CGPoint(x:r.maxX,y:r.maxY))
        p.addQuadCurve(to:CGPoint(x:0,y:r.maxY),control:CGPoint(x:r.midX,y:r.height*0.92))
        p.closeSubpath()
        return p
    }
}
struct Beam:View {
    let light:Light
    let small:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { proxy in
            let h = proxy.size.height
            ZStack(alignment:.top) {
                ForEach([light.rawValue],id:\.self) { _ in
                    ZStack(alignment:.top) {
                        Cone().fill(LinearGradient(colors:[light.tint,light.tint.opacity(0.78),light.tint.opacity(small ? 0.52 : 0.22)],startPoint:.top,endPoint:.bottom)).frame(height:h*0.9)
                        Ellipse().fill(light.tint.opacity(0.22)).frame(height:h*0.2).offset(y:h*0.8)
                        Ellipse().fill(light.tint).frame(height:h*0.105).offset(y:h*0.845)
                    }
                    .transition(.asymmetric(insertion:.scale(scale:0.01,anchor:.top),removal:.opacity))
                }
            }.animation(reduce ? nil : .easeOut(duration:0.2).delay(0.22),value:light)
        }
    }
}
struct Lamp:View {
    var body:some View {
        GeometryReader { proxy in
            let h = proxy.size.height
            ZStack(alignment:.bottom) {
                RoundedRectangle(cornerRadius:h*0.2)
                    .fill(LinearGradient(colors:[.black,Color(rgb:0xa07b65),Color(rgb:0x413035),.black],startPoint:.leading,endPoint:.trailing))
                    .padding(.horizontal,h*0.18)
                Capsule().fill(gilt).frame(height:h*0.35)
                Capsule().fill(.white).frame(height:h*0.2).padding(.horizontal,h*0.22)
            }
        }
    }
}

struct Dancer:View {
    let flipped:Bool
    var body:some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/60,y:s.height/86)
            let ink = Color(rgb:0x160d20)
            func line(_ a:CGPoint,_ b:CGPoint,_ c:CGPoint,_ thickness:CGFloat) {
                var p = Path()
                p.move(to:a); p.addQuadCurve(to:c,control:b)
                g.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:thickness,lineCap:.round))
            }
            line(CGPoint(x:30,y:43),CGPoint(x:33,y:65),CGPoint(x:27,y:82),4)
            line(CGPoint(x:29,y:44),CGPoint(x:42,y:52),CGPoint(x:57,y:36),4)
            line(CGPoint(x:30,y:26),CGPoint(x:9,y:22),CGPoint(x:5,y:10),3)
            line(CGPoint(x:31,y:25),CGPoint(x:52,y:17),CGPoint(x:35,y:3),3)
            line(CGPoint(x:29,y:18),CGPoint(x:28,y:25),CGPoint(x:31,y:33),4)
            for r in [CGRect(x:22,y:10,width:12,height:13),CGRect(x:26,y:6,width:7,height:7)] {
                g.fill(Path(ellipseIn:r),with:.color(ink))
            }
            var dress = Path()
            dress.move(to:CGPoint(x:23,y:24))
            dress.addLine(to:CGPoint(x:37,y:24))
            dress.addQuadCurve(to:CGPoint(x:49,y:46),control:CGPoint(x:28,y:36))
            dress.addQuadCurve(to:CGPoint(x:10,y:48),control:CGPoint(x:29,y:56))
            dress.addQuadCurve(to:CGPoint(x:23,y:24),control:CGPoint(x:31,y:34))
            g.fill(dress,with:.color(ink))
        }.scaleEffect(x:flipped ? -1 : 1,y:1)
    }
}
