import SwiftUI

struct Blister: View {
    let index: Int
    let gold: Bool
    let popped: Bool
    var hit: Int? = nil
    @State private var pulse = 0
    @State private var squash = false
    @State private var burst = false
    @State private var travel = 0.0
    @Environment(\.accessibilityReduceMotion) var reduce

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width,geo.size.height)
            Canvas { ctx, size in
                ctx.translateBy(x:d/2,y:d/2)
                ctx.scaleBy(x:d/100,y:d/100)
                if popped && !squash { dent(&ctx) }
                else { dome(&ctx) }
            }
            .scaleEffect(x:squash ? 1.04 : 1,y:squash ? 0.63 : 1)
            if burst {
                ForEach(0..<(gold ? 26 : 7),id:\.self) { i in
                    let angle = Double(i)*2.4
                    let radius = d*(0.25 + travel*(gold ? 0.8+Double(i%5)*0.33 : 0.36))
                    Capsule()
                        .fill(gold ? [Color.orange,.white,.pink,.yellow,.blue,.mint][i%6] : .white)
                        .frame(width:d*0.064,height:d*0.16)
                        .rotationEffect(.radians(angle + 1.57 + (gold ? travel*7 : 0)))
                        .position(x:d/2+cos(angle)*radius,y:d/2+sin(angle)*radius+(gold ? travel*travel*d*0.68 : 0))
                        .opacity(1-travel*travel)
                }
            }
        }
        .onChange(of:hit ?? (popped ? 1 : -1)) { _, _ in
            guard popped, !reduce else { return }
            pulse += 1
            burst = false
            withAnimation(.easeIn(duration:0.066)) { squash = true }
        }
        .task(id:pulse) {
            guard pulse > 0 && popped else { return }
            do {
                try await Task.sleep(for:.milliseconds(72))
                squash = false
                travel = 0
                burst = true
                let duration = gold ? 760 : 190
                withAnimation(.easeOut(duration:Double(duration)/1000)) { travel = 1 }
                try await Task.sleep(for:.milliseconds(duration))
                burst = false
            } catch { return }
        }
        .zIndex(burst ? 1 : 0)
    }

    func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) -> Path {
        Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
    }
    func dome(_ g:inout GraphicsContext) {
        let shade = gold ? Color(red:0.7,green:0.32,blue:0.01) : Color(red:0.09,green:0.38,blue:0.69)
        let mid = gold ? Color.orange : Color.cyan
        let light = gold ? Color.yellow : Color(red:0.64,green:0.92,blue:1)
        let rim = oval(0,0,87,87)
        g.fill(oval(2,3,96,94),with:.radialGradient(Gradient(colors:[ink.opacity(0.56),.clear]),center:CGPoint(x:2,y:3),startRadius:32,endRadius:48))
        g.fill(rim,with:.linearGradient(Gradient(colors:[.white,light,shade,light,.white]),startPoint:CGPoint(x:-12,y:-42),endPoint:CGPoint(x:16,y:44)))
        g.fill(oval(0,-1,82,82),with:.radialGradient(Gradient(colors:[.white,light.opacity(0.84),mid.opacity(0.35),shade.opacity(0.78),light]),center:CGPoint(x:-11,y:-17),startRadius:0,endRadius:63))
        g.stroke(rim,with:.color(.white.opacity(0.8)),lineWidth:1.6)
        g.fill(oval(6,26,48,18),with:.radialGradient(Gradient(colors:[light,.clear]),center:CGPoint(x:6,y:30),startRadius:0,endRadius:23))
        g.rotate(by:.degrees(Double(index*13%15)-7))
        var shine = Path()
        shine.move(to:CGPoint(x:-31,y:-12))
        shine.addCurve(to:CGPoint(x:3,y:-34),control1:CGPoint(x:-31,y:-26),control2:CGPoint(x:-10,y:-39))
        shine.addCurve(to:CGPoint(x:-31,y:-12),control1:CGPoint(x:11,y:-25),control2:CGPoint(x:-21,y:-28))
        g.fill(shine,with:.color(.white.opacity(0.92)))
        g.fill(oval(-32,-4,5,7),with:.color(.white))
        var arc = Path()
        arc.addArc(center:.zero,radius:36,startAngle:.degrees(17),endAngle:.degrees(79),clockwise:false)
        g.stroke(arc,with:.color(.white.opacity(0.73)),style:StrokeStyle(lineWidth:2.6,lineCap:.round))
    }

    func dent(_ g:inout GraphicsContext) {
        let rim = oval(0,0,81,81)
        g.fill(rim,with:.linearGradient(Gradient(colors:[ink.opacity(0.39),ink.opacity(0.09),.white.opacity(0.44)]),startPoint:CGPoint(x:0,y:-40),endPoint:CGPoint(x:0,y:40)))
        g.stroke(rim,with:.color(.white.opacity(0.59)),lineWidth:2)
        g.rotate(by:.degrees(Double(index*97)))
        for k in 0..<13 {
            g.rotate(by:.degrees(27.69 + 8*sin(Double(index+7*k))))
            let x = CGFloat((index+3*k)%8)
            var p = Path()
            p.move(to:CGPoint(x:3+2*x,y:x-4))
            p.addQuadCurve(to:CGPoint(x:39-x/2,y:5),control:CGPoint(x:23,y:-8+1.8*x))
            p.addLine(to:CGPoint(x:25,y:1))
            g.stroke(p,with:.color(ink.opacity(0.22)),lineWidth:2)
            g.translateBy(x:0,y:2)
            g.fill(p,with:.color(.white.opacity(0.45)))
            g.translateBy(x:0,y:-2)
        }
    }
}
