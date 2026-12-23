import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
    static let milk = Color(0xfff3d9)
    static let toast = Color(0xffc469)
    static let dim = Color(0xd3bcae)
    static let ember = Color(0xff9275)
    static let mintLeaf = Color(0x91dfc4)
    static let pan = Color(0x211922)
}
extension Heat {
    var tint:Color {
        switch self {
        case .late: return .ember
        case .hot,.warm: return .toast
        case .finished,.cool: return .mintLeaf
        case .idle: return .dim
        }
    }
}

private func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
private extension Path {
    mutating func begin(_ x:CGFloat,_ y:CGFloat) { move(to:point(x,y)) }
    mutating func curve(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ c:CGFloat,_ d:CGFloat) {
        addCurve(to:point(x,y),control1:point(a,b),control2:point(c,d))
    }
}
private extension GraphicsContext {
    func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
        fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
    }
    func line(_ path:Path,_ color:Color,_ width:CGFloat) {
        stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func shade(_ path:Path,_ colors:[Int],_ from:CGPoint,_ to:CGPoint) {
        fill(path,with:.linearGradient(Gradient(colors:colors.map { Color($0) }),startPoint:from,endPoint:to))
    }
}

// Local drawing space is 120 x 112. The two hands have separate back and front
// layers so the potato can clear the thumbs and fall back behind the fingers.
private enum Paint {
    static func glove(_ input:GraphicsContext, mirrored:Bool, front:Bool, lift:CGFloat) {
        var g = input
        if mirrored { g.translateBy(x:120,y:0); g.scaleBy(x:-1,y:1) }
        g.translateBy(x:0,y:-lift)
        let ink = Color(0x401f27)
        var p = Path()
        if !front {
            p.begin(8,95)
            p.curve(9,75,5,90,3,80)
            p.curve(17,62,9,67,12,61)
            p.curve(27,78,25,60,24,68)
            p.curve(51,91,34,81,44,84)
            p.curve(27,102,51,102,37,104)
            p.closeSubpath()
            g.shade(p,[0xffedd0,0xcd8871],point(13,70),point(28,96))
            g.line(p,ink,2.2)
            return
        }
        p.begin(15,96)
        p.curve(6,73,9,90,3,79)
        p.curve(20,78,10,66,16,74)
        p.curve(36,85,25,82,30,83)
        p.curve(51,88,45,85,49,84)
        p.curve(47,96,55,91,52,95)
        p.curve(37,101,46,100,41,102)
        p.curve(15,96,30,104,20,101)
        p.closeSubpath()
        g.shade(p,[0xfffff6,0xffedce,0xda947c],point(25,78),point(20,103))
        g.line(p,ink,2)
        var thumb = Path()
        thumb.begin(15,84)
        thumb.curve(23,78,12,79,17,75)
        thumb.curve(38,86,29,81,36,81)
        thumb.curve(31,91,40,91,35,92)
        thumb.curve(19,87,26,89,24,87)
        g.shade(thumb,[0xffffff,0xffddb9],point(23,79),point(23,90))
        g.line(thumb,Color(0x9b5448),1.6)
        var fold = Path()
        fold.begin(33,96); fold.curve(47,96,38,97,43,97)
        g.line(fold,Color(0xc17e6d),1.6)
        var cuff = g
        cuff.translateBy(x:20,y:99)
        cuff.rotate(by:.degrees(33))
        let edge = Path(roundedRect:CGRect(x:-13,y:-5,width:26,height:11),cornerRadius:4)
        cuff.shade(edge,[0x93eed4,0x409c98,0x1c5266],point(-7,-5),point(5,6))
        cuff.line(edge,ink,2)
        for x in [-7,0,7] {
            var seam = Path()
            seam.begin(CGFloat(x),-2); seam.addLine(to:point(CGFloat(x),3))
            cuff.line(seam,.white.opacity(0.36),1.6)
        }
    }

    static func spud(_ g:GraphicsContext, heat:Heat, small:Bool) {
        let worried = heat == .late || heat == .hot
        let ink = Color(0x431e21)
        let palette:[Int]
        switch heat {
        case .late: palette = [0xffdd79,0xff8b33,0xef4124,0x902337]
        case .hot: palette = [0xffed96,0xffb136,0xf66925,0xb43b20]
        case .warm: palette = [0xffef9e,0xffc95e,0xe78527,0x934423]
        default: palette = [0xffecad,0xeebb6e,0xc67a38,0x864128]
        }
        var body = Path()
        body.begin(15,66)
        body.curve(35,39,14,53,23,45)
        body.curve(73,27,48,32,54,24)
        body.curve(100,44,88,28,95,33)
        body.curve(104,68,102,52,108,54)
        body.curve(79,88,100,81,93,85)
        body.curve(41,91,64,92,54,95)
        body.curve(15,66,24,90,14,79)
        body.closeSubpath()
        g.fill(body,with:.radialGradient(Gradient(colors:palette.map { Color($0) }),center:point(46,35),startRadius:0,endRadius:65))
        g.line(body,ink,small ? 3 : 2)
        var shine = Path()
        shine.begin(27,51); shine.curve(41,41,31,46,37,43)
        shine.begin(52,35); shine.curve(78,32,60,30,70,30)
        g.line(shine,Color(0xfffcc0).opacity(0.69),3.3)
        let eyes:[(CGFloat,CGFloat,CGFloat)] = [(32,55,3.5),(24,64,2),(38,51,1.5),(66,38,3),(76,37,1.6),(92,55,4),(86,48,1.7),(94,67,2.2),(72,81,3.1),(49,82,2.2),(56,85,1.4),(36,74,2.1),(28,72,1.4)]
        for (x,y,r) in eyes where !small || r >= 3 {
            g.oval(x-r,y-r*0.54+1.3,r*2,r*1.5,.milk.opacity(0.55))
            g.oval(x-r,y-r*0.54,r*2,r*1.45,Color(0x9e401a).opacity(0.68))
            g.oval(x-r*0.7,y-r*0.44,r*1.2,r*0.79,ink.opacity(0.58))
        }
        for x:CGFloat in [47,75] {
            g.oval(x+(x<55 ? -12 : 2),65,11,6,Color(0xff5f49).opacity(0.68))
            if heat == .finished || heat == .idle {
                var lid = Path()
                lid.begin(x-5,60); lid.curve(x+5,60,x-3,65,x+3,65)
                g.line(lid,ink,3)
            } else {
                let r:CGFloat = small ? 5 : 3.8
                g.oval(x-r,55,2*r,10,ink)
                g.oval(x-2.2,56.4,3,3,.milk)
                if heat == .late {
                    var brow = Path()
                    let side:CGFloat = x < 55 ? 1 : -1
                    brow.begin(x-side*5,51); brow.curve(x+side*4,47,x,51,x+2*side,49)
                    g.line(brow,ink,2.8)
                }
            }
        }
        if worried {
            g.oval(56,65,10,10,ink)
            g.oval(58,70,6,4,Color(0xff9281))
        } else {
            var smile = Path()
            smile.begin(55,67); smile.curve(67,67,57,74,65,74)
            g.line(smile,ink,3)
        }
    }

    static func steam(_ g:GraphicsContext,phase:CGFloat, small:Bool) {
        for i in 0..<3 {
            let offset = CGFloat(i)*0.58 + phase*2*CGFloat.pi
            let x = 38 + CGFloat(i)*23
            let y:CGFloat = [31,22,22][i]
            let amplitude:CGFloat = 7*sin(offset)
            var wisp = Path()
            let length:CGFloat = (i == 0 ? 15 : 12)+5*cos(offset)
            wisp.begin(x,y)
            wisp.curve(x+amplitude,y-length,x-11+amplitude,y-length*0.38,x+10+amplitude,y-length*0.65)
            g.line(wisp,Color(0xff8a45).opacity(0.35),small ? 10 : 7)
            g.line(wisp,.milk,small ? 6 : 4.2)
        }
    }
}

struct Held: View, Animatable {
    var heat: Heat
    var curl: CGFloat = 0
    var animatableData: CGFloat {
        get { curl }
        set { curl = newValue }
    }
    var body: some View {
        Canvas { g,size in
            if size.height < 22 {
                // At 1x keep the bean-shaped outline, pits, palms and rising steam.
                let w = min(size.width,size.height*1.52)
                let h = min(size.height-1.5,w*0.98)
                g.translateBy(x:(size.width-w)/2,y:(size.height-h)/2+0.6)
                g.scaleBy(x:w/24,y:h/15)
                var p = Path()
                p.begin(3,9)
                p.curve(11,4,3,6,7,4)
                p.curve(21,8,18,2,21,5)
                p.curve(11,13,22,12,16,13)
                p.curve(3,9,6,13,3,12)
                let colors = heat == .late ? [0xffe094,0xf96823,0xb52a16] : [0xffedb5,0xffbb51,0xaf551c]
                g.shade(p,colors,point(9,4),point(12,13))
                for x:CGFloat in [9,15] { g.oval(x-1,7,2,2.5,Color(0x51202a)) }
                g.oval(11,10,2,1.5,Color(0x703321))
                g.oval(17,5,2,1.5,Color(0x983e22))
                g.oval(5,7,1.5,1,Color(0x983e22))
                for right in [false,true] {
                    var palm = g
                    if right { palm.translateBy(x:24,y:0); palm.scaleBy(x:-1,y:1) }
                    var fingers = Path()
                    fingers.begin(2,9); fingers.curve(7,12,3,11,5,12)
                    palm.line(fingers,.milk,2.5)
                }
                if heat == .late {
                    for x:CGFloat in [8,16] {
                        var steam = Path()
                        steam.begin(x,3.25)
                        steam.curve(x+2*sin(curl*2*CGFloat.pi),1,x-4,2.5,x+3,1.75)
                        g.line(steam,.milk,1.8)
                    }
                }
                return
            }
            let s = min(size.width/120,size.height/112)
            g.translateBy(x:(size.width-120*s)/2,y:(size.height-112*s)/2)
            g.scaleBy(x:s,y:s)
            if heat == .late { Paint.steam(g,phase:curl,small:s<0.5) }
            for right in [false,true] { Paint.glove(g,mirrored:right,front:false,lift:0) }
            Paint.spud(g,heat:heat,small:s<0.42)
            for right in [false,true] { Paint.glove(g,mirrored:right,front:true,lift:0) }
        }
        .accessibilityHidden(true)
    }
}

struct ThrowPath {
    var span:CGFloat
    var rise:CGFloat
    func position(_ t:CGFloat) -> CGPoint {
        point((t-0.5)*span,-4*rise*t*(1-t))
    }
}

// Both canvases interpolate the same clock, in seconds. Stop the arc and
// rotation at contact, then compress, recoil slightly and settle in the palms.
struct CatchPose {
    static let flight: CGFloat = 0.70
    static let peak: CGFloat = 0.77
    static let duration: CGFloat = 0.95
    let travel: CGFloat
    let compression: CGFloat
    var width: CGFloat { 1 + 0.20 * compression }
    var height: CGFloat { 1 - 0.25 * compression }
    var dip: CGFloat { 5 * compression }
    var centerDrop: CGFloat { dip + (92 - 59) * (1 - height) }

    init(seconds: CGFloat) {
        travel = min(1,max(0,seconds / Self.flight))
        func ease(_ from: CGFloat, _ to: CGFloat) -> CGFloat {
            let u = (seconds - from) / (to - from)
            return u * u * (3 - 2 * u)
        }
        if seconds <= Self.flight || seconds >= Self.duration {
            compression = 0
        } else if seconds <= Self.peak {
            compression = ease(Self.flight,Self.peak)
        } else if seconds < 0.87 {
            compression = 1 - 1.16 * ease(Self.peak,0.87)
        } else {
            compression = -0.16 * (1 - ease(0.87,Self.duration))
        }
    }
}

struct ThrowFrame: View, Animatable {
    var heat: Heat
    var seconds: CGFloat
    var animatableData: CGFloat {
        get { seconds }
        set { seconds = newValue }
    }
    var body:some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            let pose = CatchPose(seconds:seconds)
            let t = pose.travel
            let s = min(1.05,w/254,h/180)
            let path = ThrowPath(span:min(240,w-120*s),rise:min(56,h-118*s))
            let pos = path.position(t)
            // Reserve six units below the cuffs for the receiving hands.
            let base = h-59*s
            func hands(_ front:Bool) {
                for side:CGFloat in [-1,1] {
                    var palm = g
                    palm.translateBy(x:w/2+side*path.span/2-60*s,y:base-59*s)
                    palm.scaleBy(x:s,y:s)
                    let f = side < 0 ? t : 1-t
                    let lift = sin(min(1,f*4)*CGFloat.pi)*10 - (side > 0 ? pose.dip : 0)
                    for right in [false,true] { Paint.glove(palm,mirrored:right,front:front,lift:lift) }
                }
            }
            hands(false)
            var moving = g
            moving.translateBy(x:w/2+pos.x,y:base+pos.y+s*pose.centerDrop)
            moving.rotate(by:.degrees(360*t-80*t*(1-t)))
            moving.scaleBy(x:s*pose.width,y:s*pose.height)
            moving.translateBy(x:-60,y:-59)
            Paint.spud(moving,heat:heat,small:s<0.5)
            hands(true)
        }
    }
}

struct Toss: View {
    let heat: Heat
    var preview: String?
    @State private var seconds:CGFloat = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let still = preview == "Catch" ? CatchPose.peak : CatchPose.flight * 0.48
        ThrowFrame(heat:heat,seconds:reduce ? CatchPose.duration : preview == nil ? seconds : still)
            .onAppear {
                if !reduce && preview == nil {
                    withAnimation(.linear(duration:CatchPose.duration)) { seconds = CatchPose.duration }
                }
            }
    }
}

struct Portrait: View {
    var heat:Heat
    var active = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var curl:CGFloat = 0
    var body:some View {
        ZStack {
            if heat == .late || heat == .hot {
                GeometryReader { geo in
                    Rectangle().fill(RadialGradient(colors:[heat.tint.opacity(0.4),.clear],center:.center,startRadius:0,endRadius:min(geo.size.width,geo.size.height)*0.5))
                }
            }
            Held(heat:heat,curl:curl)
        }
        .onAppear { breathe() }
        .onChange(of:heat) { _,_ in breathe() }
        .onChange(of:active) { _,_ in breathe() }
    }
    func breathe() {
        if active && !reduce && heat == .late {
            withAnimation(.easeInOut(duration:1.8)) { curl += 1 }
        }
    }
}
