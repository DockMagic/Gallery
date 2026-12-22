import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(.sRGB, red: Double((hex >> 16) & 255)/255,
                  green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
    }
    static let ink = Color(0x251f1b)
    static let amber = Color(0xffaf45)
    static let signal = Color(0xe95019)
    static let ivory = Color(0xffefd1)
}

struct Walnut: View {
    var body: some View {
        LinearGradient(colors: [Color(0xb76937),Color(0x753a21),Color(0x984f2c),Color(0x5b2b19), Color(0x8b4625), Color(0x482011)], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Canvas { ctx, size in
                    for i in -6...Int(size.height * 1.8 + 6) {
                        let k = Double(i)
                        let y = k * 0.56 + sin(k * 3.7) * 0.48
                        let bend = sin(k * 0.035) * 6 + sin(k * 0.174) * 2
                        var line = Path()
                        line.move(to: CGPoint(x: 0, y: y))
                        line.addCurve(to: CGPoint(x: size.width, y: y + sin(k * 0.18) * 3),
                                      control1: CGPoint(x: size.width * 0.36, y: y + bend),
                                      control2: CGPoint(x: size.width * 0.54, y: y - bend * 1.8))
                        let bright = sin(k * 2.3) > 0.14
                        ctx.stroke(line, with: .color((bright ? Color(0xffb05f) : Color(0x200c05)).opacity(0.15 + 0.13*cos(k * 0.72))), lineWidth: 0.7 + sin(k*1.4)*0.4)
                    }
                }
            }
    }
}

struct Alloy: View {
    var body: some View {
        LinearGradient(colors: [Color(0xc1b19b),Color(0xede5d5),Color(0xd8cdb8),Color(0xc7b9a7),Color(0xe1d6c2)], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Canvas { ctx, size in
                    for i in 0..<Int(size.height * 2) {
                        let rect = CGRect(x: 0, y: Double(i)/2, width: size.width, height: 0.5)
                        ctx.fill(Path(rect), with: .color((i%2 == 0 ? Color.white : .black).opacity(0.034 + 0.025*sin(Double(i)*21))))
                    }
                }
            }
    }
}

struct Transport: View {
    let playing: Bool
    let size: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(.black).shadow(color: .white.opacity(0.55), radius: 0.5, y: 1)
            Circle().fill(AngularGradient(colors: [Color(0xfff9eb),Color(0xa49988),Color(0xfff8e6),Color(0xb1a595),Color(0xfff9eb)],center: .center))
                .padding(size*0.065)
            Circle().fill(LinearGradient(colors: [Color(0xfffaef),Color(0xbfb4a2)],startPoint: .top, endPoint: .bottom))
                .overlay(Circle().stroke(Color.ink.opacity(0.45),lineWidth: 0.6)).padding(size*0.14)
            Image(systemName: playing ? "pause.fill" : "play.fill")
                .font(.system(size: size*0.38, weight: .black))
                .foregroundStyle(Color.ink).offset(x: playing ? 0 : size*0.035)
        }.frame(width: size,height: size)
    }
}

struct Dial: View {
    var side: String
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let big = w > 68
            let pivot = CGPoint(x: w/2, y: h*1.1)
            let radius = h*0.85
            let span = min(0.71, asin(min(0.9, (big ? 0.347 : 0.42)*w/radius)))
            func pt(_ value: CGFloat, _ scale: CGFloat) -> CGPoint {
                let a = (2*value-1)*span
                return CGPoint(x: pivot.x + sin(a)*radius*scale,y: pivot.y - cos(a)*radius*scale)
            }
            func arc(_ start: CGFloat,_ end: CGFloat,_ tint: Color,_ thickness: CGFloat) {
                var p = Path()
                p.addArc(center: pivot, radius: radius, startAngle: .radians((2*start-1)*span - .pi/2), endAngle: .radians((2*end-1)*span - .pi/2), clockwise: false)
                ctx.stroke(p, with: .color(tint), lineWidth: thickness)
            }
            let red = Color(0xc23313)
            arc(0,0.75,.ink,big ? 1.5 : 0.8)
            arc(0.75,1,red,big ? 3.5 : 1.5)
            let ticks = big ? 24 : 8
            for i in 0...ticks {
                let t = Double(i)/Double(ticks)
                let major = big ? [0,4,9,13,18,24].contains(i) : i%4 == 0
                var path = Path()
                path.move(to: pt(t,1))
                path.addLine(to: pt(t, major ? 0.87 : 0.94))
                ctx.stroke(path,with: .color(t >= 0.75 ? red : .ink),lineWidth: big && major ? 1.4 : 0.65)
            }
            if big {
                for (i,label) in ["−20","10","5","3","0","+3"].enumerated() {
                    let t = Double([0,4,9,13,18,24][i])/24
                    ctx.draw(Text(label).font(.system(size: 9,weight: .bold)).foregroundStyle(t >= 0.75 ? red : Color.ink), at: pt(t,1.135))
                }
                ctx.draw(Text("VU").font(.system(size: 13,weight: .heavy,design: .serif)).foregroundStyle(Color.ink),at: CGPoint(x: w*0.5,y: h*0.65))
                ctx.draw(Text(side).font(.system(size: 10,weight: .black)).foregroundStyle(Color.ink),at: CGPoint(x: w*0.13,y: h*0.82))
            }
        }
        .background(RadialGradient(colors: [Color(0xffefbc),Color(0xffcf77),Color(0xcc8536)], center: .init(x: 0.5,y: 0.75), startRadius: 2,endRadius: side.isEmpty ? 32 : 84))
    }
}

struct Needle: View {
    var value: Double
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let span = min(0.71, asin(min(0.9, (w > 68 ? 0.347 : 0.42)*w/(h*0.85))))
            let a = (2*value-1)*span
            var p = Path()
            p.move(to: CGPoint(x: w/2,y: h*1.1))
            p.addLine(to: CGPoint(x: w/2 + sin(a)*h*0.9, y: h*1.1-cos(a)*h*0.9))
            ctx.stroke(p, with: .color(Color(0x3c1710)), lineWidth: w > 68 ? 1.7 : 1.15)
            ctx.fill(Path(ellipseIn: CGRect(x: w*0.37, y: h*0.89, width: w*0.26,height: h*0.35)),with: .color(Color.ink))
        }.clipped()
    }
}

struct WindowRim: ViewModifier {
    func body(content: Content) -> some View {
        content.clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.black.opacity(0.32), lineWidth: 2))
            .padding(4).background(Color(0x211e1a),in: RoundedRectangle(cornerRadius: 7))
            .shadow(color: .white.opacity(0.85), radius: 0.5, y: 1)
            .shadow(color: .black.opacity(0.62),radius: 0.5,y: -1)
    }
}
