import SwiftUI

let glass = Color(red:0.038,green:0.16,blue:0.21)
let teal = Color(red:0.105,green:0.34,blue:0.38)
let ice = Color(red:0.74,green:0.94,blue:1)
let mint = Color(red:0.52,green:0.96,blue:0.76)
let gold = Color(red:1,green:0.78,blue:0.43)
let coral = Color(red:1,green:0.57,blue:0.49)

struct Pane:View {
    let low:Double?
    let line:Int
    let preview:Bool
    var covers:[Bool] = []
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var grown = false
    static func reach(_ low:Double?,_ line:Int)->Double {
        guard let low, low.isFinite else {return 0}
        if low < -2 {return min(0.64,0.56+(-2-low)*0.016)}
        let distance = Double(line)-low
        if distance < 0 {return 0}
        return min(0.37,0.31+distance*0.015)
    }
    var body:some View {
        Greenhouse(progress:preview || reduce || grown ? 1:0,reach:Self.reach(low,line),covers:covers)
            .aspectRatio(1,contentMode:.fit)
            .onAppear {
                if !preview && !reduce && Self.reach(low,line)>0 {
                    withAnimation(.easeInOut(duration:1.2)){grown = true}
                }
            }
            .accessibilityHidden(true)
    }
}
struct Greenhouse:View,Animatable {
    var progress:Double
    let reach:Double
    let covers:[Bool]
    var animatableData:Double {
        get {progress}
        set {progress = newValue}
    }
    var body:some View {
        Canvas { ctx,size in
            let scale = min(size.width,size.height)/100
            ctx.translateBy(x:(size.width-100*scale)/2,y:(size.height-100*scale)/2)
            ctx.scaleBy(x:scale,y:scale)
            func p(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            func stroke(_ a:CGPoint,_ b:CGPoint,_ w:Double,_ color:Color){
                var path = Path()
                path.move(to:a)
                path.addLine(to:b)
                ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round))
            }
            func oval(_ x:Double,_ y:Double,_ r:Double,_ color:Color){
                ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(color))
            }
            let small = scale<0.32
            let a = p(7,36),b = p(50,6),c = p(93,36),d = p(93,92),e = p(7,92)
            var roof = Path()
            roof.addLines([a,b,c,d,e,a])
            ctx.fill(roof,with:.linearGradient(Gradient(colors:small ? [teal,glass,glass]:[ice,Color(red:0.13,green:0.52,blue:0.63),glass]),startPoint:b,endPoint:p(50,88)))
            if !small {
            ctx.drawLayer { layer in
                layer.clip(to:roof)
                for (x,w) in [(29.0,10.0),(44,3),(84,6)] {
                    var path = Path()
                    path.addLines([p(x,10),p(x-31,95)])
                    layer.stroke(path,with:.color(.white.opacity(0.14)),lineWidth:w)
                }
            }
            for (u,v) in [(a,c),(b,p(50,36)),(p(34,36),p(34,90)),(p(66,36),p(66,90))] {
                stroke(u,v,3.5,glass.opacity(0.75))
                stroke(p(u.x+1,u.y),p(v.x+1,v.y),1,ice.opacity(0.65))
            }
            ctx.fill(Path(ellipseIn:CGRect(x:18,y:26,width:64,height:64)),with:.radialGradient(Gradient(colors:[gold.opacity(0.85),gold.opacity(0)]),center:p(50,58),startRadius:2,endRadius:32))
            }
            stroke(p(50,36),p(50,48),2.8,glass)
            oval(50,55,small ? 10:7,gold)
            oval(50,54,4.5,Color(red:1,green:1,blue:0.86))
            stroke(p(44,48),p(56,48),4,glass)
            if scale<0.65 {
                SmallPots(covers:covers).draw(in:&ctx)
            } else {
            stroke(p(11,85),p(89,85),5,glass)
            stroke(p(11,83),p(89,83),2,ice)
            let limit = 4
            let count = min(limit,covers.count)
            for j in 0..<count {
                let x = 50+(Double(j)-Double(count-1)/2)*17
                let top = 65+4*sin(Double(j)*2)
                if covers[j] {
                    let cloth = Path(roundedRect:CGRect(x:x-8,y:top-4,width:16,height:86-top),cornerRadius:7)
                    ctx.fill(cloth,with:.linearGradient(Gradient(colors:[.white,ice,teal]),startPoint:p(x-7,top),endPoint:p(x+10,top+15)))
                    stroke(p(x-8,80),p(x+8,80),3,mint)
                    continue
                }
                stroke(p(x,90),p(x,top),3,glass)
                for i in 0..<4 {
                    let dir:Double = i%2==0 ? -1:1
                    let y = top+Double(i)*5
                    var leaf = Path()
                    leaf.move(to:p(x,y+4))
                    leaf.addQuadCurve(to:p(x+dir*10,y-6),control:p(x+dir*10,y+6))
                    leaf.addQuadCurve(to:p(x,y+4),control:p(x,y-6))
                    ctx.fill(leaf,with:.color(i<2 ? mint.opacity(0.8):glass))
                }
            }
            if covers.count>limit && scale>=0.65 {
                let badge = Path(roundedRect:CGRect(x:30,y:14,width:40,height:18),cornerRadius:8)
                ctx.fill(badge,with:.color(glass))
                let label = Text("+\(covers.count-limit)").font(.system(size:14,weight:.bold).width(.condensed)).foregroundColor(.white)
                ctx.draw(label,at:p(50,23))
            }
            }
            if reach>0 && progress>0 && scale>0 {
                let frost = WindowFrost(scale:scale,height:reach*100,progress:progress)
                var pane = ctx
                pane.clip(to:roof)
                frost.draw(in:&pane)
            }
            ctx.stroke(roof,with:.color(glass),style:StrokeStyle(lineWidth:8,lineJoin:.round))
            ctx.stroke(roof,with:.color(small ? Color(red:0.42,green:0.77,blue:0.81):ice),style:StrokeStyle(lineWidth:small ? 6:3.6,lineJoin:.round))
            stroke(p(6,94),p(94,94),5,teal)
            stroke(p(5,92),p(95,92),3,ice)
        }
    }
}

struct SmallPots {
    let covers:[Bool]
    var count:Int {min(3,covers.count)}
    var covered:Int {
        guard count>0 else {return 0}
        let share = Double(covers.filter{$0}.count)/Double(covers.count)
        if share==0 {return 0}
        if share==1 {return count}
        return min(count-1,max(1,Int((share*Double(count)).rounded())))
    }
    func draw(in ctx:inout GraphicsContext) {
        let domes = covered
        for i in 0..<count {
            let x = 50 + (Double(i)-Double(count-1)/2)*18
            func p(_ a:Double,_ b:Double)->CGPoint {CGPoint(x:x+a,y:b)}
            var pot = Path()
            pot.addLines([p(-7,76),p(7,76),p(5,87),p(-5,87)])
            pot.closeSubpath()
            ctx.fill(pot,with:.linearGradient(Gradient(colors:[gold,coral,Color(red:0.65,green:0.26,blue:0.16)]),startPoint:p(-6,76),endPoint:p(7,86)))
            for sign in [-1.0,1.0] {
                let tip = p(sign*8,sign<0 ? 65:62)
                var leaf = Path()
                leaf.move(to:p(0,76))
                leaf.addQuadCurve(to:tip,control:p(sign*10,76))
                leaf.addQuadCurve(to:p(0,76),control:p(-sign*2,64))
                ctx.fill(leaf,with:.color(sign<0 ? mint:Color(red:0.69,green:1,blue:0.47)))
            }
            ctx.fill(Path(CGRect(x:x-7.5,y:75,width:15,height:3)),with:.color(gold))
            if i<domes {
                var dome = Path()
                dome.move(to:p(-8,77))
                dome.addLine(to:p(-8,69))
                dome.addCurve(to:p(8,69),control1:p(-8,56),control2:p(8,56))
                dome.addLine(to:p(8,77))
                dome.closeSubpath()
                ctx.fill(dome,with:.linearGradient(Gradient(colors:[.white,ice,teal]),startPoint:p(-4,64),endPoint:p(9,78)))
                ctx.stroke(dome,with:.color(.white.opacity(0.9)),lineWidth:1.6)
            }
        }
    }
}

private struct WindowFrost {
    let scale:Double
    let height:Double
    let progress:Double

    func draw(in ctx:inout GraphicsContext) {
        let compact = scale<0.65
        let front = height*progress
        let depth = height/64
        for left in [true,false] {
            let root = CGPoint(x:left ? 9:91,y:90)
            let radius = front*(left ? 1.16:1.04)
            let haze = Gradient(colors:[ice.opacity(compact ? 0.94:0.48),ice.opacity(compact ? 0.55:0.2),ice.opacity(0)])
            var mist = ctx
            mist.translateBy(x:root.x,y:root.y)
            mist.scaleBy(x:compact ? 0.64:0.56,y:1)
            mist.fill(Path(CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2)),
                      with:.radialGradient(haze,center:.zero,startRadius:0,endRadius:radius))
        }
        let sill = CGRect(x:8,y:90-front*0.24,width:84,height:front*0.24)
        ctx.fill(Path(sill),with:.linearGradient(Gradient(colors:[.clear,ice.opacity(compact ? 0.46:0.35)]),
            startPoint:CGPoint(x:50,y:sill.minY),endPoint:CGPoint(x:50,y:90)))
        if compact {
            wedge(in:&ctx,left:true)
            wedge(in:&ctx,left:false)
            return
        }
        // Each curve has its own root, two horizontal controls, tip, rise and start.
        // Low sprays fan across the sill while the tallest curls follow the roof.
        let sprays:[(Double,Double,Double,Double,Double,Double)] = [
            (10,10,12,36,1,0),(11,10,27,29,0.65,0.08),
            (12,19,18,40,0.34,0.14),(15,29,23,47,0.14,0.19),
            (26,27,23,20,0.24,0.23),(34,32,40,45,0.12,0.32),
            (47,47,52,58,0.19,0.26),(58,53,54,51,0.09,0.38),
            (66,69,60,59,0.16,0.31),(78,74,77,71,0.28,0.17),
            (89,87,90,75,0.91,0.04),(90,84,84,66,0.52,0.11),
            (88,75,84,54,0.22,0.21),(90,93,84,85,0.41,0.15)
        ]
        for (index,s) in sprays.enumerated() {
            let phase = (progress-s.5)/(1-s.5)
            guard phase>0 else {continue}
            let rise = height*s.4
            let spread = 0.20+0.8*depth
            func point(_ t:Double)->CGPoint {
                let u = 1-t
                let x = s.0*u*u*u+3*s.1*t*u*u+3*s.2*t*t*u+s.3*t*t*t
                return CGPoint(x:s.0+(x-s.0)*spread,y:90-rise*(1.45*t-0.45*t*t))
            }
            let end = min(1,phase/0.76)
            let size = min(1,0.43+rise/55)
            var stem = Path()
            stem.move(to:point(0))
            for k in 1...16 {stem.addLine(to:point(end*Double(k)/16))}
            ctx.stroke(stem,with:.color(ice.opacity(0.8)),lineWidth:1.55*size)
            let length = hypot(point(1).x-s.0,rise)
            let count = max(3,Int(length/1.6))
            for j in 1...count {
                let t = Double(j)/Double(count+1)
                let q = min(1,(phase-t*0.76)/0.23)
                guard q>0 else {break}
                let base = point(t)
                let next = point(t+0.01)
                let angle = atan2(next.y-base.y,next.x-base.x)
                let sign:Double = (j+index)%2==0 ? 1:-1
                let ripple = sin(Double(j)*1.73+Double(index)*0.93)
                let theta = angle+sign*(0.79+0.21*ripple)
                let extent = size*(8+3*ripple)*(1-0.55*t)
                func tip(_ p:CGPoint,_ a:Double,_ d:Double)->CGPoint {
                    CGPoint(x:p.x+cos(a)*d,y:p.y+sin(a)*d)
                }
                func needle(_ a:CGPoint,_ b:CGPoint,_ width:Double) {
                    let dx = b.x-a.x, dy = b.y-a.y
                    let f = width*0.5/max(0.01,hypot(dx,dy))
                    var shard = Path()
                    shard.addLines([CGPoint(x:a.x-f*dy,y:a.y+f*dx),b,
                                    CGPoint(x:a.x+f*dy,y:a.y-f*dx)])
                    shard.closeSubpath()
                    ctx.fill(shard,with:.color(.white.opacity(0.84)))
                }
                needle(base,tip(base,theta,extent*q),1.3*size)
                for k in 1...3 {
                    let joint = 0.21*Double(k)
                    if q<=joint {break}
                    let origin = tip(base,theta,extent*joint)
                    let branch = theta+(k==2 ? sign:-sign)*0.82
                    let len = extent*(0.62-0.48*joint)*min(1,(q-joint)*3)
                    needle(origin,tip(origin,branch,len),0.83*size)
                }
            }
        }
    }

    func wedge(in ctx:inout GraphicsContext,left:Bool) {
        let h = height*progress
        let w = ((scale<0.32 ? 16:12)+height*0.24)*progress
        func p(_ x:Double,_ y:Double)->CGPoint {
            CGPoint(x:left ? 8+x*w:92-x*w,y:90-y*h)
        }
        let edge = left
            ? [p(0,0),p(0,0.83),p(0.66,1),p(0.31,0.68),p(0.61,0.74),p(0.36,0.42),p(0.84,0.54),p(0.46,0.22),p(1,0.12),p(0.68,0)]
            : [p(0,0),p(0,0.88),p(0.42,0.94),p(0.23,0.56),p(0.79,0.69),p(0.34,0.34),p(0.62,0.39),p(0.47,0.16),p(1,0.27),p(0.75,0)]
        var fan = Path()
        fan.addLines(edge)
        fan.closeSubpath()
        ctx.fill(fan,with:.linearGradient(Gradient(colors:[ice.opacity(0.94),.white.opacity(0.77)]),startPoint:p(0,0),endPoint:p(0,1)))
        var facets = Path()
        facets.addLines([p(0.09,0),p(0.12,0.7),p(0.27,0.3),p(0.55,0.42),p(0.23,0)])
        ctx.fill(facets,with:.color(.white.opacity(0.94)))
    }
}
