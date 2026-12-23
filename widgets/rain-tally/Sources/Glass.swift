import SwiftUI
let deep = Color(red:0.025,green:0.14,blue:0.17)
let ice = Color(red:0.62,green:0.98,blue:0.96)
let gold = Color(red:1,green:0.86,blue:0.55)
struct Fence:View {
    var body:some View {
        Canvas { g,s in
            let w = s.width,h = s.height
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[Color(red:0.39,green:0.67,blue:0.71),Color(red:0.94,green:1,blue:0.93),Color(red:0.42,green:0.66,blue:0.66)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h*0.72)))
            let pitch = min(46,w/6,h*0.36)
            guard pitch>0 else{return}
            for i in 0...Int(w/pitch)+1 {
                let x = CGFloat(i)*pitch-pitch*0.3,y = h*(0.26+0.032*sin(CGFloat(i)*7.1))
                var p = Path()
                p.move(to:CGPoint(x:x,y:h))
                for pt in [CGPoint(x:x,y:y+pitch*0.30),CGPoint(x:x+pitch*0.41,y:y),CGPoint(x:x+pitch*0.82,y:y+pitch*0.30),CGPoint(x:x+pitch*0.82,y:h)] {p.addLine(to:pt)}
                g.fill(p,with:.linearGradient(Gradient(colors:[Color(red:0.38,green:0.57,blue:0.53),deep.opacity(0.74),deep.opacity(0.85)]),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x+pitch,y:0)))
                var edge = Path()
                edge.move(to:CGPoint(x:x,y:y+pitch*0.30))
                edge.addLine(to:CGPoint(x:x+pitch*0.41,y:y))
                edge.addLine(to:CGPoint(x:x+pitch*0.82,y:y+pitch*0.30))
                g.stroke(edge,with:.color(.white.opacity(0.84)),lineWidth:min(2,pitch*0.065))
                for j in 1...5 {
                    let a = x+pitch*CGFloat(j)/8
                    var grain = Path()
                    grain.move(to:CGPoint(x:a,y:y+pitch*0.34))
                    grain.addQuadCurve(to:CGPoint(x:a,y:h),control:CGPoint(x:a+sin(a)*pitch*0.18,y:h*0.55))
                    g.stroke(grain,with:.color(.white.opacity(0.065)),lineWidth:0.8)
                }
            }
            g.fill(Path(CGRect(x:0,y:h*0.61,width:w,height:h*0.12)),with:.color(deep.opacity(0.45)))
        }
    }
}
struct Tube:View {
    var level:Double
    var preview = false
    var scale:GaugeScale? = nil
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var fill = 0.0
    @State private var phase = 0.0
    func move(){
        withAnimation(reduced || preview ? nil : .easeOut(duration:0.84)){
            fill = level
            phase += 1
        }
    }
    var body:some View {
        Glass(fill:preview || reduced ? level : fill,phase:reduced || preview ? 0 : phase,scale:scale)
            .onAppear{move()}.onChange(of:level){_,_ in move()}
    }
}
struct Glass:View,Animatable {
    var fill:Double
    var phase:Double
    var scale:GaugeScale?
    var animatableData:AnimatablePair<Double,Double>{
        get{.init(fill,phase)}
        set{fill = newValue.first;phase = newValue.second}
    }
    var body:some View {
        Canvas {g,s in
            let w = s.width,h = s.height,r = min(w*0.19,h*0.06)
            let rect = CGRect(x:w*0.11,y:r,width:w*0.78,height:h-r-1)
            let jar = Path(roundedRect:rect,cornerRadius:r)
            let top = scale == nil ? rect.minY+2 : 22, bottom = scale == nil ? rect.maxY-2 : 190
            g.fill(jar,with:.color(deep.opacity(0.54)))
            g.drawLayer{ layer in
                layer.clip(to:jar)
                if fill>0 {
                    let y = bottom-(bottom-top)*min(fill,1)
                    let t = phase-floor(phase)
                    let tilt = min(w*0.26,h*0.11)*sin(t*4*Double.pi)*(1-t)
                    var water = Path()
                    water.move(to:CGPoint(x:0,y:y-tilt))
                    water.addQuadCurve(to:CGPoint(x:w,y:y+tilt),control:CGPoint(x:w/2,y:y+r*(scale == nil ? 0.6:0.16)))
                    layer.stroke(water,with:.color(ice),lineWidth:3)
                    water.addLine(to:CGPoint(x:w,y:h))
                    water.addLine(to:CGPoint(x:0,y:h))
                    layer.fill(water,with:.linearGradient(Gradient(colors:[Color.cyan,Color(red:0,green:0.38,blue:0.62)]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:h)))
                }
                layer.fill(jar,with:.linearGradient(Gradient(colors:[.white.opacity(0.08),.white.opacity(0.73),.clear,.clear,deep.opacity(0.26),.white.opacity(0.45)]),startPoint:CGPoint(x:rect.minX,y:0),endPoint:CGPoint(x:rect.maxX,y:0)))
            }
            g.stroke(jar,with:.color(.white.opacity(0.85)),lineWidth:1)
            let n = scale?.ticks ?? (h>80 ? 16 : h>40 ? 8 : 4)
            for i in (scale == nil ? 1:0)..<(scale == nil ? n:n+1) {
                let y = bottom-(bottom-top)*CGFloat(i)/CGFloat(n)
                if scale != nil {
                    let length:CGFloat = i%10==0 ? 25:i%5==0 ? 16:8
                    let tick = Path(CGRect(x:12,y:y,width:length,height:i%10==0 ? 1.6:0.8))
                    g.stroke(tick,with:.color(deep.opacity(0.65)),lineWidth:1)
                    g.fill(tick,with:.color(.white))
                    continue
                }
                let mark = CGRect(x:w*(i%2==0 ? 0.42:0.61),y:y,width:w*(i%2==0 ? 0.42:0.23),height:1)
                g.fill(Path(mark.offsetBy(dx:0,dy:0.8)),with:.color(deep))
                g.fill(Path(mark),with:.color(.white))
            }
            if scale != nil {
                let y = bottom-(bottom-top)*min(fill,1)
                let grip = Path(roundedRect:CGRect(x:7,y:y-2,width:66,height:4),cornerRadius:2)
                g.stroke(grip,with:.color(deep),lineWidth:2)
                g.fill(grip,with:.color(gold))
            }
            let rim = Path(ellipseIn:CGRect(x:0.7,y:0.7,width:w-1.4,height:r*1.6))
            g.fill(rim,with:.color(deep.opacity(0.77)))
            g.stroke(rim,with:.color(.white),lineWidth:1.3)
        }
    }
}
