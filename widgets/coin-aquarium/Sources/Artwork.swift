import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
    }
    static let ink = Color(0x083459)
    static let ocean = Color(0x036e94)
    static let foam = Color(0xf5fffc)
    static let aqua = Color(0xcef6ef)
}
extension Font {
    static func round(_ n: CGFloat, _ w: Font.Weight = .bold) -> Font { .system(size:n,weight:w,design:.rounded) }
}

private func oval(_ x: Double,_ y: Double,_ w: Double,_ h: Double) -> Path {
    Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
}
private func curve(_ x:Double, _ y:Double, _ points: [Double]) -> Path {
    var p = Path()
    p.move(to:CGPoint(x:x,y:y))
    for i in stride(from:0,to:points.count,by:6) {
        p.addCurve(to:CGPoint(x:points[i+4],y:points[i+5]),control1:CGPoint(x:points[i],y:points[i+1]),control2:CGPoint(x:points[i+2],y:points[i+3]))
    }
    return p
}
private func blend(_ a: Color,_ b: Color,_ y:Double,_ end:Double) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:[a,b]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:end))
}

struct Swimmer: View {
    var index: Int
    var time: Double
    var left = false
    static let palettes: [[Int]] = [
        [0xffde44,0xff8021,0xef481c,0xfff9d6],
        [0xdab0ff,0x9560f6,0x573ad9,0xffdcf9],
        [0x91ffe3,0x12d6ac,0x008c96,0xe9ff81],
        [0xffa49a,0xff5477,0xcf2461,0xffe1cf],
        [0xfffa7c,0xffca26,0xf78916,0x164578]
    ]
    var body: some View {
        Canvas { g,s in
            let c = Self.palettes[index % 5].map { Color($0) }
            let wave = sin(time*3.8 + Double(index)*2)
            let scale = min(s.width / 120,s.height / 84)
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:left ? -scale : scale,y:scale)
            g.rotate(by:.degrees(2.6 * wave))
            g.translateBy(x:-60,y:-42)
            var tail = g
            tail.translateBy(x:39,y:44)
            tail.scaleBy(x:0.91 + 0.09*wave,y:1)
            tail.rotate(by:.degrees(wave*8))
            tail.translateBy(x:-39,y:-44)
            let fan = curve(43,44,[18,22,0,13,8,36, 13,48,0,70,16,65, 25,62,34,53,43,44])
            tail.fill(fan,with:blend(c[0],c[2],25,64))
            tail.fill(curve(37,44,[25,41,21,34,13,32, 18,39,24,43,37,44]),with:.color(c[3].opacity(0.52)))
            g.fill(curve(46,23,[49,6,75,-1,81,13, 87,24,80,30,71,33]),with:blend(c[1],c[2],6,24))
            g.fill(curve(48,60,[44,82,73,83,76,65]),with:.color(c[2]))
            let body = curve(26,44,[40,18,67,9,90,18, 113,26,121,50,105,61, 84,78,44,72,26,44])
            g.fill(body,with:blend(c[0],c[1],17,57))
            var clipped = g
            clipped.clip(to:body)
            clipped.fill(oval(33,53,90,34),with:.color(Color.white.opacity(0.24)))
            switch index % 5 {
            case 0,4:
                for x in [45.0,71.0] {
                    let stripe = curve(x,12,[x-16,27,x-16,59,x,75, x+6,76,x+12,74,x+14,73, x-3,48,x+3,30,x+14,12])
                    clipped.fill(stripe,with:.color(c[3].opacity(0.94)))
                }
            case 1:
                for i in 0..<3 {
                    let x = 41.0 + Double(i)*15
                    clipped.fill(curve(x,13,[x-2,29,x+5,47,x+10,37, x+14,31,x+14,20,x+13,12]),with:.color(c[2].opacity(0.65)))
                }
                clipped.fill(curve(27,45,[48,40,52,50,82,47, 58,55,40,47,28,50]),with:.color(c[3]))
            case 2:
                for (x,y) in [(42.0,37.0),(54,29),(64,39),(72,26),(38,48)] {
                    clipped.fill(oval(x-4,y-4,8,8),with:.color(c[3]))
                }
            default:
                clipped.fill(curve(27,44,[42,19,66,60,81,31, 77,61,51,38,30,51]),with:.color(c[3]))
                clipped.fill(curve(46,15,[40,35,73,34,82,11]),with:.color(c[2].opacity(0.45)))
            }
            g.fill(curve(69,49,[57,43,41,52,50,59+wave*2, 58,66+wave,70,56,69,49]),with:blend(c[1],c[2],46,60))
            g.fill(curve(57,23,[63,18,79,17,84,21, 86,25,58,27,57,23]),with:.color(.white.opacity(0.46)))
            g.fill(oval(80,28,23,25),with:.color(.white))
            g.fill(oval(86,31,15,19),with:.color(Color(0x102553)))
            g.fill(oval(89,33,6,6),with:.color(.white))
            g.fill(oval(96,43,2.6,2.6),with:.color(.white))
            g.fill(oval(77,52,11,5.5),with:.color(Color(0xff6679).opacity(0.75)))
            g.stroke(curve(97,55,[99,60,105,60,108,54]),with:.color(.ink),style:StrokeStyle(lineWidth:2.4,lineCap:.round))
        }
        .allowsHitTesting(false)
    }
}

struct Bubbles: View {
    let time: Double
    var tiny = false
    var body: some View {
        Canvas { g,s in
            for n in 0..<(tiny ? 3 : 24) {
                let i = Double(n)
                let r = (tiny ? min(0.47,s.width/85) : 1) * (2.1 + (i*7.7).truncatingRemainder(dividingBy:5))
                let base = tiny ? (n == 0 ? 0.13 : 0.88) : (i*0.382+0.04).truncatingRemainder(dividingBy:1)
                let life = (0.32 + i*0.43 + time*(0.044+Double(n%3)*0.009)).truncatingRemainder(dividingBy:1)
                let x = s.width * base + sin(time*0.8 + i) * (tiny ? 1.5 : 5)
                let y = s.height*(1-life)
                g.opacity = min(1, min(life,1-life)*8)
                g.fill(oval(x-r,y-r,2*r,2*r),with:.color(.white.opacity(0.13)))
                g.stroke(oval(x-r,y-r,2*r,2*r),with:.color(.white.opacity(0.54)),lineWidth:tiny ? 0.7 : 1.05)
                g.fill(oval(x-r*0.62,y-r*0.74,r*0.62,r*0.62),with:.color(.white.opacity(0.91)))
            }
        }.allowsHitTesting(false)
    }
}

struct Reef: View {
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/540,y:s.height/280)
            g.fill(Path(CGRect(x:0,y:0,width:540,height:280)),with:blend(Color(0x60efef),Color(0x037bcc),0,280))
            for (x,w) in [(38.0,18.0),(80,64),(189,27),(350,72),(440,20),(524,48)] {
                var p = Path()
                p.move(to:CGPoint(x:x,y:0))
                p.addLine(to:CGPoint(x:x+w,y:0))
                p.addLine(to:CGPoint(x:x-70,y:240))
                p.addLine(to:CGPoint(x:x-100-w,y:240))
                g.fill(p,with:blend(.white.opacity(0.28),.white.opacity(0),0,220))
            }
            g.fill(curve(0,13,[65,39,103,-12,184,12, 270,42,307,-3,379,11, 459,33,500,0,540,14, 540,0,540,0,540,0, 350,0,110,0,0,0]),with:.color(Color(0xbaf9f4)))
            g.fill(curve(0,14,[89,-4,106,36,205,12, 278,-7,335,29,411,13, 470,0,518,21,540,23, 540,0,540,0,540,0, 350,0,110,0,0,0]),with:.color(.white.opacity(0.37)))
            for i in 0..<27 {
                let x = Double(i)*22 - 14
                let h = 33 + 41*abs(sin(Double(i)*1.83))
                g.fill(oval(x-25,269-h,64,h*2),with:.color(Color(0x0e8ec3).opacity(0.45)))
            }
            g.fill(curve(0,232,[96,227,190,286,341,240, 420,222,450,226,540,232, 540,250,540,260,540,280, 360,280,180,280,0,280]),with:.color(Color(0x48c4d2)))
            for side in 0...1 {
                var a = g
                if side == 1 { a.translateBy(x:540,y:0); a.scaleBy(x:-1,y:1) }
                for i in 0..<8 {
                    let x = Double(i*13)-5
                    let y = 151 + Double((i*43+side*23)%71) + x*0.42
                    let leaf = curve(x,262,[x-35,211,x+18,y+50,x-8,y, x+31,y+29,x-3,235,x+13,265])
                    a.fill(leaf,with:blend(Color([0x85f6a8,0x2ae6c2,0x23c9ad][i%3]),Color(0x007f9c),y,258))
                }
                a.translateBy(x:side == 1 ? 70 : 28,y:side == 1 ? 13 : 0)
                let coral = curve(30,255,[33,228,15,217,21,194])
                var p = coral
                p.addPath(curve(28,229,[10,226,5,220,6,208]))
                p.addPath(curve(29,237,[30,221,49,232,47,209]))
                p.addPath(curve(23,217,[22,206,35,211,34,201]))
                a.stroke(p,with:blend(Color(0xffab83),Color(0xf95377),194,248),style:StrokeStyle(lineWidth:9,lineCap:.round))
            }
            g.fill(curve(0,242,[112,233,158,261,254,256, 389,249,437,232,540,246, 540,258,540,275,540,280, 350,280,190,280,0,280]),with:blend(Color(0xffec98),Color(0xffb967),242,280))
            g.fill(curve(0,266,[169,222,327,291,540,250, 540,260,540,270,540,280, 360,280,180,280,0,280]),with:.color(Color(0xffdf8a)))
            for i in 0..<39 {
                let x = Double((i*161)%540)
                let y = 259 + Double((i*47)%19)
                g.fill(oval(x,y,Double(3+i%6),3),with:.color(i%2 == 0 ? Color(0xed9c50) : Color(0xfff4b7)))
            }
            for (x,y,r) in [(114.0,257.0,14.0),(467,260,10)] {
                var p = Path()
                for i in 0...10 {
                    let angle = Double(i)*Double.pi/5-1.3
                    let radius = i%2 == 0 ? r : r*0.46
                    let point = CGPoint(x:x+cos(angle)*radius,y:y+sin(angle)*radius*0.78)
                    if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                g.fill(p,with:.color(Color(0xff7560)))
                g.stroke(p,with:.color(Color(0xff7560)),style:StrokeStyle(lineWidth:3,lineJoin:.round))
                g.fill(oval(x-2,y-2,4,4),with:.color(Color(0xffdb8b)))
            }
        }
    }
}

enum Swim {
    static func width(_ cap: Double?, maximum: Double) -> Double {
        guard let cap, cap > 0, maximum > 0 else { return 59 }
        return 49 + 45 * pow(min(1,cap/maximum),0.26)
    }
    // One slow stroke from mid-water toward the day's level, followed by a gentle glide back.
    static func offset(_ percent: Double?, time: Double, lane: Int) -> CGSize {
        let phase = time*0.42 + Double(lane)*1.43
        let change = percent ?? 0
        let direction = change == 0 ? 0.0 : change > 0 ? -1.0 : 1.0
        let depth = 28 + min(abs(change)*8,31)
        let y = direction * depth * (0.84 + 0.16*sin(phase-0.6)) + 3*sin(phase*1.6)
        return CGSize(width:6*sin(phase*0.62),height:y)
    }
}
