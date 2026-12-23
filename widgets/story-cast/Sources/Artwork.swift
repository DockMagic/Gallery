import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = Color(0x252324)
    static let paper = Color(0xffefcb)
    static let rust = Color(0x95352b)
    static let brass = Color(0xf4cc82)
    static let greenInk = Color(0x153b38)
}
extension Font {
    static func book(_ size: CGFloat) -> Font { .custom("Georgia-Bold", size: size) }
    static func script(_ size: CGFloat) -> Font { .custom("Noteworthy-Bold", size: size) }
    static func type(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .monospaced) }
}
extension ThreadLink {
    // Custom labels follow the editor's From → To order.
    var directional: Bool {
        !["friend", "rival", "married"].contains(label.clean.lowercased())
    }
    var color: Color {
        switch label.lowercased() {
        case "married": Color(0xff5451)
        case "parent of", "parent": Color(0xffba3e)
        case "friend": Color(0x50dcce)
        case "rival": Color(0xe397ff)
        default: Color(0x85bcff)
        }
    }
}
struct Grain: View {
    var body: some View {
        Canvas { ctx, size in
            var seed: UInt64 = 934
            func random() -> CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat(seed & 65535) / 65536
            }
            for tint in [Color.white, .black] {
                var dust = Path()
                for _ in 0..<Int(size.width*size.height / 45) {
                    dust.addRect(CGRect(x: random()*size.width, y: random()*size.height, width: random()*2+0.6, height: 0.8))
                }
                ctx.fill(dust, with: .color(tint.opacity(0.105)))
            }
        }.allowsHitTesting(false)
    }
}
struct Wall: View {
    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(0x41615a), Color(0x214341), Color(0x0d2425)],
                           center: UnitPoint(x: 0.46, y: 0.32), startRadius: 0, endRadius: 470)
            Canvas { ctx, size in
                var hatch = Path()
                for x in stride(from: 0, to: size.width, by: 3) {
                    hatch.move(to: CGPoint(x:x,y:0))
                    hatch.addLine(to: CGPoint(x:x,y:size.height))
                }
                ctx.stroke(hatch, with:.color(.black.opacity(0.09)), lineWidth:1)
            }
            Grain()
        }
    }
}
struct Stock: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(0xfff6df), Color(0xf6e4bf), Color(0xeacb97)], startPoint:.topLeading,endPoint:.bottomTrailing)
            Grain()
            Rectangle().strokeBorder(Color.white.opacity(0.54), lineWidth:1)
        }.background(Color(0xb58a56).offset(y:1.5))
    }
}

// The silhouette is in a 100-point printing block. The small cut omits fine tailoring.
struct Cameo: View {
    let face: Int
    var body: some View {
        Canvas { ctx, size in
            let f = (0...5).contains(face) ? face : 0
            let tint = [0xd4a879,0x9bb7b2,0xc99382,0xc8b382,0xb3a9b6,0x8eafa3][f]
            let small = size.width < 35
            ctx.scaleBy(x:size.width/100, y:size.height/100)
            let box = CGRect(x:0,y:0,width:100,height:100)
            ctx.fill(Path(box), with:.linearGradient(Gradient(colors:[Color(tint),.paper]), startPoint:.zero, endPoint:CGPoint(x:92,y:112)))
            if !small {
                for y in stride(from: 1, to: 100, by: 3) {
                    ctx.fill(Path(CGRect(x:0,y:y,width:100,height:1)), with:.color(.ink.opacity(0.055)))
                }
                let oval = Path(ellipseIn: CGRect(x:11,y:4,width:78,height:94))
                ctx.fill(oval,with:.color(.paper.opacity(0.43)))
                ctx.stroke(oval,with:.color(.paper.opacity(0.7)),lineWidth:2)
            }
            ctx.clip(to:Path(box))
            if f == 1 || f == 3 || f == 5 { ctx.translateBy(x:100,y:0); ctx.scaleBy(x:-1,y:1) }
            let black = Color(0x202025)
            func dot(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
            }
            func polygon(_ points:[CGPoint],_ color:Color) {
                var p = Path()
                p.addLines(points)
                p.closeSubpath()
                ctx.fill(p,with:.color(color))
            }
            var p = Path()
            func line(_ x:CGFloat,_ y:CGFloat) { p.addLine(to:CGPoint(x:x,y:y)) }
            func curve(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ c:CGFloat,_ d:CGFloat) {
                p.addCurve(to:CGPoint(x:x,y:y),control1:CGPoint(x:a,y:b),control2:CGPoint(x:c,y:d))
            }
            p.move(to:CGPoint(x:7,y:102))
            curve(39,65,12,79,37,88)
            curve(25,36,40,55,24,57)
            curve(73,32,26,6,69,4)
            line(74,38); line(72,41); line(81,52); line(74,54)
            line(75,58); line(71,60); line(74,62); line(72,64)
            curve(58,70,73,72,71,72)
            curve(91,102,55,84,85,76)
            p.closeSubpath()
            ctx.fill(p,with:.color(black))
            switch f {
            case 0:
                dot(11,26,25,26,black); dot(23,13,35,29,black); dot(33,9,33,22,black)
                dot(16,42,13,15,black)
            case 1:
                dot(24,10,48,24,black); dot(43,7,34,19,black)
                polygon([.init(x:46,y:42),.init(x:69,y:58),.init(x:76,y:57),.init(x:73,y:81),.init(x:52,y:72)],black)
            case 2:
                dot(21,9,48,58,black); dot(43,9,32,22,black)
                polygon([.init(x:22,y:35),.init(x:15,y:73),.init(x:51,y:68),.init(x:50,y:22)],black)
            case 3:
                dot(22,16,28,38,black); dot(38,14,34,15,black)
                dot(64,54,16,5,black)
            case 4:
                for i in 0..<10 {
                    let a = Double(i)*0.36
                    dot(37+25*cos(a+2.6),30+24*sin(a+2.6),23,22,black)
                }
            default:
                dot(24,24,46,23,black)
                dot(16,13,57,27,black); dot(39,6,34,21,black)
                dot(56,15,23,14,black)
            }
            if !small {
                let rim = Color(tint)
                if f == 1 || f == 3 || f == 5 {
                    polygon([.init(x:57,y:75),.init(x:44,y:67),.init(x:67,y:101)],rim)
                    polygon([.init(x:34,y:73),.init(x:55,y:100),.init(x:39,y:88),.init(x:42,y:86),.init(x:29,y:83)],Color(0x474245))
                    if f == 3 {
                        ctx.stroke(Path(ellipseIn:CGRect(x:65,y:36,width:13,height:13)),with:.color(rim),lineWidth:2)
                        ctx.fill(Path(CGRect(x:48,y:39,width:18,height:1.7)),with:.color(rim))
                    }
                } else {
                    dot(46,52,4,5,rim)
                    for i in 0..<9 { dot(36+CGFloat(i)*3,74+sin(Double(i)*0.34)*7,2.3,2.4,rim) }
                    if f == 0 { dot(30,24,4,4,rim); dot(32,20,3,3,rim) }
                }
            }
        }
    }
}

struct Tack: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            Circle().fill(RadialGradient(colors:[Color(0xffe59e),Color(0xff6542),Color(0xb32316),Color(0x540e09)],center:.init(x:0.32,y:0.24),startRadius:0,endRadius:s*0.78))
                .overlay(Circle().strokeBorder(.black.opacity(0.38),lineWidth:0.75))
                .background(Circle().fill(Color(0x68180e)).offset(y:s*0.14))
                .shadow(color:.black.opacity(0.55),radius:s*0.11,x:s*0.1,y:s*0.2)
        }
    }
}
struct Portrait: View {
    let person: Person
    var compact = false
    var lift: CGFloat = 0
    var selected = false
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let pad = compact ? max(1,w*0.085) : 7
            let pin = compact ? max(4,w*0.19) : 15
            ZStack(alignment:.top) {
                Stock().shadow(color:.black.opacity(0.55),radius:compact ? 1 : 4,x:compact ? 1 : 3,y:compact ? 1 : 6)
                VStack(spacing:0) {
                    Cameo(face:person.face)
                        .overlay(Rectangle().strokeBorder(Color.ink.opacity(0.4),lineWidth:compact ? 0.6 : 1))
                        .frame(width:w-2*pad,height:h-pad-(compact ? pad*1.5 : 34))
                    if !compact {
                        Text(person.name).font(.script(16)).foregroundStyle(Color.ink)
                            .lineLimit(1).minimumScaleFactor(0.75).frame(width:w-8,height:32)
                    }
                }.padding(.top,pad)
                if selected { Rectangle().strokeBorder(Color.brass,lineWidth:3) }
                Tack().frame(width:pin,height:pin)
                    .scaleEffect(1+0.55*lift)
                    .offset(x:lift*pin*(compact ? -0.62 : 0.42),y: -pin*0.35+lift*(compact ? min(9,pin*1.15) : -12))
            }.frame(width:w,height:h)
        }
    }
}
struct Yarn: Shape {
    var a: CGPoint
    var b: CGPoint
    var progress: CGFloat
    var sag: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, sag) }
        set { progress = newValue.first; sag = newValue.second }
    }
    var tip: CGPoint {
        CGPoint(x:a.x+(b.x-a.x)*progress, y:a.y+(b.y-a.y)*progress)
    }
    var control: CGPoint {
        // A quadratic's midpoint moves half as far as its control point.
        // Near vertical, bend sideways too so the slack stays visible.
        let dx = b.x-a.x, dy = b.y-a.y
        let vertical = max(0, 1 - abs(dx)/max(0.01,abs(dy)))
        let sideways = (dx*dy > 0 ? -1.0 : 1.0) * vertical
        let pull = 2*sag*progress
        return CGPoint(x:(a.x+tip.x)/2 + sideways*pull, y:(a.y+tip.y)/2 + pull)
    }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to:a)
        p.addQuadCurve(to:tip,control:control)
        return p
    }
}
struct Cord: View {
    let a: CGPoint
    let b: CGPoint
    let color: Color
    var clearance: CGSize = .zero
    var progress: CGFloat = 1
    var sag: CGFloat = 0
    var thin = false
    var body: some View {
        let dx = b.x-a.x, dy = b.y-a.y
        let t = min(0.44, clearance.width/max(0.01,abs(dx)), clearance.height/max(0.01,abs(dy)))
        let yarn = Yarn(a:CGPoint(x:a.x+dx*t,y:a.y+dy*t),b:CGPoint(x:b.x-dx*t,y:b.y-dy*t),progress:progress,sag:sag)
        ZStack {
            yarn.stroke(.black.opacity(0.58),lineWidth:thin ? 2.8 : 5).offset(y:thin ? 1 : 2)
            yarn.stroke(color,lineWidth:thin ? 2.4 : 4)
            yarn.stroke(.white.opacity(0.55),style:StrokeStyle(lineWidth:thin ? 0.8 : 1.3,dash:[2,2])).offset(y:-0.6)
        }.allowsHitTesting(false)
    }
}

// A change in identity restarts the short pull, then seats the pin.
struct Seating<Content: View>: View {
    let event: UUID?
    let enabled: Bool
    @ViewBuilder var draw: (CGFloat, CGFloat, CGFloat, Bool) -> Content
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var amount: CGFloat = 1
    @State private var slack: CGFloat = 0
    @State private var lift: CGFloat = 0
    @State private var drawing = false
    var body: some View {
        draw(reduce ? 1 : amount, reduce ? 0 : slack, reduce ? 0 : lift, drawing && !reduce)
            .task(id:event) {
                guard event != nil, enabled, !reduce else { amount = 1; slack = 0; lift = 0; drawing = false; return }
                drawing = true
                amount = 0
                slack = 1
                lift = 1
                try? await Task.sleep(for:.milliseconds(35))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration:0.36)) { amount = 1 }
                try? await Task.sleep(for:.milliseconds(375))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(duration:0.36,bounce:0.32)) { lift = 0 }
                withAnimation(.easeIn(duration:0.115)) { slack = -0.2 }
                try? await Task.sleep(for:.milliseconds(115))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(duration:0.22,bounce:0.35)) { slack = 0 }
                try? await Task.sleep(for:.milliseconds(210))
                if !Task.isCancelled { drawing = false }
            }
    }
}
