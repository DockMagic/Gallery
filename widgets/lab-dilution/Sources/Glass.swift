import SwiftUI

struct Vessel: View {
    let level: Double
    var tint: Color = blue
    var flask = false
    var capacity: Double? = nil
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        if reduce {
            Glass(level:level,tint:tint,flask:flask,capacity:capacity,tilt:0)
                .transaction { $0.animation = nil }
        } else {
            Color.clear.keyframeAnimator(initialValue:0.0,trigger:level) { _, tilt in
                Glass(level:level,tint:tint,flask:flask,capacity:capacity,tilt:tilt)
                    .animation(.easeInOut(duration:0.36),value:level)
            } keyframes: { _ in
                CubicKeyframe(0.0,duration:0.27)
                CubicKeyframe(3.2,duration:0.09)
                CubicKeyframe(-2.1,duration:0.14)
                CubicKeyframe(1.15,duration:0.14)
                CubicKeyframe(-0.55,duration:0.13)
                CubicKeyframe(0.22,duration:0.11)
                CubicKeyframe(0.0,duration:0.08)
            }
        }
    }
}

struct Glass: View, Animatable {
    var level: Double
    let tint: Color
    let flask: Bool
    let capacity: Double?
    let tilt: Double
    var animatableData: Double {
        get {level}
        set {level = newValue}
    }

    var body: some View {
        Canvas { g,size in
            let k = min(size.width/80,size.height/100)
            guard k > 0 else { return }
            g.translateBy(x:(size.width-80*k)/2,y:(size.height-100*k)/2)
            g.scaleBy(x:k,y:k)
            func oval(_ y:Double,_ w:Double,_ h:Double)->Path {
                Path(ellipseIn:CGRect(x:40-w/2,y:y-h/2,width:w,height:h))
            }
            func line(_ x:Double,_ y:Double,_ end:Double,_ bottom:Double)->Path {
                Path { p in p.move(to:.init(x:x,y:y)); p.addLine(to:.init(x:end,y:bottom)) }
            }
            func shade(_ path:Path,_ colors:[Color]) {
                g.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:.init(x:6,y:0),endPoint:.init(x:74,y:0)))
            }
            let thin = max(0.9,0.65/k)
            g.drawLayer { layer in
                layer.addFilter(.blur(radius:2.2))
                layer.fill(oval(94,76,7),with:.color(ink.opacity(0.34)))
            }
            g.fill(oval(93,61,6),with:.color(ink.opacity(0.27)))
            let neck = flask ? 11.0 : 31.0
            var wall = Path()
            wall.move(to:.init(x:40-neck,y:9))
            if flask { wall.addLine(to:.init(x:29,y:35)) }
            wall.addLine(to:.init(x:flask ? 5:9,y:83))
            wall.addCurve(to:.init(x:flask ? 75:71,y:83),control1:.init(x:0,y:99),control2:.init(x:80,y:99))
            if flask { wall.addLine(to:.init(x:51,y:35)) }
            wall.addLine(to:.init(x:40+neck,y:9))
            shade(wall,[blue.opacity(0.52),ice,.white,ice.opacity(0.45),.white,ice,blue.opacity(0.54)])
            g.stroke(wall,with:.color(blue.opacity(0.76)),lineWidth:thin)
            if level > 0 {
                // A tapered flask holds more per unit of height near its base.
                let f = min(1,level)
                let r = flask ? pow(32768 - f*32039,1.0/3.0) : 28
                let y = flask ? 83-(32-r)*2 : 84-64*f
                let d = tilt*min(1,(86-y)/5)
                let base = flask ? 32.0:28.0
                var liquid = Path()
                liquid.move(to:.init(x:40-r,y:y-d))
                liquid.addLine(to:.init(x:40-base,y:84))
                liquid.addCurve(to:.init(x:40+base,y:84),control1:.init(x:40-base,y:95),control2:.init(x:40+base,y:95))
                liquid.addLine(to:.init(x:40+r,y:y+d))
                shade(liquid,[tint,tint.opacity(0.53),tint.opacity(0.86),tint])
                var top = g
                top.translateBy(x:40,y:y)
                top.rotate(by:.radians(atan(d/r)))
                top.translateBy(x:-40,y:0)
                top.fill(oval(0,2*r,r*0.31),with:.color(tint))
                top.fill(oval(-0.4,2*r-1,r*0.26),with:.color(.white.opacity(0.51)))
                top.stroke(oval(0,2*r,r*0.31),with:.color(.white.opacity(0.86)),lineWidth:0.65)
            }
            if !flask {
                var lip = Path()
                lip.move(to:.init(x:9,y:20))
                lip.addLine(to:.init(x:1,y:5))
                lip.addQuadCurve(to:.init(x:20,y:5),control:.init(x:8,y:7))
                g.fill(lip,with:.color(ice))
                g.stroke(lip,with:.color(blue),lineWidth:thin)
            }
            let rim = oval(9,2*neck+5,flask ? 7:12)
            shade(rim,[ice,.white,blue.opacity(0.25),.white,ice])
            g.stroke(rim,with:.color(blue),lineWidth:thin*1.25)
            g.stroke(oval(9,2*neck,flask ? 4:9),with:.color(.white),lineWidth:thin)
            let glint = flask ? line(34,14,34,35):line(15,17,15,81)
            g.stroke(glint,with:.color(.white),style:StrokeStyle(lineWidth:3.6,lineCap:.round))
            if flask {g.stroke(line(34,36,12,82),with:.color(.white.opacity(0.91)),lineWidth:4)}
            g.stroke(flask ? line(47,36,69,81):line(66,17,66,81),with:.color(.white.opacity(0.78)),lineWidth:1.6)
            g.stroke(line(20,89,56,89),with:.color(.white.opacity(0.5)),lineWidth:1.4)
            if !flask, k >= 1 {
                let panel = Path(roundedRect:CGRect(x:19,y:15,width:29,height:66),cornerRadius:4)
                g.fill(panel,with:.color(.white.opacity(0.72)))
            }
            let enamel = Color(red:0.0,green:0.3,blue:0.95)
            for i in stride(from:0,through:8,by:k < 0.5 ? 2:1) {
                let y = flask ? 47+Double(i)*4.5:20+Double(i)*8
                let x = flask ? 47+(y-47)*0.45 : 61
                let tick = line(x-(i%2 == 0 ? 12:6),y,x,y)
                g.stroke(tick,with:.color(.white.opacity(0.8)),lineWidth:thin+1.4)
                g.stroke(tick,with:.color(enamel),lineWidth:thin+0.3)
                if !flask, k >= 1, i%2 == 0, i < 8, let capacity {
                    let value = String(format:"%.4g",capacity*Double(8-i)/8)
                    if value.count <= 5 {
                        let label = Text(value).font(.system(size:8,weight:.bold,design:.rounded))
                        let point = CGPoint(x:46,y:y)
                        g.draw(label.foregroundColor(.white),at:.init(x:46,y:y+0.8),anchor:.trailing)
                        g.draw(label.foregroundColor(enamel),at:point,anchor:.trailing)
                    }
                }
            }
            if !flask && k >= 1 {
                g.draw(Text("mL").font(.system(size:8,weight:.bold)).foregroundColor(enamel),at:.init(x:35,y:76))
            }
        }
    }
}
