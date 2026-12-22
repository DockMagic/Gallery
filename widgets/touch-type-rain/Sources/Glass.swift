import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let pool = Color(0x66e4ff)
    static let mist = Color(0xb1cbe3)
    static let ink = Color(0x08162c)
    static let coral = Color(0xff9484)
}

struct Bead: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 50,y: 1))
        p.addCurve(to: CGPoint(x: 1,y: 77), control1: CGPoint(x: 38,y: 24), control2: CGPoint(x: 1,y: 50))
        p.addCurve(to: CGPoint(x: 99,y: 77), control1: CGPoint(x: 1,y: 142),control2: CGPoint(x: 99,y: 142))
        p.addCurve(to: CGPoint(x: 50,y: 1), control1: CGPoint(x: 99,y: 50),control2: CGPoint(x: 62,y: 24))
        return p.applying(.init(scaleX: rect.width / 100, y: rect.height / 127))
    }
}

struct Jewel: View {
    var width: CGFloat
    var body: some View {
        ZStack {
            Bead().fill(LinearGradient(colors: [Color(0xe4ffff),Color(0x54dcff),Color(0x248bfb),Color(0x1044b2),Color(0x46faff)], startPoint: .top, endPoint: .bottom))
            Bead().fill(RadialGradient(colors: [.clear,Color(0x0d4284).opacity(0.24),Color(0x8cffff)], center: UnitPoint(x: 0.43,y: 0.56), startRadius: width*0.22, endRadius: width*0.61))
            Bead().stroke(LinearGradient(colors: [.white,.pool,Color(0x238adb),.white], startPoint: .topLeading, endPoint: .bottomTrailing),lineWidth: max(0.7,width*0.022))
            Capsule().fill(.white.opacity(0.94)).frame(width:width*0.095,height:width*0.31)
                .rotationEffect(.degrees(33)).offset(x:-width*0.225,y:-width*0.087)
            Circle().fill(.white.opacity(0.87)).frame(width:width*0.088).offset(x:-width*0.33,y:width*0.12)
            Ellipse().fill(.cyan.opacity(0.85)).frame(width:width*0.53,height:width*0.12)
                .blur(radius: width*0.059).rotationEffect(.degrees(-16)).offset(x:width*0.08,y:width*0.44)
        }.frame(width:width,height:width*1.27)
    }
}

struct WaterMark: View {
    var size: CGFloat
    var body: some View {
        ZStack {
            ForEach(0..<3, id:\.self) { i in
                Ellipse().stroke(LinearGradient(colors:[.pool,.white,.pool], startPoint:.leading,endPoint:.trailing),lineWidth:max(0.8,size*0.012))
                    .opacity([0.92,0.56,0.25][i])
                    .frame(width:size*(0.39+CGFloat(i)*0.24),height:size*(0.064+CGFloat(i)*0.046))
                    .offset(y:size*0.25)
            }
            Jewel(width:size*0.39).offset(y:-size*0.087)
        }.frame(width:size,height:size*0.72)
            .shadow(color:.cyan.opacity(0.54),radius:size*0.083)
    }
}

private struct Noise {
    var seed: UInt64 = 107
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40) / 16777216
    }
}

// A fixed skyline behind the moving layer of rain.
struct WindowGlass: View, Equatable {
    var body: some View {
        Canvas { g, size in
            var rng = Noise()
            let w = size.width, h = size.height
            let sky = CGRect(origin:.zero,size:size)
            g.fill(Path(sky),with:.linearGradient(Gradient(colors:[Color.ink,Color(0x12417a),Color(0x317eb1),Color(0x0e3b70),Color.ink]), startPoint:.zero,endPoint:.init(x:0,y:h)))
            let lights = [0x74e8ff,0xc3faff,0x339bff,0x70a3ff,0xffbc83,0xff9068]
            g.drawLayer { city in
                city.addFilter(.blur(radius:3.5))
                for row in 0...1 {
                    var x: CGFloat = -10
                    while x < w {
                        let breadth = 18 + rng.next()*30
                        let distance = abs(x/w-0.5)*2
                        let y = h*(0.61 - distance*0.36*rng.next() + CGFloat(row)*0.10 - rng.next()*0.17)
                        let wall = Color(row == 0 ? 0x163561 : 0x071c43)
                        city.fill(Path(CGRect(x:x,y:y,width:breadth,height:h-y)),with:.color(wall))
                        if rng.next() > 0.57 {
                            city.fill(Path(CGRect(x:x+6,y:y-15,width:3,height:18)),with:.color(wall))
                            city.fill(Path(ellipseIn:CGRect(x:x+5,y:y-17,width:5,height:5)),with:.color(.coral))
                        }
                        for j in 0..<Int(breadth/9) {
                            for k in 0..<Int((h-y)/10) where rng.next() > 0.47 {
                                let c = Color(lights[Int(rng.next()*6)])
                                city.fill(Path(CGRect(x:x+4+CGFloat(j)*9,y:y+4+CGFloat(k)*10,width:4,height:5)),with:.color(c.opacity(0.35+rng.next()*0.65)))
                            }
                        }
                        x += breadth + 2
                    }
                }
            }
            for _ in 0..<90 {
                let x = rng.next()*w, y = h*(0.46+rng.next()*0.35)
                guard abs(x/w-0.5)>0.15 else { continue }
                let r = 3+rng.next()*14
                let c = Color(lights[Int(rng.next()*6)])
                g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(colors:[c.opacity(0.82),c.opacity(0.4),c.opacity(0)]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:r))
            }
            g.fill(Path(sky),with:.linearGradient(Gradient(stops:[.init(color:.ink,location:0),.init(color:.ink.opacity(0.05),location:0.36),.init(color:.ink.opacity(0.1),location:0.62),.init(color:.ink,location:0.89)]),startPoint:.zero,endPoint:.init(x:0,y:h)))
            for _ in 0..<200 {
                let x = w*rng.next(), y = h*rng.next()*0.82
                guard y>52, abs(x/w-0.5)>0.13 else { continue }
                let r = 0.5+pow(rng.next(),3)*2.9
                let height = r*(2+rng.next()*1.7)
                let shape = Path(roundedRect:CGRect(x:x-r,y:y,width:r*2,height:height),cornerRadius:r)
                g.fill(shape,with:.linearGradient(Gradient(colors:[.white.opacity(0.44),.ink.opacity(0.72),.ink.opacity(0.45),.pool.opacity(0.67)]),startPoint:.init(x:x,y:y),endPoint:.init(x:x,y:y+height)))
                if r>2.4 {
                    let length = rng.next()*min(45,y-48)
                    g.fill(Path(CGRect(x:x-r/3,y:y-length,width:r*0.65,height:length)),with:.linearGradient(Gradient(colors:[.clear,.pool.opacity(0.19)]),startPoint:.init(x:x,y:y-length),endPoint:.init(x:x,y:y)))
                }
            }
        }.allowsHitTesting(false)
    }
}
