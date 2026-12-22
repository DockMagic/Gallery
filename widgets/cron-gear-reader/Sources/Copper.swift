import SwiftUI
import AVFoundation
import DockMagicKit

extension Color {
    init(_ hex: Int) {
        self.init(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
    }
    static let ink = Color(0x081517)
    static let cream = Color(0xffedce)
    static let peach = Color(0xffbc83)
    static let patina = Color(0x87dfcd)
    static let mist = Color(0xb2c6c4)
    static let brass = Color(0xb87045)
}
let metal = LinearGradient(colors: [Color(0xffda9b), Color(0xa65831), Color(0xffbf83), Color(0x683018)], startPoint: .topLeading, endPoint: .bottomTrailing)
let enamel = LinearGradient(colors: [Color(0x20393b), Color(0x102326), Color(0x0d1c20)], startPoint: .topLeading, endPoint: .bottomTrailing)

struct Screw: View {
    var body: some View {
        Circle().fill(metal).overlay(Capsule().fill(Color(0x582b18)).frame(width:6,height:1.5).rotationEffect(.degrees(-38)))
            .frame(width:9,height:9).shadow(color:.black,radius:1,y:1)
    }
}

struct Wheel: View, Animatable {
    var turns: Double = 0
    var alternate = false
    var small = false
    var animatableData: Double {
        get { turns }
        set { turns = newValue }
    }
    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width,size.height) / 112
            ctx.translateBy(x:size.width/2, y:size.height/2)
            ctx.scaleBy(x:scale,y:scale)
            let teeth = small ? 10 : 16
            let pitch = 2 * Double.pi / Double(teeth)
            let angle = (turns + (alternate ? 0.5 : 0)) * pitch
            func point(_ radius: Double,_ a: Double) -> CGPoint { CGPoint(x: cos(a)*radius,y: sin(a)*radius) }
            func ring(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x:-r,y:-r,width:2*r,height:2*r)) }
            func sheen(_ colors: [Int]) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map { Color($0) }), startPoint:CGPoint(x:-23,y:-50), endPoint:CGPoint(x:23,y:50))
            }
            let copper = sheen(alternate ? [0xffdfa5,0xeeae65,0x9f5525,0xffcb80,0xb36734] : [0xffc28f,0xd67c45,0x88391b,0xf8a163,0xb85c2c])
            let edge = sheen([0xffebc1,0xeb9452,0xffda9e,0x6e341c,0x592615])
            var cog = Path()
            let root: Double = small ? 39 : 45
            let profile: [(Double,Double)] = [(-0.5,root),(-0.31,root),(-0.24,root+1),(-0.17,54),(-0.12,55),(0.12,55),(0.17,54),(0.24,root+1),(0.31,root)]
            for i in 0..<teeth {
                for (fraction,r) in profile {
                    let p = point(r, angle + (Double(i)+fraction)*pitch)
                    if cog.isEmpty { cog.move(to:p) } else { cog.addLine(to:p) }
                }
            }
            cog.closeSubpath()
            var drop = ctx
            drop.translateBy(x:0,y:small ? 3 : 2)
            drop.fill(cog,with:.color(Color(0x48200f)))
            ctx.fill(cog,with:copper)
            ctx.stroke(cog,with:edge,lineWidth:small ? 3 : 1.4)
            if small {
                ctx.fill(ring(27),with:.color(.ink))
                ctx.stroke(ring(27),with:edge,lineWidth:3)
                ctx.fill(ring(14),with:edge)
                return
            }
            ctx.stroke(ring(42),with:.color(Color(0x783311)),lineWidth:1)
            ctx.stroke(ring(41),with:edge,lineWidth:1)
            ctx.stroke(ring(39),with:.color(.black.opacity(0.32)),lineWidth:0.8)
            for i in 0..<48 {
                let a = angle + Double(i) * pitch / 3
                if i % 6 == 0 {
                    let p = point(34,a)
                    let hole = Path(ellipseIn:CGRect(x:p.x-3.8,y:p.y-3.8,width:7.6,height:7.6))
                    ctx.fill(hole,with:.color(.ink))
                    ctx.stroke(hole,with:edge,lineWidth:1.2)
                } else {
                    var tick = Path()
                    tick.move(to:point(i % 3 == 0 ? 31 : 34,a))
                    tick.addLine(to:point(37,a))
                    ctx.stroke(tick,with:.color(Color(0x723417)),lineWidth:1.1)
                }
            }
            ctx.fill(ring(29),with:sheen([0x552512,0x80441e,0xffc083]))
            ctx.fill(ring(27),with:sheen([0xffe2b2,0xffad71,0xc9713b]))
            ctx.fill(ring(24.8),with:sheen([0x060e0e,0x0e1c1c,0x274241]))
        }.aspectRatio(1,contentMode:.fit)
    }
}

struct GearPair: View {
    let engaged: Bool
    var body: some View {
        GeometryReader { g in
            let d = min(g.size.width,g.size.height)
            ZStack(alignment:.topLeading) {
                Wheel(turns:engaged ? 1 : 0,small:true).frame(width:d*0.77,height:d*0.77).offset(y:d*0.21)
                Wheel(turns:engaged ? -1 : 0,alternate:true,small:true).frame(width:d*0.45,height:d*0.45).offset(x:d*0.55)
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}

final class Detent {
    static let shared = Detent()
    private let player: AVAudioPlayer?
    private init() {
        // A short, damped double strike synthesized once on the first turn.
        let length = 1728
        var wav = Data()
        func tag(_ s: String) { wav.append(contentsOf:s.utf8) }
        func word(_ n: Int) { wav.append(UInt8(n & 255)); wav.append(UInt8((n >> 8) & 255)) }
        func long(_ n: Int) { word(n); word(n >> 16) }
        tag("RIFF"); long(36 + 2*length); tag("WAVEfmt "); long(16)
        word(1); word(1); long(48000); long(96000); word(2); word(16); tag("data"); long(2*length)
        func strike(_ t: Double) -> Double {
            if t < 0 { return 0 }
            return exp(-215*t) * (sin(8200*t) + 0.42*sin(18900*t) + 0.5*sin(3350*t))
        }
        for i in 0..<length {
            let t = Double(i)/48000
            word(Int(4900*(strike(t)+0.5*strike(t-0.009))))
        }
        player = try? AVAudioPlayer(data:wav)
        player?.prepareToPlay()
    }
    func click() {
        player?.currentTime = 0
        player?.play()
    }
}
