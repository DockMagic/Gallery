import SwiftUI
import DockMagicKit

extension Color {
    init(_ hex: Int) {
        self.init(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
    }
    static let ink = Color(0x282129)
    static let faded = Color(0x685449)
    static let ivory = Color(0xfff3cf)
    static let rust = Color(0xa32d22)
    static let sea = Color(0x145853)
    static let gold = Color(0xffd474)
}

struct Cork: View {
    var radius: CGFloat = 12
    var frame: CGFloat = 4
    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(LinearGradient(colors: [Color(0x6a341c), Color(0xd29258), Color(0x623016)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Canvas { g, s in
                    let rect = CGRect(origin: .zero, size: s)
                    let path = Path(roundedRect: rect.insetBy(dx: frame, dy: frame), cornerRadius: max(1,radius-frame))
                    g.clip(to: path)
                    g.fill(path, with: .radialGradient(Gradient(colors: [Color(0xd99a5c),Color(0xa05c33),Color(0x753e24)]), center: CGPoint(x:s.width*0.42,y:s.height*0.38), startRadius: 0, endRadius: max(s.width,s.height)*0.82))
                    var seed: UInt64 = 41233
                    func next() -> CGFloat {
                        seed = seed &* 6364136223846793005 &+ 1
                        return CGFloat(seed >> 48)/65536
                    }
                    for color in [Color(0x512107).opacity(0.29), Color(0xffda94).opacity(0.31), Color(0x743914).opacity(0.28)] {
                        var grit = Path()
                        for _ in 0..<Int(s.width*s.height/18) {
                            let x = s.width*next(), y = s.height*next(), r = 0.4+1.7*next()
                            grit.move(to: .init(x:x-r,y:y))
                            grit.addLine(to: .init(x:x+r*0.35,y:y-r*0.58))
                            grit.addLine(to: .init(x:x+r,y:y+r*next()))
                            grit.addLine(to: .init(x:x-r*0.4,y:y+r*0.7))
                            grit.closeSubpath()
                        }
                        g.fill(grit, with:.color(color))
                    }
                    g.stroke(path, with:.color(.black.opacity(0.35)), lineWidth: frame)
                }
            }
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(Color(0xffe8aa).opacity(0.45), lineWidth: 1))
            .allowsHitTesting(false)
    }
}

struct Paper: View {
    var color: Color = .ivory
    var radius: CGFloat = 3
    var depth: CGFloat = 2
    var body: some View {
        RoundedRectangle(cornerRadius:radius)
            .fill(LinearGradient(colors:[Color.white.opacity(0.34),.clear,.brown.opacity(0.13)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .background(RoundedRectangle(cornerRadius: radius).fill(color))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.white.opacity(0.36), lineWidth:0.8))
            .background(RoundedRectangle(cornerRadius:radius).fill(Color(0x956340)).offset(y:depth*0.6))
            .shadow(color:Color(0x381203).opacity(0.58),radius:depth,x:depth*0.45,y:depth*1.45)
            .allowsHitTesting(false)
    }
}

struct Tack: View {
    var red = true
    var body: some View {
        GeometryReader { size in
        Circle().fill(RadialGradient(colors:red ? [Color(0xffb886),Color(0xfc4532),Color(0xb01613),Color(0x600a0b)] : [Color(0xfffbd3),Color(0xf9c157),Color(0xb26016),Color(0x6b3013)],center:UnitPoint(x:0.32,y:0.22), startRadius:0,endRadius:size.size.width*0.74))
            .overlay(Circle().strokeBorder(Color.black.opacity(0.25),lineWidth:0.7))
            .overlay(GeometryReader { geo in
                Circle().fill(.white.opacity(0.8)).frame(width:geo.size.width*0.27).offset(x:geo.size.width*0.22,y:geo.size.width*0.15)
            })
            .shadow(color:.black.opacity(0.6),radius:0.8,x:0.7,y:1.5)
        }
    }
}

struct Stamp: View {
    let stomach: Bool
    let amount: Double?
    var body: some View {
        Canvas { g,s in
            let unit = min(s.width,s.height)/60
            g.translateBy(x:(s.width-60*unit)/2,y:(s.height-60*unit)/2)
            g.scaleBy(x:unit,y:unit)
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ c:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(c))
            }
            func line(_ p:Path,_ c:Color,_ w:CGFloat) {
                g.stroke(p,with:.color(c),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
            }
            func stroke(_ pts:[CGPoint],_ c:Color,_ w:CGFloat) {
                var p = Path()
                p.addLines(pts)
                line(p,c,w)
            }
            if stomach {
                let outline = Color(0x802519)
                var p = Path()
                p.move(to: .init(x:18,y:6))
                p.addCurve(to:.init(x:26,y:31),control1:.init(x:18,y:21),control2:.init(x:27,y:20))
                p.addCurve(to:.init(x:6,y:50),control1:.init(x:24,y:40),control2:.init(x:6,y:31))
                p.addLine(to:.init(x:14,y:52))
                p.addCurve(to:.init(x:32,y:49),control1:.init(x:16,y:39),control2:.init(x:23,y:49))
                p.addCurve(to:.init(x:51,y:16),control1:.init(x:50,y:50),control2:.init(x:60,y:30))
                p.addCurve(to:.init(x:31,y:14),control1:.init(x:46,y:9),control2:.init(x:37,y:8))
                p.addQuadCurve(to:.init(x:26,y:5),control:.init(x:26,y:13))
                p.closeSubpath()
                g.fill(p,with:.linearGradient(Gradient(colors:[Color(0xffb08c),Color(0xef6245),Color(0xb82825)]),startPoint:.init(x:24,y:12),endPoint:.init(x:48,y:50)))
                line(p,outline,2.8)
                var shine = Path()
                shine.move(to:.init(x:35,y:17))
                shine.addQuadCurve(to:.init(x:48,y:24),control:.init(x:45,y:12))
                line(shine,.white.opacity(0.68),3)
                if let amount, amount > 0 {
                    let h = amount*12
                    stroke([.init(x:42,y:28-h*0.6),.init(x:34,y:32),.init(x:42,y:32),.init(x:34,y:34+h*0.7)],.ivory,3.5)
                }
            } else {
                oval(10,12,41,41,Color(0xa4734f))
                oval(10,9,41,41,.sea)
                oval(12,11,37,37,Color(0xfffcdf))
                oval(16,15,29,29,Color(0x74aaa3))
                oval(17,17,27,27,Color(0xc3e3d5))
                if let amount {
                    var arc = Path()
                    arc.move(to:.init(x:30.5,y:30.5))
                    arc.addArc(center:.init(x:30.5,y:30.5),radius:13.5,startAngle:.degrees(-90),endAngle:.degrees(360*amount-90),clockwise:false)
                    arc.closeSubpath()
                    g.fill(arc,with:.color(.sea))
                }
                for x in [2.5,5.5,8.5] as [CGFloat] {
                    stroke([.init(x:x,y:12),.init(x:x,y:22),.init(x:5.5,y:25)],.sea,2.1)
                }
                stroke([.init(x:5.5,y:24),.init(x:5.5,y:48)],.sea,3.5)
                stroke([.init(x:56,y:48),.init(x:56,y:13),.init(x:53,y:29),.init(x:56,y:29)],.sea,3.5)
            }
        }
    }
}

struct Evidence: View {
    let amount: Double?
    let linked: Bool
    var captions: [String] = []
    let surface: ThreadSurface
    var count = 0
    var hits = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let big = captions.count == 2
            let cw = big ? w*0.37 : min(w*0.39,h*0.94)
            let ch = big ? h-18 : min(h*0.8,cw*1.10)
            let left = cw*0.61, right = w-left
            let pin = big ? 14 : min(9,max(4,ch*0.24))
            let y = h/2-ch*0.33
            let a = left+cw*0.31, b = right-cw*0.31
            let string = Path { p in
                p.move(to: CGPoint(x:a,y:y))
                p.addQuadCurve(to:.init(x:b,y:y+ch*0.04), control:.init(x:w*0.51,y:y+ch*0.92))
            }
            let thickness: CGFloat = big ? 4.2 : max(2.1,min(3.5,ch*0.1))
            ForEach(0..<2,id:\.self) { i in
                VStack(spacing:0) {
                    Stamp(stomach:i==1,amount:i==1 && !linked ? nil:amount)
                        .padding(.top,big ? 5 : ch*0.13)
                        .padding(.horizontal,big ? 0 : cw*0.08)
                    if big {
                        BoardName(name:captions[i],size:17).padding(.horizontal,8).padding(.bottom,8)
                            .foregroundStyle(i==0 ? Color.sea : Color.rust)
                    }
                }
                .frame(width:cw,height:ch)
                .background(Paper(color:i==0 ? Color(0xfff4cf) : Color(0xffdfb8),radius:big ? 3:1,depth:big ? 2.3:0.8))
                .rotationEffect(.degrees(i==0 ? -4:4))
                .position(x:i==0 ? left:right,y:h/2)
            }
            if linked {
                BoardThread(surface:surface,path:string,thickness:thickness)
            }
            if big && count > 0 {
                let shown = count <= 6 ? count : (count > 999 ? 1:3)
                HStack(spacing:4) {
                    ForEach(0..<shown,id:\.self) { index in
                        Tack(red:index < hits).frame(width:9,height:9)
                    }
                    if count > shown {
                        Text("+\(count-shown)").font(.system(size:11,weight:.heavy))
                            .foregroundStyle(Color.ink).padding(.horizontal,3).background(Color.ivory)
                    }
                }.position(x:w*0.5,y:h*0.82)
            }
            Tack().frame(width:pin,height:pin).position(x:a,y:y)
            Tack().frame(width:pin,height:pin).position(x:b,y:y+ch*0.04)
        }
        .accessibilityHidden(true)
    }
}

enum ThreadSurface {
    case tile(TileContext)
    case popup(PopupContext)

    var canAnimate: Bool {
        switch self {
        case .tile(let c): return !c.isPreview && c.dockVisible
        case .popup(let c): return !c.isPreview
        }
    }
}

// Only the thread requests frames. Replace the animation with a static
// stroke once it reaches the far pin, leaving the cork and cards untouched.
struct BoardThread: View {
    let surface: ThreadSurface
    let path: Path
    let thickness: CGFloat
    var miniature = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var start = ContinuousClock.now
    @State private var finished = false

    var body: some View {
        if reduced || !surface.canAnimate || finished {
            stroke(1)
        } else {
            switch surface {
            case .tile(let c):
                DMAnimation(c, fps:24) { _ in frame() }
            case .popup(let c):
                DMAnimation(c, fps:24) { _ in frame() }
            }
        }
    }

    static func progress(elapsed: Duration, miniature: Bool) -> CGFloat {
        let parts = elapsed.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        let t = min(1, max(0, seconds / (miniature ? 0.70 : 0.76)))
        return t * t * (3 - 2 * t)
    }

    private func frame() -> some View {
        let progress = Self.progress(elapsed:start.duration(to:.now), miniature:miniature)
        return stroke(progress)
            .onChange(of: progress >= 1, initial:true) { _, done in
                if done { finished = true }
            }
    }

    @ViewBuilder private func stroke(_ progress: CGFloat) -> some View {
        let thread = path.trim(from:0,to:progress)
        if miniature {
            thread.stroke(Color(0xff3822),lineWidth:thickness)
                .shadow(color:.black,radius:0.5,y:0.7)
        } else {
            ZStack {
                thread.stroke(Color(0x680b0f),style:StrokeStyle(lineWidth:thickness+0.9,lineCap:.round))
                    .shadow(color:.black.opacity(0.55),radius:1,y:1.5)
                thread.stroke(Color(0xf02d21),style:StrokeStyle(lineWidth:thickness-0.55,lineCap:.round))
                thread.stroke(Color(0xffad76),style:StrokeStyle(lineWidth:0.65,dash:[2,3])).offset(y:-0.4)
            }
        }
    }
}
