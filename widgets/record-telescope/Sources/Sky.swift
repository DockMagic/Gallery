import SwiftUI

enum Ink {
    static let deep = Color(red: 0.025, green: 0.061, blue: 0.119)
    static let blue = Color(red: 0.072, green: 0.155, blue: 0.237)
    static let gold = Color(red: 1, green: 0.802, blue: 0.465)
    static let pale = Color(red: 1, green: 0.943, blue: 0.783)
    static let copper = Color(red: 0.59, green: 0.31, blue: 0.13)
    static let mist = Color(red: 0.68, green: 0.803, blue: 0.87)
    static let ice = Color(red: 0.57, green: 0.87, blue: 1)
    static let coral = Color(red: 1, green: 0.61, blue: 0.49)
}

func polar(_ p: CGPoint, _ radius: CGFloat, _ degrees: Double) -> CGPoint {
    let radians: CGFloat = CGFloat(degrees) * CGFloat.pi / 180
    return CGPoint(x: p.x + radius * cos(radians), y: p.y + radius * sin(radians))
}

func disk(_ p: CGPoint, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: p.x-r, y: p.y-r, width: r*2, height: r*2))
}

struct Firmament: View {
    var large = false
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let field = Path(CGRect(origin: .zero, size: size))
            let center = CGPoint(x: w * 0.42, y: h * 1.25)
            let glow = Color(red: 0.09, green: 0.36, blue: 0.45)
            g.fill(field, with: .radialGradient(Gradient(colors: [glow,Ink.blue,Ink.deep]), center: center, startRadius: 0, endRadius: max(h*1.5,w*0.64)))
            // A fine band of stardust. Only the larger, faceted stars are watches.
            var seed: UInt64 = 1027
            func random() -> Double {
                seed = seed &* 6364136223846793005 &+ 1
                return Double(seed >> 32) / 4294967296
            }
            for i in 0..<(large ? 1320 : Int(min(w*h/56,160))) {
                let x = w * random()
                let y = i % 2 == 0 ? h * random() : h * (0.81 - 0.7*x/max(w,1) + (random()+random()+random()-1.5)*0.31)
                let r = large ? (i % 37 == 0 ? 1.1 : 0.23 + random()*0.45) : 0.55
                let tint = i % 7 == 0 ? Ink.gold : Ink.ice
                g.fill(disk(CGPoint(x:x,y:y),r),with:.color(tint.opacity(0.2 + random()*0.64)))
            }
            let pivot = CGPoint(x:w*0.52, y:h*1.66)
            let unit = max(1,h*0.235)
            for i in 3...10 {
                g.stroke(disk(pivot,CGFloat(i)*unit),with:.color(Ink.ice.opacity(large ? 0.18 : 0.16)),lineWidth:0.65)
            }
            for i in -8...8 {
                var meridian = Path()
                meridian.move(to:pivot)
                meridian.addLine(to:polar(pivot, w+h*2, Double(i)*10 - 90))
                g.stroke(meridian,with:.color(Ink.ice.opacity(0.13)),lineWidth:0.55)
            }
            guard large else { return }
            let radius = unit*7
            g.stroke(disk(pivot,radius),with:.color(Ink.gold.opacity(0.52)),lineWidth:1)
            g.stroke(disk(pivot,radius-12),with:.color(Ink.gold.opacity(0.3)),lineWidth:0.7)
            var ticks = Path()
            for i in -88...88 {
                let a = Double(i)*0.8 - 90
                ticks.move(to:polar(pivot,radius,a))
                ticks.addLine(to:polar(pivot,radius-(i%5==0 ? 11 : 4),a))
            }
            g.stroke(ticks,with:.color(Ink.gold.opacity(0.64)),lineWidth:0.85)
            for j in 0...1 {
                var ridge = Path()
                ridge.move(to: CGPoint(x:0,y:h))
                for i in 0...140 {
                    let x = Double(i)/140
                    let y = 0.93 + 0.052*Double(j) - 0.04*sin(18*x+Double(j)) - 0.035*random() - 0.085*abs(2*x-1)
                    ridge.addLine(to:CGPoint(x:x*w,y:y*h))
                }
                ridge.addLine(to:CGPoint(x:w,y:h))
                ridge.closeSubpath()
                g.fill(ridge,with:.color(j==0 ? Ink.blue : Ink.deep))
            }
        }.accessibilityHidden(true)
    }
}

struct Telescope: View, Animatable {
    var pitch: Double = 0
    var animatableData: Double {
        get { pitch }
        set { pitch = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let s = min(size.width,size.height)/108
            guard s > 0 else { return }
            g.translateBy(x:(size.width-s*100)/2,y:(size.height-s*100)/2)
            g.scaleBy(x:s,y:s)
            let fine = s > 0.44
            let brass = [Ink.copper,Ink.pale,Ink.gold,Ink.copper,Ink.gold]
            let enamel = [Ink.deep,Ink.ice,Ink.blue,Ink.deep,Ink.mist]
            func tube(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ colors:[Color]) {
                let path = Path(roundedRect:CGRect(x:x,y:y-h/2,width:w,height:h), cornerRadius:1.4)
                g.stroke(path,with:.color(Ink.deep),lineWidth:fine ? 1.8 : 2.4)
                g.fill(path,with:.linearGradient(Gradient(colors: colors),startPoint:CGPoint(x:x,y:y-h/2),endPoint:CGPoint(x:x,y:y+h/2)))
            }
            for angle in [60.0,94,121] {
                g.drawLayer { layer in
                    layer.translateBy(x:46,y:45)
                    layer.rotate(by:.degrees(angle))
                    let length:Double = angle == 94 ? 51 : 56
                    let width:Double = fine ? 6 : 8
                    let leg = Path(roundedRect:CGRect(x:0,y: -width/2,width:length,height:width),cornerRadius:1)
                    layer.stroke(leg,with:.color(Ink.deep),lineWidth:2.2)
                    layer.fill(leg,with:.linearGradient(Gradient(colors:brass), startPoint:CGPoint(x:0,y: -width/2),endPoint:CGPoint(x:0,y:width/2)))
                    if fine {
                        layer.fill(Path(CGRect(x:length-12,y: -width/2,width:4,height:width)),with:.color(Ink.blue))
                    }
                }
            }
            // Hold the azimuth mount still and pitch only the optical tube.
            g.translateBy(x:46,y:45)
            g.rotate(by:.degrees(-29 + pitch))
            g.translateBy(x:5,y:-9)
            tube(-44,0,19,9,brass)
            tube(-46,0,6,15,brass)
            tube(-30,0,36,15,fine ? enamel : brass)
            tube(-30,0,5,18,brass)
            tube(-12,0,52,22,brass)
            tube(-12,0,5,24,enamel)
            if fine {
                tube(26,0,3,23,enamel)
                tube(33,0,3,23,enamel)
                tube(-4,-14,4,8,brass)
                tube(11,-14,4,8,brass)
                tube(-11,-19,31,5,brass)
            }
            tube(38,0,10,29,brass)
            let lens = Path(ellipseIn:CGRect(x:44,y:-13,width:8,height:26))
            g.fill(lens,with:.linearGradient(Gradient(colors:[.white,Ink.ice,Ink.blue]),startPoint:CGPoint(x:46,y:-13),endPoint:CGPoint(x:50,y:13)))
            g.stroke(lens,with:.color(Ink.gold),lineWidth:2)
            let joint = CGPoint(x:-5,y:9)
            g.fill(disk(joint,8),with:.color(Ink.deep))
            g.fill(disk(joint,6),with:.color(Ink.gold))
            g.fill(disk(joint,2.8),with:.color(Ink.copper))
        }.accessibilityHidden(true)
    }
}

// SwiftUI interpolates elapsed time. The burst peaks a third of the way through.
struct FlareFrame {
    let phase: Double
    var burst: Double {
        let x = min(1, max(0, phase <= 1/3 ? phase * 3 : (1 - phase) * 1.5))
        return x * x * (3 - 2 * x)
    }
    var rayScale: Double {
        phase <= 1/3 ? 0.32 + 1.28 * burst : 0.8 + 0.8 * burst
    }
    var coreScale: Double { 0.16 + 0.27 * burst }
    var ringScale: Double { 0.20 + 1.50 * (1 - pow(1 - phase, 3)) }
    var ringOpacity: Double { min(1,phase * 7) * min(1,(1 - phase) * 1.8) }
}

struct StarLight: View, Animatable {
    let radius: CGFloat
    let matched: Bool
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    var body: some View {
        let f = FlareFrame(phase: min(1,max(0,phase)))
        let tone = matched ? Ink.gold : Ink.ice
        let core = max(1, radius * f.coreScale)
        ZStack {
            Circle().fill(RadialGradient(colors:[tone.opacity(0.94),tone.opacity(0.32),.clear],
                                         center:.center,startRadius:0,endRadius:radius))
                .scaleEffect(matched ? 1 + 0.68 * f.burst : 0.4)
            Rays().fill(LinearGradient(colors:[tone,.white,tone],startPoint:.top,endPoint:.bottom))
                .scaleEffect(f.rayScale).rotationEffect(.degrees(45 * phase))
            Circle().fill(matched ? Ink.pale : Ink.deep)
                .overlay(Circle().fill(Color.white.opacity(f.burst)))
                .overlay(Circle().stroke(matched ? .white : Ink.ice,lineWidth:radius > 10 ? 1.6 : 0.85))
                .frame(width:core*2,height:core*2)
            if f.ringOpacity > 0 {
                Circle().stroke(Color.white.opacity(f.ringOpacity),lineWidth:radius > 10 ? 1.8 : 1)
                    .frame(width:radius*2*f.ringScale,height:radius*2*f.ringScale)
            }
        }.frame(width:radius*2,height:radius*2)
    }
}

struct Star: View {
    let matched: Bool
    let radius: CGFloat
    let selected: Bool
    let rising: Bool
    let previewPhase: Double?
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var phase: Double

    init(matched: Bool, radius: CGFloat, selected: Bool = false, rising: Bool = false, previewPhase: Double? = nil) {
        self.matched = matched
        self.radius = radius
        self.selected = selected
        self.rising = rising
        self.previewPhase = previewPhase
        _phase = State(initialValue: matched && !rising ? 1 : 0)
    }

    private func illuminate() {
        withAnimation(reduced ? nil : .linear(duration:0.6)) { phase = 1 }
    }

    var body: some View {
        ZStack {
            if selected {
                Circle().stroke(Ink.gold,style:StrokeStyle(lineWidth:1.2,dash:[5,4]))
                Circle().stroke(Ink.gold.opacity(0.5),lineWidth:0.7).padding(-3)
            }
            StarLight(radius:radius,matched:matched,phase:previewPhase ?? (reduced ? (matched ? 1 : 0) : phase))
        }.frame(width:radius*2,height:radius*2)
        .onAppear { if matched && rising && phase == 0 { illuminate() } }
        .onChange(of:matched) { _, new in
            if new { illuminate() } else { phase = 0 }
        }
    }
}

struct Rays: Shape {
    func path(in rect:CGRect) -> Path {
        let p = CGPoint(x:rect.midX,y:rect.midY)
        let r = min(rect.width,rect.height)/2
        var path = Path()
        for i in 0..<16 {
            let length = i%4==0 ? r : i%2==0 ? r*0.65 : r*0.23
            let tip = polar(p,length,Double(i)*22.5)
            if i==0 { path.move(to:tip) } else { path.addLine(to:tip) }
        }
        path.closeSubpath()
        return path
    }
}

struct Sweep: View {
    let tick: Int
    @State private var forward = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        SweepArc(progress: forward ? 1 : 0)
            .onChange(of: tick) { _,_ in
                if !reduced { withAnimation(.easeInOut(duration:0.7)) { forward.toggle() } }
            }.allowsHitTesting(false)
    }
}

struct SweepArc: View, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,size in
            guard progress > 0, progress < 1 else { return }
            let p = CGPoint(x:size.width/2,y:size.height)
            let angle = -145 + 110*progress
            let end = polar(p,max(size.width,size.height)*1.5,angle)
            var line = Path()
            line.move(to:p)
            line.addLine(to:end)
            g.opacity = min(1, min(progress,1-progress)*8)
            g.stroke(line,with:.color(Ink.ice.opacity(0.14)),lineWidth:size.height*0.12)
            g.stroke(line,with:.color(Ink.pale.opacity(0.85)),lineWidth:1.5)
        }
    }
}
