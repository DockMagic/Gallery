import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red:Double((rgb >> 16) & 255)/255, green:Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = Color(0x213f3c)
    static let cream = Color(0xfff3d9)
    static let lagoon = Color(0x176662)
    static let rust = Color(0x9c4025)
    static let brass = Color(0xf7c67b)
}
func roundFont(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
    .system(size:size,weight:weight,design:.rounded)
}

struct Teak: View {
    let radius: CGFloat
    var body: some View {
        let shell = RoundedRectangle(cornerRadius:radius,style:.continuous)
        ZStack {
            LinearGradient(colors:[Color(0xffcd88),Color(0xb9602e),Color(0xe79a51),Color(0x86411f),Color(0xd68847)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { ctx, size in
                let stride = size.height < 120 ? 2.0 : 3.0
                for i in 0...Int(size.height / stride) + 4 {
                    let n = Double(i)
                    let y = n * stride - 4
                    var line = Path()
                    line.move(to:CGPoint(x:0,y:y + 3 * sin(n)))
                    line.addCurve(to:CGPoint(x:size.width,y:y + 4 * cos(n*0.47)),
                                  control1:CGPoint(x:size.width*0.36,y:y - 6*sin(n*0.35)),
                                  control2:CGPoint(x:size.width*0.71,y:y + 8*cos(n*0.27)))
                    ctx.stroke(line,with:.color(i % 3 == 1 ? .white.opacity(0.24) : Color(0x642908).opacity(0.29)),lineWidth: i % 4 == 0 ? 1.45 : 0.75)
                }
            }
            shell.strokeBorder(LinearGradient(colors:[Color(0xffe6b0),Color(0x9f562f),Color(0x582913)],startPoint:.top,endPoint:.bottom),lineWidth:1.6)
            shell.strokeBorder(Color.black.opacity(0.25),lineWidth:0.65)
        }.clipShape(shell)
    }
}

struct Well: View {
    var radius: CGFloat = 12
    var body: some View {
        let box = RoundedRectangle(cornerRadius:radius,style:.continuous)
        box.fill(LinearGradient(colors:[Color(0x112e2d),Color(0x22534d),Color(0x163835)], startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(box.strokeBorder(LinearGradient(colors:[.black.opacity(0.7),.black.opacity(0.1),Color(0xffd694)],startPoint:.top,endPoint:.bottom),lineWidth:1.4))
            .overlay(box.strokeBorder(Color.black.opacity(0.14),lineWidth:3))
    }
}

struct Porcelain: View {
    var radius: CGFloat = 12
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:radius,style:.continuous)
        shape.fill(LinearGradient(colors:[Color(0xfff4d9),Color(0xf2dcb6)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(shape.strokeBorder(LinearGradient(colors:[.white,Color(0xb48958)],startPoint:.top,endPoint:.bottom),lineWidth:1.3))
            .shadow(color:.black.opacity(0.28),radius:1,y:1)
    }
}

struct Key: ButtonStyle {
    var color = Color.cream
    var ink = Color.ink
    var radius: CGFloat = 8
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius:radius,style:.continuous)
        configuration.label.foregroundStyle(ink)
            .background {
                shape.fill(color)
                    .overlay(shape.fill(LinearGradient(colors:[.white.opacity(0.11), .clear,.black.opacity(0.075)],startPoint:.top,endPoint:.bottom)))
                    .overlay(shape.strokeBorder(.black.opacity(0.18),lineWidth:0.8))
                    .overlay(shape.strokeBorder(.white.opacity(0.28),lineWidth:1).padding(1))
                    .shadow(color:.black.opacity(configuration.isPressed ? 0 : 0.28),radius:0.8,y:1.25)
            }.contentShape(Rectangle())
            .brightness(configuration.isPressed ? -0.10 : 0)
            .opacity(enabled ? 1 : 0.55)
    }
    static let green = Key(color:.lagoon,ink:.cream)
    static let red = Key(color:.rust,ink:.cream)
}

struct Mineral: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:r.minX+r.width*x, y:r.minY+r.height*y) }
        var path = Path()
        path.move(to:p(0.03,0.42))
        path.addCurve(to:p(0.53,0.02),control1:p(0.10,0.16),control2:p(0.33,0))
        path.addCurve(to:p(0.99,0.55),control1:p(0.85,0.04),control2:p(1.01,0.32))
        path.addCurve(to:p(0.42,0.99),control1:p(0.98,0.87),control2:p(0.71,1.01))
        path.addCurve(to:p(0.03,0.42),control1:p(0.07,0.97),control2:p(-0.04,0.73))
        path.closeSubpath()
        return path
    }
}

struct Stone: View {
    var group: Int = -1
    var tilt: Double = 0
    var variation: Int = 0
    var launch: StoneLaunch? = nil
    var elapsed: Double = 0
    private var palette: [Color] {
        switch group {
        case 0: return [Color(0xffdaa6),Color(0xe88351),Color(0x974322),Color(0x572e23)]
        case 1: return [Color(0xdbfff4),Color(0x76c7ba),Color(0x357f7b),Color(0x174140)]
        case 2: return [Color(0xfff5c3),Color(0xf4c556),Color(0xa46b22),Color(0x5d4120)]
        case -1 where variation % 3 == 1: return [Color(0xf4f4ef),Color(0xc1c6c4),Color(0x808482),Color(0x474a46)]
        case -1 where variation % 3 == 2: return [Color(0xf6eee2),Color(0xc7b8a4),Color(0x8e7c6c),Color(0x51423a)]
        default: return [Color(0xfffcee),Color(0xe3daca),Color(0x998e81),Color(0x554c47)]
        }
    }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            ZStack {
                Mineral().fill(Color.black.opacity(0.44))
                    .scaleEffect(x:1,y:0.95)
                    .blur(radius:max(0.4,w*0.045)).offset(x:w*0.04,y:h*0.10)
                ZStack {
                    Mineral().fill(RadialGradient(colors:palette,center:UnitPoint(x:0.36,y:0.24),startRadius:0,endRadius:w*0.78))
                    Canvas { ctx, size in
                        for i in 0..<2 {
                            let dx = CGFloat(i)*0.086 - CGFloat(variation % 3)*0.14
                            var band = Path()
                            band.move(to:CGPoint(x:w*(0.48+dx),y:0))
                            band.addCurve(to:CGPoint(x:w*(0.89+dx),y:h),control1:CGPoint(x:w*(0.32+dx),y:h*0.38),control2:CGPoint(x:w*(0.98+dx),y:h*0.67))
                            ctx.stroke(band,with:.color(.white.opacity(i == 0 ? 0.38 : 0.23)),lineWidth:w*(i == 0 ? 0.066 : 0.03))
                        }
                        for i in 1...18 {
                            let x = CGFloat((i*47)%101)/101.0
                            let y = CGFloat((i*i*13)%97)/97.0
                            let s = w * (i % 3 == 0 ? 0.038 : 0.022)
                            ctx.fill(Path(ellipseIn:CGRect(x:w*x,y:h*y,width:s,height:s)),with:.color(i%2 == 0 ? .black.opacity(0.24) : .white.opacity(0.6)))
                        }
                    }.clipShape(Mineral())
                    Ellipse().fill(.white.opacity(0.45)).frame(width:w*0.24,height:h*0.11)
                        .rotationEffect(.degrees(-23)).offset(x:-w*0.18,y:-h*0.27)
                }.rotationEffect(.degrees(tilt))
                    .scaleEffect(x:variation % 3 == 1 ? -1 : 1,y:variation % 3 == 2 ? 0.91 : 1)
                    .modifier(StoneTravel(launch:launch,elapsed:elapsed))
            }
        }
    }
}

enum StoneDrop: Double, CaseIterable {
    case tile = 0.4
    case strip = 0.5

    static let rockingTime = 0.45
    var total: Double { rawValue + Self.rockingTime }

    // Leave time for the first layout pass before retiring the moving view.
    func isRecent(_ age: Double) -> Bool { age >= 0 && age < total + 0.25 }

    func pose(at elapsed: Double) -> (lift: Double, rock: Double) {
        if elapsed < rawValue {
            let t = max(0,elapsed / rawValue)
            return (1 - t*t*(3 - 2*t), 0)
        }
        let t = elapsed - rawValue
        guard t < Self.rockingTime else { return (0,0) }
        // The first swing continues the direction of the turn on the way down.
        let angles = [0.0,12,-8,4,0]
        let phase = t * 4 / Self.rockingTime
        let i = min(3,Int(phase))
        let weight = (1 - cos(Double.pi * (phase - Double(i)))) / 2
        return (0, angles[i] + (angles[i+1] - angles[i]) * weight)
    }
}

struct StoneLaunch {
    let drop: StoneDrop
    let x: CGFloat
    let y: CGFloat
}

// Only the stone face gets this transform. The shadow is its stationary sibling.
struct StoneTravel: AnimatableModifier {
    let launch: StoneLaunch?
    var elapsed: Double
    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }
    func body(content: Content) -> some View {
        if let launch {
            let pose = launch.drop.pose(at:elapsed)
            let lift = CGFloat(pose.lift)
            content
                .scaleEffect(1 + lift * (launch.drop == .tile ? -0.62 : 0.5))
                .rotationEffect(.degrees(-38 * pose.lift))
                .offset(x:launch.x * lift,y:launch.y * lift)
                .rotationEffect(.degrees(pose.rock),anchor:.bottom)
        } else {
            content
        }
    }
}

struct FallingStone: View {
    let group: Int
    let tilt: Double
    let distance: CGFloat
    var horizontal: CGFloat = 0
    var variation = 0
    let drop: StoneDrop
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var elapsed = 0.0

    var body: some View {
        Stone(group:group,tilt:tilt,variation:variation,
              launch:reduce ? nil : StoneLaunch(drop:drop,x:horizontal,y:-distance),
              elapsed:elapsed)
            .onAppear {
                if reduce { elapsed = drop.total }
                else { withAnimation(.linear(duration:drop.total)) { elapsed = drop.total } }
            }
    }
}

struct Star: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        for i in 0..<24 {
            let a: Double = Double(i) * Double.pi / 12
            let radius = r.width * (i%2 != 0 ? 0.115 : i%6 == 0 ? 0.5 : 0.37)
            let dot = CGPoint(x:r.midX+CGFloat(cos(a))*radius,y:r.midY+CGFloat(sin(a))*radius)
            if i == 0 { p.move(to:dot) } else { p.addLine(to:dot) }
        }
        p.closeSubpath()
        return p
    }
}

struct BristolDrawing: View {
    let type: Int
    var body: some View {
        Canvas { ctx,size in
            ctx.scaleBy(x:size.width/64,y:size.height/36)
            let dark = Color(0x693d28)
            let fill = GraphicsContext.Shading.linearGradient(Gradient(colors:[Color(0xcc8551),Color(0x855033)]),startPoint:CGPoint(x:24,y:6),endPoint:CGPoint(x:31,y:30))
            func blob(_ x:Double,_ y:Double,_ w:Double,_ h:Double,ragged:Bool = false) {
                var p = Path()
                for i in 0..<40 {
                    let a = Double(i)*Double.pi/20
                    let t = 1 + (ragged ? sin(13*a)*0.18+cos(7*a)*0.12 : sin(3*a+x)*0.085)
                    let pt = CGPoint(x:x+w*t*cos(a)/2,y:y+h*t*sin(a)/2)
                    if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                }
                p.closeSubpath()
                ctx.fill(p,with:fill)
                ctx.stroke(p,with:.color(dark),lineWidth:1.1)
                ctx.fill(Path(ellipseIn:CGRect(x:x-w*0.26,y:y-h*0.27,width:w*0.32,height:h*0.14)),with:.color(.cream.opacity(0.48)))
            }
            switch type {
            case 1:
                blob(12,17,10,10); blob(24,9,11,10); blob(28,25,12,11); blob(40,13,10,10); blob(48,26,9,8); blob(54,10,8,8)
            case 2:
                for i in 0..<5 {
                    let x = Double(i)*9+13
                    let y = 20+sin(Double(i)*1.5)*3-Double(i)
                    blob(x,y,15,17)
                    if i != 4 { blob(x+5,y-5,13,12) }
                }
            case 3,4:
                var p = Path()
                p.move(to:CGPoint(x:10,y:22))
                p.addCurve(to:CGPoint(x:54,y:13),control1:CGPoint(x:24,y:5),control2:CGPoint(x:42,y:34))
                let w: CGFloat = type == 3 ? 15 : 12
                ctx.stroke(p,with:.color(dark),style:StrokeStyle(lineWidth:w+2,lineCap:.round))
                ctx.stroke(p,with:fill,style:StrokeStyle(lineWidth:w,lineCap:.round))
                ctx.translateBy(x:0,y:-3.4)
                ctx.stroke(p,with:.color(.cream.opacity(0.32)),style:StrokeStyle(lineWidth:2,lineCap:.round))
                if type == 3 {
                    for (x,y) in [(16.0,12.0),(30,16),(45,16)] {
                        var split = Path()
                        split.move(to:CGPoint(x:x,y:y)); split.addLine(to:CGPoint(x:x+3,y:y+5))
                        split.addLine(to:CGPoint(x:x-1,y:y+8)); split.addLine(to:CGPoint(x:x+1,y:y+13))
                        ctx.stroke(split,with:.color(dark),lineWidth:1.8)
                    }
                }
            case 5: blob(15,12,20,14); blob(31,26,21,12); blob(46,12,24,14)
            case 6: blob(15,14,19,16,ragged:true); blob(32,23,24,17,ragged:true); blob(48,11,17,14,ragged:true); blob(53,26,7,6,ragged:true)
            default: blob(31,20,49,17); blob(51,7,8,5); blob(13,31,6,4)
            }
        }.frame(width:62,height:35).accessibilityHidden(true)
    }
}
