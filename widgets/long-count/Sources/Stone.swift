import SwiftUI
import DockMagicKit
import AVFoundation

@MainActor private enum Detent {
    static let sound: AVAudioPlayer? = {
        guard let url = DMResources.url("stone.wav"),
              let player = try? AVAudioPlayer(contentsOf:url) else { return nil }
        player.volume = 0.46
        player.prepareToPlay()
        return player
    }()
    static func click() {
        sound?.currentTime = 0
        sound?.play()
    }
}


extension Color {
    init(_ stone: Int) {
        self.init(.sRGB, red: Double(stone >> 16 & 255)/255, green: Double(stone >> 8 & 255)/255, blue: Double(stone & 255)/255)
    }
    static let ivory = Color(0xffefc6)
    static let honey = Color(0xffcd79)
    static let trench = Color(0x042622)
    static let oxblood = Color(0x521913)
}

struct Mineral: View {
    var jade = false
    // Separate scales for pinholes, mottled plaster and veins.
    static let grain: CGImage? = {
        var seed: UInt64 = 14
        func rand() -> Double {
            seed = seed &* 6364136223846793005 &+ 1
            return Double(seed >> 40)/16777216
        }
        let grid = (0..<65536).map { _ in rand() - 0.5 }
        func noise(_ x: Double, _ y: Double) -> Double {
            let u = Int(x), v = Int(y), a = x-Double(u), b = y-Double(v)
            func row(_ j: Int) -> Double {
                grid[(u+256*j)&65535]*(1-a)+grid[(u+1+256*j)&65535]*a
            }
            return row(v)*(1-b)+row(v+1)*b
        }
        var bytes = Data()
        for j in 0..<512 {
            for i in 0..<512 {
                let x = Double(i), y = Double(j)
                let n = noise(x/56,y/51)*65 + noise(x/14,y/9)*55 + noise(x/4,y/3)*45
                bytes.append(UInt8(clamping: Int(128+n+(rand()-0.5)*98)))
            }
        }
        guard let provider = CGDataProvider(data: bytes as CFData) else { return nil }
        return CGImage(width: 512,height: 512,bitsPerComponent: 8,bitsPerPixel: 8,bytesPerRow: 512,space: CGColorSpaceCreateDeviceGray(),bitmapInfo: [],provider: provider,decode: nil,shouldInterpolate: true,intent: .defaultIntent)
    }()
    var body: some View {
        ZStack {
            LinearGradient(colors: jade ? [Color(0x61b998),Color(0x157662),Color(0x094436),Color(0x297c62)] :
                [Color(0x83291c),Color(0xb04329),Color(0x942f1d),Color(0x631c16)],startPoint: .topLeading,endPoint: .bottomTrailing)
            if let grain = Self.grain {
                Image(decorative: grain,scale: 1).resizable().blendMode(.overlay).opacity(jade ? 0.65 : 0.48)
            }
        }.compositingGroup()
    }
}

struct NumberStone: View {
    let value: Int
    var body: some View {
        Canvas { g, size in
            let unit = min(size.width / 44, size.height / 34)
            g.translateBy(x: size.width/2, y: size.height/2)
            g.scaleBy(x: unit,y: unit)
            func relief(_ p: Path) {
                g.fill(p.offsetBy(dx: 0,dy: 1.7),with: .color(.trench))
                g.fill(p,with:.linearGradient(Gradient(colors:[.ivory,.honey]),startPoint: CGPoint(x:0,y:p.boundingRect.minY),endPoint:CGPoint(x:0,y:p.boundingRect.maxY)))
                g.stroke(p,with:.color(.ivory),lineWidth:0.55)
            }
            func digit(_ n: Int, _ y: CGFloat) {
                if n == 0 {
                    var shell = Path()
                    shell.move(to:CGPoint(x:-19,y:y+1))
                    shell.addCurve(to:CGPoint(x:19,y:y+1), control1:CGPoint(x:-18,y:y-15),control2:CGPoint(x:18,y:y-15))
                    shell.addCurve(to:CGPoint(x:-19,y:y+1),control1:CGPoint(x:16,y:y+15),control2:CGPoint(x:-16,y:y+15))
                    relief(shell)
                    var grooves = Path()
                    grooves.move(to:CGPoint(x:-18,y:y))
                    grooves.addQuadCurve(to:CGPoint(x:18,y:y), control:CGPoint(x:0,y:y-6))
                    for i in -2...2 {
                        let x = CGFloat(i)*5
                        grooves.move(to:CGPoint(x:x,y:y-2))
                        grooves.addQuadCurve(to:CGPoint(x:x*1.23,y:y+9-abs(x)*0.32),control:CGPoint(x:x-3,y:y+3))
                    }
                    g.stroke(grooves,with:.color(.trench),lineWidth:1.9)
                } else {
                    let dots = n % 5, bars = n / 5
                    let start = y - CGFloat(bars + (dots > 0 ? 1 : 0) - 1)*4
                    for j in 0..<dots {
                        let x = (CGFloat(j)-CGFloat(dots-1)*0.5)*9.6
                        relief(Path(ellipseIn:CGRect(x:x-3.45,y:start-3.45,width:6.9,height:6.9)))
                    }
                    for i in 0..<bars {
                        let yy = start + CGFloat(i + (dots > 0 ? 1 : 0))*8
                        relief(Path(roundedRect:CGRect(x:-19,y:yy-2.55,width:38,height:5.1),cornerRadius:2))
                    }
                }
            }
            digit(value,0)
        }.accessibilityLabel(String(value))
    }
}

struct Cogs: Shape {
    let count: Int
    func path(in r: CGRect) -> Path {
        var path = Path()
        let radius = r.width/2
        let root = count < 20 ? 0.88 : 0.936
        let tip = count < 20 ? 1.095 : 1.055
        for i in 0..<count {
            for (d,f) in [(-0.5,root),(-0.265,root),(-0.165,tip),(0.165,tip),(0.265,root)] {
                let a: Double = (Double(i)+d)*2*Double.pi/Double(count)
                let p = CGPoint(x:r.midX+radius*CGFloat(f*cos(a)), y:r.midY+radius*CGFloat(f*sin(a)))
                if path.isEmpty { path.move(to:p) } else { path.addLine(to:p) }
            }
        }
        path.closeSubpath()
        return path
    }
}

// Each carved sign combines a stepped contour with a small inset.
struct Inscriptions: View {
    let count: Int
    let small: Bool
    var body: some View {
        Canvas { ctx,size in
            let radius = size.width/2
            ctx.translateBy(x:radius,y:radius)
            ctx.scaleBy(x:radius/100,y:radius/100)
            for i in 0..<count {
                var g = ctx
                g.rotate(by:.degrees(Double(i)*360/Double(count)))
                g.translateBy(x:0,y:-75)
                let slab = Path(roundedRect:CGRect(x:-10.5,y:-12.5,width:21,height:25),cornerRadius:5)
                g.fill(slab.offsetBy(dx:0,dy:1.6),with:.color(.trench))
                let base = [0x319980,0x257960,0x3a9674,0x167969,0x428e70][i%5]
                g.fill(slab,with:.linearGradient(Gradient(colors:[Color(0x94d7ae),Color(base),Color(0x145441)]),startPoint:CGPoint(x:-10,y:-13),endPoint:CGPoint(x:6,y:13)))
                g.stroke(slab,with:.color(Color(0x8ecfa7)),lineWidth:0.8)
                if small {
                    if i%3 == 0 { g.fill(Path(ellipseIn:CGRect(x:-6,y:-6,width:12,height:12)),with:.color(.honey)) }
                    continue
                }
                let figures: [[(Int,Int)]] = [
                    [(-6,6),(-6,-6),(5,-6),(5,2),(-1,2),(-1,-1)],
                    [(-6,-6),(-6,0),(0,6),(6,0),(6,-6),(0,-2),(-6,-6)],
                    [(-6,6),(-6,-1),(0,-7),(6,-1),(6,6),(0,2),(-6,6)],
                    [(-6,-7),(6,-7),(6,-2),(0,-2),(0,6),(-6,6),(-6,1)],
                    [(0,-7),(6,0),(0,7),(-6,0),(0,-7)],
                    [(-6,-5),(-6,5),(6,5),(6,-5),(0,-5),(0,0)]
                ]
                var line = Path()
                for (x,y) in figures[i%6] {
                    let p = CGPoint(x:x,y:y)
                    if line.isEmpty { line.move(to:p) } else { line.addLine(to:p) }
                }
                let style = StrokeStyle(lineWidth:2.8,lineCap:.round,lineJoin:.round)
                g.stroke(line.offsetBy(dx:0,dy:1.3),with:.color(Color(0x9ed2a7)),style:style)
                g.stroke(line,with:.color(Color(0x043b35)),style:style)
                if i % 2 == 0 { g.fill(Path(ellipseIn:CGRect(x:-2,y:-2,width:4,height:4)),with:.color(.honey)) }
            }
        }
    }
}

struct Wheel: View {
    let diameter: CGFloat
    let left: Bool
    let teeth: Double
    let ring: Double
    let value: Maya?
    let small: Bool
    var body: some View {
        let d = diameter
        let micro = d < 22
        let cog = Cogs(count:micro ? 8 : 20)
        let number = left ? value?.tone : value?.position
        ZStack {
            ZStack {
                cog.fill(Color(0x02251e)).offset(y:d*0.02)
                cog.fill(LinearGradient(colors:[Color(0x7ccca7),Color(0x237962),Color(0x0b4439)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay(cog.stroke(Color(0xb4dfb2),lineWidth:d*0.006))
                Circle().fill(Color.trench).frame(width:d*(micro ? 0.81 : 0.914))
                if !micro { Circle().stroke(Color.honey,lineWidth:d*0.011).frame(width:d*0.899) }
                ForEach(0..<(micro ? 1 : 4),id:\.self) { i in
                    RoundedRectangle(cornerRadius:d*0.009).fill(Color.honey)
                        .frame(width:d*(micro ? 0.115 : 0.054),height:d*0.043).offset(y:-d*0.488)
                        .rotationEffect(.degrees(Double(i)*90))
                }
            }.rotationEffect(.degrees(teeth + (left ? 0 : (micro ? 22.5 : 9))))
            ZStack {
                if !micro { Inscriptions(count:left ? 20 : 19,small:small && d < 52) }
                Circle().trim(from:0.045,to:micro ? 0.232 : 0.158)
                    .stroke(Color.honey,style:StrokeStyle(lineWidth:d*(micro ? 0.113 : 0.034),lineCap:.round))
                    .frame(width:d*(micro ? 0.744 : 0.874))
            }.rotationEffect(.degrees(ring))
            if !micro {
                Circle().fill(Color.trench).frame(width:d*0.606)
                Circle().strokeBorder(Color.honey,lineWidth:d*0.01).frame(width:d*0.603)
                Mineral(jade:true).clipShape(Circle()).frame(width:d*0.55,height:d*0.55)
                    .overlay(Circle().fill(Color.trench.opacity(0.46)))
                    .overlay(Circle().strokeBorder(Color(0x86c8a1),lineWidth:d*0.007))
            }
            if let number, let value {
                if micro {
                    if d >= 10.5 {
                        NumberStone(value:number).frame(width:d*0.60,height:d*0.49)
                    } else {
                        Rectangle().fill(Color.honey).frame(width:d*0.27,height:d*0.27).rotationEffect(.degrees(45))
                    }
                } else if small {
                    NumberStone(value:number).frame(width:d*0.426,height:d*0.34)
                } else {
                    VStack(spacing:3) {
                        Text(left ? "TZOLK’IN" : "HAAB’").font(.system(size:12,weight:.bold)).tracking(1.35).foregroundStyle(Color.honey)
                        NumberStone(value:number).frame(width:46,height:34)
                        Text(left ? value.tzolkin : value.haab)
                            .font(.system(size:17,weight:.bold,design:.serif))
                            .foregroundStyle(Color.ivory).lineLimit(1).minimumScaleFactor(0.83).frame(width:d*0.46)
                    }
                }
            }
            if !small {
                RoundedRectangle(cornerRadius:6).strokeBorder(Color.honey,lineWidth:2.3)
                    .frame(width:d*0.111,height:d*0.13).offset(y:-d*0.375)
                Path { p in
                    p.move(to:CGPoint(x:d*0.451,y:-d*0.047))
                    p.addLine(to:CGPoint(x:d*0.549,y:-d*0.047))
                    p.addLine(to:CGPoint(x:d*0.5,y:d*0.052))
                    p.closeSubpath()
                }.fill(Color.honey).shadow(color:.trench,radius:1,y:2)
            }
        }.frame(width:d,height:d)
    }
}

struct Angles: Equatable {
    var gear: Double
    var sign: Double
    var month: Double
    init(_ v: Maya?) {
        gear = Double(v?.sign ?? 0)*18
        sign = Double((20-(v?.sign ?? 0))%20)*18
        month = Double(v?.month ?? 0)*360/19
    }
    func advancing(to next: Angles) -> Angles {
        func move(_ a:Double,_ b:Double) -> Double {
            let diff = (b-a).truncatingRemainder(dividingBy:360)
            return a + 360 + (diff < -0.00001 ? diff+360 : max(diff,0))
        }
        var end = self
        end.gear = move(gear,next.gear)
        end.sign = move(sign,next.sign)
        end.month = move(month,next.month)
        return end
    }
}

struct Wheels: View {
    let value: Maya?
    var small = false
    var hover = false
    var enabled = true
    var selection: CivilDay? = nil
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var current: Angles?
    @State private var sequence = 0
    var body: some View {
        let a = current ?? Angles(value)
        GeometryReader { geo in
            let d = min(geo.size.width/(small ? 2.21 : 2.16),geo.size.height/1.15)
            HStack(spacing:0) {
                Wheel(diameter:d,left:true,teeth:a.gear,ring:a.sign,value:value,small:small)
                Wheel(diameter:d,left:false,teeth:-a.gear,ring:-a.month,value:value,small:small)
            }.shadow(color:.black.opacity(0.54),radius:d*0.018,y:d*0.025)
            .frame(width:geo.size.width,height:geo.size.height)
        }
        .onAppear { current = Angles(value) }
        .onDisappear { sequence &+= 1; current = nil }
        .onChange(of:value?.days) { old, new in turn(click:old != nil && new != nil) }
        .onChange(of:selection) { _,_ in if small { turn(click:false) } }
        .onChange(of:hover) { _, on in if on { turn(click:false) } }
        .onChange(of:reduced) { _, flag in if flag { turn(click:false) } }
    }
    private func turn(click: Bool) {
        sequence &+= 1
        let id = sequence
        let target = Angles(value)
        guard enabled, !reduced, value != nil, let current else { self.current = target; return }
        let end = current.advancing(to:target)
        var overshoot = end
        overshoot.gear += 4
        overshoot.sign += 4
        overshoot.month += 4
        withAnimation(.timingCurve(0.30,0.08,0.2,1,duration:0.8)) {
            self.current = overshoot
        } completion: {
            guard id == sequence else { return }
            withAnimation(.easeOut(duration:0.1)) { self.current = end } completion: {
                if id == sequence && !small && click { Task { @MainActor in Detent.click() } }
            }
        }
    }
}
