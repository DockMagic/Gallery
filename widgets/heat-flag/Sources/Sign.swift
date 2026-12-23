import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = Color(0x1b2022)
    static let enamel = Color(0xffc538)
    static let paper = Color(0xf5eedc)
    static let iron = Color(0x41474a)
}

extension Band {
    var paint: Color {
        switch self {
        case .below: Color(0x8fdfef)
        case .caution: Color(0xffdf42)
        case .watch: Color(0xff9c36)
        case .danger: Color(0xf4372a)
        case .extreme: Color(0x971748)
        }
    }
    var lettering: Color { urgent ? .white : .ink }
    var highlight: Color { urgent ? (self == .extreme ? Color(0xff85b1) : Color(0xff8064)) : paint }
}

extension Font {
    static func sign(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight).width(.condensed)
    }
}

struct Stripes: View {
    var body: some View {
        Canvas { ctx, size in
            let h = size.height, step = max(8, h * 1.24)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color(0xffdd5e), .enamel, Color(0xe9a214)]), startPoint: .zero, endPoint: CGPoint(x: 0,y: h)))
            for x in stride(from: -step, to: size.width + h, by: step) {
                var p = Path()
                p.move(to: CGPoint(x:x,y:0))
                p.addLine(to: CGPoint(x:x+step/2,y:0))
                p.addLine(to: CGPoint(x:x+step/2-h*0.62,y:h))
                p.addLine(to: CGPoint(x:x-h*0.62,y:h))
                p.closeSubpath()
                ctx.fill(p, with: .color(.ink))
            }
        }.clipped()
    }
}

struct Bolt: View {
    var body: some View {
        GeometryReader { g in
            let s = g.size.width
            ZStack {
                Circle().fill(.black.opacity(0.8))
                Circle().fill(LinearGradient(colors:[Color(0xf7f0d7),Color(0x969c98),Color(0x596063)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .padding(s*0.12)
                Capsule().fill(Color.ink).frame(width:s*0.53, height:s*0.14).rotationEffect(.degrees(-35))
            }
        }
    }
}

struct Steel: View {
    var radius: CGFloat = 10
    var active = false
    var pressed = false
    var open = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(LinearGradient(colors: pressed ? [Color.black, .iron] :
            [active ? Color(0x535d62) : Color(0x353b40), .ink, Color(0x141819)], startPoint:.top, endPoint:.bottom))
            .overlay(shape.strokeBorder(LinearGradient(colors: open ? [.enamel,.enamel] :
                [active ? .white : Color(0x838788),Color(0x464c4e),.black], startPoint:.top, endPoint:.bottom),
                lineWidth: open || pressed ? 2 : 1))
    }
}

// One piece of cloth. The two curves leave a deep, open swallowtail at the fly.
struct Sail: Shape {
    var inset: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        func pt(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            CGPoint(x:r.minX + r.width*u, y:r.minY + r.height*v)
        }
        var p = Path()
        p.move(to:pt(0,0.09))
        p.addCurve(to:pt(0.57,0.073),control1:pt(0.22,-0.015),control2:pt(0.35,0.01))
        p.addCurve(to:pt(1,0.016),control1:pt(0.79,0.14),control2:pt(0.9,0.071))
        p.addLine(to:pt(0.83,0.50))
        p.addLine(to:pt(0.995,0.90))
        p.addCurve(to:pt(0.56,0.957),control1:pt(0.78,1.025),control2:pt(0.72,1.01))
        p.addCurve(to:pt(0,0.965),control1:pt(0.29,0.87),control2:pt(0.22,0.855))
        p.closeSubpath()
        return p
    }
}

struct Cloth: View {
    let band: Band?
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let large = h > 44 && w > 65
            let color = band?.paint ?? Color(0xd2d0ba)
            Sail().fill(color)
                .overlay(Sail().fill(LinearGradient(stops:[
                    .init(color:.black.opacity(0.24),location:0),
                    .init(color:.clear,location:0.10),
                    .init(color:.white.opacity(0.15),location:0.23),
                    .init(color:.clear,location:0.41),
                    .init(color:.black.opacity(0.13),location:0.62),
                    .init(color:.black.opacity(0.22),location:0.70),
                    .init(color:.white.opacity(0.13),location:0.86),
                    .init(color:.black.opacity(0.22),location:1)
                ],startPoint:.leading,endPoint:.trailing)))
                .shadow(color:.black.opacity(0.7),radius: large ? 1.5 : 0.5,y:large ? 2 : 1)
            Sail().stroke(Color.ink.opacity(0.42),lineWidth:large ? 1.25 : 0.7)
            if large {
                Sail(inset: 3).stroke(.white.opacity(0.53), style: StrokeStyle(lineWidth:1,dash:[3,2]))
            }
            if w > 39 && h > 18 {
                let eye = min(9,max(3,h*0.12))
                ForEach([0.24,0.78],id: \.self) { y in
                    Circle().fill(Color.ink).overlay(Circle().strokeBorder(Color(0xffda84),lineWidth:max(0.7,eye*0.22)))
                        .frame(width:eye,height:eye).position(x:eye*0.9,y:h*y)
                }
            }
        }
    }
}

// The first three tenths belong to the outgoing cloth. Only change the fabric
// while the whole flag is rolled against the pole at the bottom.
struct Hoist {
    let seconds: CGFloat
    var outgoing: Bool { seconds < 0.3 }
    var drop: CGFloat { outgoing ? ease(seconds/0.3) : 1 - ease((seconds-0.3)/0.2) }
    var spread: CGFloat {
        let open = outgoing ? 1 - ease(seconds/0.3) : ease((seconds-0.5)/0.3)
        return 0.19 + 0.81 * open
    }
    func shown(old: Reading?, new: Reading?) -> Reading? { outgoing ? old : new }
    private func ease(_ v: CGFloat) -> CGFloat {
        let t = min(1,max(0,v))
        return t*t*(3-2*t)
    }
}

private struct FlagExchange {
    let id = UUID()
    let old: Reading?
    let new: Reading?
}

private struct MovingFabric: View, Animatable {
    var seconds: CGFloat
    let exchange: FlagExchange
    let prompt: String
    let fontSize: CGFloat
    let travel: CGFloat
    let now: Date
    let tiny: Bool
    var animatableData: CGFloat {
        get { seconds }
        set { seconds = newValue }
    }

    var body: some View {
        let motion = Hoist(seconds:seconds)
        let reading = motion.shown(old:exchange.old,new:exchange.new)
        let band = reading?.band
        let oldDay = reading.map { !Days.calendar.isDate($0.date,inSameDayAs:now) } ?? false
        GeometryReader { g in
            let fly = g.size.width
            let height = g.size.height
            let offset = motion.drop * travel
            let visible = fly * motion.spread
            let folded = 1 - motion.spread
            let roll = min(height * 0.32, fly * 0.14) * min(1,folded*5)
            ZStack(alignment:.topLeading) {
                // The lettering is on the fabric. Wind it into the roll from the fly.
                ZStack(alignment:.topLeading) {
                    Cloth(band:band).saturation(oldDay ? 0.56 : 1)
                    Text(reading?.display ?? prompt)
                        .font(.system(size:fontSize,weight:.black).width(tiny ? .compressed : .condensed))
                        .monospacedDigit().lineLimit(1)
                        .minimumScaleFactor(min(1,(tiny ? 9.5 : 10)/fontSize))
                        .foregroundStyle(band?.lettering ?? .ink)
                        .frame(width:fly*(tiny ? 1.04 : 0.74),height:max(12,height*0.78))
                        .scaleEffect(x:tiny ? 0.76 : 1,y:1)
                        .position(x:fly*0.448,y:height*0.502)
                }.frame(width:fly,height:height)
                    .mask(alignment:.leading) {
                        Rectangle().frame(width:visible).padding(.vertical,-4)
                    }
                if roll > 0 {
                    Capsule().fill(band?.paint ?? Color.paper)
                        .overlay(Capsule().fill(LinearGradient(colors:[.black.opacity(0.55),.white.opacity(0.37),.clear,.black.opacity(0.53)],startPoint:.leading,endPoint:.trailing)))
                        .saturation(oldDay ? 0.56 : 1)
                        .frame(width:roll,height:height*0.94)
                        .offset(x:visible-roll,y:height*0.03)
                }
            }
            .scaleEffect(x:1,y:max(0.14,1-sqrt(motion.drop)*travel/height),anchor:.top)
            .offset(y:offset)
        }
    }
}

// A fresh run starts at full height with the prior reading, even on a colour change.
private struct FlagRun: View {
    let exchange: FlagExchange
    let animate: Bool
    let prompt: String
    let fontSize: CGFloat
    let travel: CGFloat
    let now: Date
    let tiny: Bool
    @State private var seconds: CGFloat = 0
    var body: some View {
        MovingFabric(seconds:animate ? seconds : 0.8,exchange:exchange,prompt:prompt,
                     fontSize:fontSize,travel:travel,now:now,tiny:tiny)
            .onAppear {
                if animate { withAnimation(.linear(duration:0.8)) { seconds = 0.8 } }
            }
    }
}

struct Pennant: View {
    var reading: Reading?
    var prompt: String
    var fontSize: CGFloat
    var travel: CGFloat
    var preview: Bool
    var now: Date
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var exchange: FlagExchange?
    @State private var resting: FlagExchange?
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let tiny = w < 44
            let pole = tiny ? 2 : min(8,max(2.5, min(h*0.095,w*0.063)))
            let x = pole*1.45
            let fly = max(1,w-x-1)
            let top = tiny ? 0.5 : max(1.5,pole*0.75)
            let height = max(1,h-top-(tiny ? 1 : max(2,pole*1.25)))
            ZStack(alignment:.topLeading) {
                Capsule().fill(LinearGradient(colors:[Color(0x4a3721),Color(0xfff6d4),Color(0xb5a178),Color(0x594d37)],startPoint:.leading,endPoint:.trailing))
                    .frame(width:pole,height:h-pole*0.6).offset(x:pole*0.52,y:pole*0.6)
                Circle().fill(LinearGradient(colors:[Color(0xfff4b0),.enamel,Color(0x9f6011)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay(Circle().strokeBorder(.black.opacity(0.45),lineWidth:0.7))
                    .frame(width:pole*1.95,height:pole*1.95)
                FlagRun(exchange:exchange ?? resting ?? FlagExchange(old:nil,new:reading),
                        animate:exchange != nil && !reduced && !preview,prompt:prompt,
                        fontSize:fontSize,travel:min(travel,height*0.86),now:now,tiny:tiny)
                    .id(exchange?.id)
                    .frame(width:fly,height:height)
                    .offset(x:x,y:top)
            }
        }
        .onChange(of:reading,initial:true) { old, new in
            guard !preview else { return }
            resting = FlagExchange(old:nil,new:new)
            exchange = reduced || old == new ? nil : FlagExchange(old:old,new:new)
        }
        .onChange(of:reduced) { _, _ in exchange = nil }
    }
}

struct HeaderRail: View {
    var title: String
    var body: some View {
        HStack(spacing:10) {
            Bolt().frame(width:11,height:11)
            Stripes().frame(height:14)
            Text(title.uppercased()).font(.sign(20,.black)).tracking(1.3).foregroundStyle(Color.paper).fixedSize()
            Stripes().frame(height:14)
            Bolt().frame(width:11,height:11)
        }
    }
}

// Baked yellow enamel over a dark steel backing. Keep fasteners in the margins.
struct SitePlate: View {
    let active: Bool
    let pressed: Bool
    let open: Bool
    let stripe: CGFloat

    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let w = g.size.width
            let shape = RoundedRectangle(cornerRadius:min(8,h*0.125),style:.continuous)
            let metal = LinearGradient(colors:[Color(0xffea87), .enamel, Color(0xe9a621)],
                                       startPoint:.topLeading,endPoint:.bottomTrailing)
            let screw = min(9,max(2.5,h*0.094))
            let edge = screw*0.78
            ZStack(alignment:.top) {
                shape.fill(metal)
                if stripe > 0 {
                    Stripes().frame(width:w,height:stripe)
                        .overlay(alignment:.bottom) { Rectangle().fill(Color.ink).frame(height:1) }
                }
                shape.fill(pressed ? .black.opacity(0.19) : active ? .white.opacity(0.22) : .clear)
                shape.strokeBorder(open ? .white : Color.ink,lineWidth:open ? 2 : 1)
                if h >= 43 {
                    shape.inset(by:1.25).strokeBorder(LinearGradient(colors:[.white.opacity(0.68),.black.opacity(0.33)],startPoint:.top,endPoint:.bottom),lineWidth:1)
                }
                if w >= 32 {
                    ForEach([edge,w-edge],id:\.self) { x in
                        ForEach([edge,h-edge],id:\.self) { y in
                            Bolt().frame(width:screw,height:screw).position(x:x,y:y)
                        }
                    }
                }
            }.clipShape(shape)
        }
    }
}
