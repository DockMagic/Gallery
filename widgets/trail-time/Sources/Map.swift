import SwiftUI

let paper = Color(red:1,green:0.957,blue:0.816)
let pine = Color(red:0.065,green:0.224,blue:0.18)
let rust = Color(red:0.68,green:0.18,blue:0.08)
let ochre = Color(red:0.56,green:0.36,blue:0.14)

struct Survey: View {
    let legs:[Leg]
    var large = false
    @Environment(\.accessibilityReduceMotion) var reduce

    var body:some View {
        let route = Route(legs)
        Canvas { ctx,size in
            let w = size.width, h = size.height
            let u = min(w,h)
            func point(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:w*x,y:h*y) }
            for (x,y) in [(0.14,0.16),(0.88,0.55),(0.37,1.16)] {
                for j in (1...(large ? 16 : 8)).reversed() {
                    var line = Path()
                    let r = Double(j)*u*(large ? 0.055 : 0.105)
                    for i in 0...96 {
                        let a = Double(i)*Double.pi/48
                        let d = r*(1+0.15*sin(3*a+y*8+r/u)+0.09*cos(5*a)+0.055*sin(8*a+x*12)+0.01*cos(27*a))
                        let p = CGPoint(x:w*x+1.28*d*cos(a),y:h*y+d*sin(a))
                        if i == 0 { line.move(to:p) } else { line.addLine(to:p) }
                    }
                    if j%4 == 0 { ctx.fill(line,with:.color(.green.opacity(0.055))) }
                    ctx.stroke(line,with:.color(ochre.opacity(j%4 == 0 ? 0.64 : 0.36)),lineWidth:j%4 == 0 ? 1 : 0.55)
                }
            }
            var stream = Path()
            stream.move(to:point(0.62,-0.1))
            stream.addCurve(to:point(0.43,0.51),control1:point(0.34,0.22),control2:point(0.68,0.32))
            stream.addCurve(to:point(0.13,1.1),control1:point(0.22,0.68),control2:point(0.48,0.79))
            ctx.stroke(stream,with:.color(.cyan.opacity(0.55)),lineWidth:max(1,u*0.022))
            if large {
                for (x,y) in [(0.12,0.28),(0.16,0.21),(0.19,0.31),(0.68,0.55),(0.72,0.63),(0.76,0.56),(0.32,0.41)] {
                    let p = point(x,y)
                    var tree = Path()
                    tree.move(to:p)
                    tree.addLine(to:CGPoint(x:p.x,y:p.y-11))
                    for dy in [3.0,6.0] {
                        tree.move(to:CGPoint(x:p.x-dy*0.66,y:p.y-dy))
                        tree.addLine(to:CGPoint(x:p.x,y:p.y-dy-5))
                        tree.addLine(to:CGPoint(x:p.x+dy*0.66,y:p.y-dy))
                    }
                    ctx.stroke(tree,with:.color(pine),lineWidth:1.3)
                }
                ctx.draw(Text("N").font(.system(size:11,weight:.bold,design:.serif)).foregroundColor(pine),at:CGPoint(x:w-18,y:12))
                var north = Path()
                north.addLines([CGPoint(x:w-23,y:36),CGPoint(x:w-18,y:19),CGPoint(x:w-13,y:36),CGPoint(x:w-18,y:32)])
                ctx.fill(north,with:.color(pine))
            }
            if !large { route.profile(&ctx,size,strip:false) }
        }
        .background(paper)
        .overlay {
            Color.clear.keyframeAnimator(initialValue:1.0,trigger:legs) { _,fraction in
                Canvas { ctx,size in
                    route.draw(&ctx,size,large:large,time:reduce ? route.duration : fraction*route.duration)
                }
            } keyframes: { _ in
                MoveKeyframe(reduce ? 1.0 : 0.0)
                LinearKeyframe(1.0,duration:reduce || legs.isEmpty ? 0:route.duration)
            }
        }
        .clipped()
    }
}

extension Route {
    func draw(_ ctx:inout GraphicsContext,_ size:CGSize,large:Bool,time:Double) {
        let parts = segments(size,large:large)
        guard let origin = parts.first?.first, let end = parts.last?.last else { return }
        let scale = large ? 1.0 : min(0.78,max(0.36,min(size.height,size.width)/65))
        let width = max(1.35,3.6*scale)
        for (i,part) in parts.enumerated() {
            let fraction = progress(i,at:time)
            if fraction <= 0 { break }
            var line = Path()
            line.addLines(part)
            let ink = line.trimmedPath(from:0,to:fraction)
            ctx.stroke(ink,with:.color(paper),style:StrokeStyle(lineWidth:width+2,lineCap:.round))
            ctx.stroke(ink,with:.color(rust),style:StrokeStyle(lineWidth:width,lineCap:.round,dash:[0.1,width*1.85]))
        }
        for (i,part) in parts.dropLast().enumerated() where time >= finish(i) {
            guard let p = part.last else { continue }
            let pulse = max(0,1-(time-finish(i))/0.16)
            let r = (2.6+2.2*pulse)*scale
            var tick = Path()
            tick.addLines([CGPoint(x:p.x,y:p.y-r),CGPoint(x:p.x+r,y:p.y),CGPoint(x:p.x,y:p.y+r),CGPoint(x:p.x-r,y:p.y)])
            tick.closeSubpath()
            ctx.fill(tick,with:.color(pine))
            ctx.stroke(tick,with:.color(paper),lineWidth:0.9)
        }
        let r = min(size.height*0.23,4.5*scale)
        let ring = Path(ellipseIn:CGRect(x:origin.x-r,y:origin.y-r,width:2*r,height:2*r))
        ctx.fill(ring,with:.color(paper))
        ctx.stroke(ring,with:.color(rust),lineWidth:max(1.2,2.2*scale))

        let t = (time-finish(count-1))/0.32
        guard t >= 0 else { return }
        let offset = t < 0.58 ? -14*(1-pow(t/0.58,2)) : 2*sin((t-0.58)*Double.pi/0.42)
        let foot = CGPoint(x:end.x,y:end.y+offset*scale)
        let top = CGPoint(x:end.x,y:foot.y-min(20*scale,size.height*0.42))
        var pole = Path()
        pole.addLines([foot,top])
        var flag = Path()
        let length = min(14*scale,size.width*0.17)
        flag.addLines([top,CGPoint(x:top.x+length,y:top.y+length*0.33),CGPoint(x:top.x,y:top.y+length*0.67)])
        flag.closeSubpath()
        ctx.stroke(pole,with:.color(paper),lineWidth:4*scale)
        ctx.stroke(flag,with:.color(paper),lineWidth:2*scale)
        ctx.fill(flag,with:.color(rust))
        ctx.stroke(pole,with:.color(pine),lineWidth:max(1,2*scale))
    }
}
