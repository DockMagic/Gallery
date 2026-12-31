import SwiftUI

extension Color {
    init(rgb:Int) {
        self.init(red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
    static let enamel = Color(rgb:0x165155)
    static let deep = Color(rgb:0x08292D)
    static let ink = Color(rgb:0x332615)
    static let vellum = Color(rgb:0xFFF1CE)
    static let brass = Color(rgb:0xDAA257)
    static let brownInk = Color(rgb:0x78502D)
}
extension Term {
    var tint: Color {
        switch self {
        case .urgent: Color(rgb:0xC52E26)
        case .soon: Color(rgb:0xC3760E)
        case .safe: Color(rgb:0x127452)
        case .past: Color(rgb:0xAC1826)
        }
    }
    var bright:Color {
        switch self {
        case .urgent: Color(rgb:0xFF6960)
        case .soon: Color(rgb:0xFFBC48)
        case .safe: Color(rgb:0x59DB9F)
        case .past: Color(rgb:0xFF6960)
        }
    }
    var printColor:Color { self == .soon ? Color(rgb:0x8F4604) : tint }
    var mark:String {
        switch self {
        case .urgent:"exclamationmark"
        case .soon:"clock"
        case .safe:"globe"
        case .past:"exclamationmark.2"
        }
    }
}

struct Bevel:View {
    var radius:CGFloat = 8
    var metal = false
    var body:some View {
        RoundedRectangle(cornerRadius:radius)
            .fill(LinearGradient(colors:metal ?
                [Color(rgb:0xFFE6A7),.brass,Color(rgb:0x945927),.brass] :
                [Color(rgb:0x357678),.enamel,Color(rgb:0x10393D)],startPoint:.top,endPoint:.bottom))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.white.opacity(0.28)))
            .shadow(color:.black.opacity(0.55),radius:1,y:1.5)
    }
}
struct Fastener:View {
    var body:some View {
        Circle().fill(LinearGradient(colors:[.vellum,.brass,.brownInk],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Rectangle().fill(Color.ink.opacity(0.7)).frame(height:1.2).padding(.horizontal,1).rotationEffect(.degrees(-35)))
            .shadow(color:.black.opacity(0.6),radius:1,y:1)
    }
}
struct Pull:View {
    var body:some View {
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment:.top) {
                Capsule().fill(.black.opacity(0.68))
                Capsule().fill(LinearGradient(colors:[.vellum,.brass,.brownInk],startPoint:.top,endPoint:.bottom))
                    .frame(height:h*0.56)
                    .shadow(color:.black.opacity(0.9),radius:h*0.12,y:h*0.18)
            }
        }
    }
}

struct Rosette:Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        for i in 0...144 {
            let a = Double(i)*Double.pi/72
            let radius = r.width*(0.476 + 0.017*cos(a*12) + 0.006*sin(a*5))
            let point = CGPoint(x:r.midX+radius*cos(a),y:r.midY+radius*sin(a))
            if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
        }
        p.closeSubpath()
        return p
    }
}
struct Wax: View {
    var level: Term?
    var spread:CGFloat = 1
    var body:some View {
        GeometryReader { g in
            let d = g.size.width
            let base = level?.tint ?? .enamel
            let light = level?.bright ?? Color(rgb:0x55A29B)
            ZStack {
                ForEach([-1,1],id:\.self) { sign in
                    Path { p in
                        p.move(to:CGPoint(x:d*0.36,y:d*0.5))
                        p.addLine(to:CGPoint(x:d*0.64,y:d*0.5))
                        p.addLine(to:CGPoint(x:d*0.64,y:d*1.32))
                        p.addLine(to:CGPoint(x:d*0.5,y:d*1.17))
                        p.addLine(to:CGPoint(x:d*0.36,y:d*1.32))
                        p.closeSubpath()
                    }.fill(base.gradient).rotationEffect(.degrees(Double(sign)*21))
                }
                Rosette().fill(LinearGradient(colors:[light,base,base,.ink],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay(Circle().stroke(light.opacity(0.75),lineWidth:d*0.035).padding(d*0.115))
                    .overlay(Image(systemName:level?.mark ?? "globe").font(.system(size:d*0.52,weight:.bold)).foregroundStyle(Color.vellum))
                    .mask(Circle().scaleEffect(spread))
            }.frame(width:d,height:d).shadow(color:Color.ink.opacity(0.4),radius:d*0.035,y:d*0.05)
        }
    }
}
struct Manila:Shape {
    var tab:CGFloat = 23
    var fraction:CGFloat = 0.39
    func path(in r:CGRect) -> Path {
        let w = r.width, t = tab, x = w*fraction, b = min(7,t*0.55)
        var p = Path()
        p.move(to:CGPoint(x:0,y:b))
        p.addQuadCurve(to:CGPoint(x:b,y:0),control:.zero)
        p.addLine(to:CGPoint(x:x-b,y:0))
        p.addCurve(to:CGPoint(x:x+t,y:t),control1:CGPoint(x:x+b,y:0),control2:CGPoint(x:x+t-b,y:t))
        p.addLine(to:CGPoint(x:w-b,y:t))
        p.addQuadCurve(to:CGPoint(x:w,y:t+b),control:CGPoint(x:w,y:t))
        p.addLine(to:CGPoint(x:w,y:r.height))
        p.addLine(to:CGPoint(x:0,y:r.height))
        p.closeSubpath()
        return p
    }
}
struct Paper: View {
    var body: some View {
        RoundedRectangle(cornerRadius:4)
            .fill(LinearGradient(colors:[Color(rgb:0xFFF9E5),.vellum,Color(rgb:0xF3DCA9)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(Color.brownInk.opacity(0.34)).padding(4))
            .shadow(color:Color.ink.opacity(0.38),radius:1.2,y:2)
    }
}

struct FileBox:View {
    let levels:[Term]
    let raised:Bool
    let reduce:Bool
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let d = min(w*0.41,h*0.31)
            ZStack(alignment:.top) {
                Bevel(radius:h*0.09).frame(height:h*0.71).offset(y:h*0.26)
                RoundedRectangle(cornerRadius:h*0.06).fill(Color.deep).padding(.horizontal,w*0.035).frame(height:h*0.55).offset(y:h*0.30)
                ForEach(Array(levels.dropFirst().prefix(2).enumerated()),id:\.offset) { i, level in
                    Manila(tab:h*0.11).fill(Color(rgb:i == 0 ? 0xD99549 : 0xEABA68))
                        .overlay(Manila(tab:h*0.11).stroke(Color.brownInk,lineWidth:0.6))
                        .overlay(alignment:.topLeading) { Capsule().fill(level.tint).frame(width:w*0.22,height:h*0.052).padding(.top,h*0.03).padding(.leading,w*0.06) }
                        .frame(width:w*0.84,height:h*0.47)
                        .scaleEffect(x:i == 0 ? -1 : 1)
                        .offset(y:h*(i == 0 ? 0.225 : 0.19))
                }
                ZStack {
                    Manila(tab:h*0.11).fill(LinearGradient(colors:[.vellum,Color(rgb:0xDCA658)],startPoint:.top,endPoint:.bottom))
                    if !levels.isEmpty {
                        RoundedRectangle(cornerRadius:1.5).fill(Color.vellum).padding(w*0.055).padding(.top,h*0.10)
                            .overlay(alignment:.topLeading) {
                                VStack(alignment:.leading,spacing:h*0.038) {
                                    ForEach([0.32,0.28,0.34],id:\.self) { f in
                                        Capsule().fill(Color.brownInk.opacity(0.75)).frame(width:w*f,height:max(1,h*0.028))
                                    }
                                }.padding(.top,h*0.21).padding(.leading,w*0.11)
                            }
                        Wax(level:levels.first).frame(width:d,height:d).offset(x:w*0.18,y:-h*0.10)
                    } else {
                        Image(systemName:"globe").font(.system(size:d*0.9)).foregroundStyle(Color.brownInk).offset(y:-h*0.10)
                    }
                }
                .frame(width:w*0.86,height:h*0.70)
                .rotationEffect(.degrees(raised ? -4 : 0))
                .offset(y:h*(raised ? 0.04 : 0.31))
                .animation(reduce ? nil : .easeInOut(duration:0.3),value:raised)
                .mask(Rectangle().frame(width:w,height:h,alignment:.top).offset(y:-h*0.08))
                ZStack {
                    Bevel(radius:h*0.055)
                    if levels.count > 3 && h > 20 {
                        Text("+\(levels.count-3)").font(.system(size:max(10,h*0.15),weight:.bold)).foregroundStyle(Color.vellum).lineLimit(1).minimumScaleFactor(0.85)
                    } else {
                        Pull().frame(width:w*0.48,height:h*0.115)
                    }
                    if w > 38 && (levels.count < 4 || w > 65) {
                        HStack { Fastener(); Spacer(); Fastener() }.frame(height:h*0.061).padding(.horizontal,w*0.08)
                    }
                }.frame(height:h*0.28).offset(y:h*0.705)
            }.frame(width:w,height:h,alignment:.top)
        }
    }
}
