import SwiftUI
import DockMagicKit

extension Color {
    init(ink n: Int) {
        self.init(red:Double(n >> 16 & 255)/255,green:Double(n >> 8 & 255)/255,blue:Double(n & 255)/255)
    }
    static let paper = Color(ink:0xffefcd)
    static let navy = Color(ink:0x123439)
    static let rust = Color(ink:0xaa4028)
    static let ivory = Color(ink:0xfff6dc)
    static let muted = Color(ink:0xb1c9be)
}
func serif(_ size: CGFloat, _ bold: Bool = false) -> Font {
    .custom(bold ? "Georgia-Bold" : "Georgia", size:size)
}
struct Dice {
    var seed: UInt64
    mutating func next(_ n: CGFloat = 1) -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 32) / 4294967296 * n
    }
}

// A small set of ink plates shared by the Dock, the card and the postage stamp.
struct CityPrint: View {
    let place: Place?
    let night: Bool
    let sky: Sky
    var miniature = false
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            guard w > 0 && h > 0 else { return }
            let sx = w/360, sy = h/190
            ctx.scaleBy(x:sx,y:sy)
            let storm = sky.wet || sky == .snow || sky == .fog || sky == .cloudy
            let top = Color(ink:night ? 0x101e40 : storm ? 0x83b3ba : 0x50bbc1)
            let horizon = Color(ink:night ? 0xbb7480 : storm ? 0xf6dac1 : 0xffde9b)
            let far = Color(ink:night ? 0x64587b : 0x70a69c)
            let mid = Color(ink:night ? 0x364369 : 0x30767a)
            let dark = Color(ink:night ? 0x101e37 : 0x103e46)
            let roof = Color(ink:night ? 0x6e4149 : 0xc75330)
            let lamp = Color(ink:0xffce77)
            let cream = Color(ink:0xffefc2)
            var rng = Dice(seed:UInt64(truncatingIfNeeded:place?.id ?? 27))
            func rect(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ color:Color) {
                ctx.fill(Path(CGRect(x:x,y:y,width:a,height:b)),with:.color(color))
            }
            func oval(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat,_ color:Color) {
                ctx.fill(Path(ellipseIn:CGRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2)),with:.color(color))
            }
            func poly(_ coords:[CGFloat],_ color:Color) {
                var p = Path()
                p.move(to:CGPoint(x:coords[0],y:coords[1]))
                for i in stride(from:2,to:coords.count,by:2) { p.addLine(to:CGPoint(x:coords[i],y:coords[i+1])) }
                p.closeSubpath()
                ctx.fill(p,with:.color(color))
            }
            func line(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ weight:CGFloat,_ color:Color) {
                var p = Path()
                p.move(to:CGPoint(x:x,y:y))
                p.addLine(to:CGPoint(x:a,y:b))
                ctx.stroke(p,with:.color(color),lineWidth:weight)
            }
            ctx.fill(Path(CGRect(x:0,y:0,width:360,height:190)),with:.linearGradient(Gradient(colors:[top,horizon]),startPoint:.zero,endPoint:CGPoint(x:0,y:130)))
            if night {
                for _ in 0..<(miniature ? 10 : 64) {
                    let x = rng.next(360), y = rng.next(95), r = 0.3+rng.next(0.8)
                    oval(x,y,r,r,cream.opacity(0.8))
                }
            }
            let sun: CGFloat = miniature ? 275 : 272
            let r: CGFloat = (miniature ? 29 : 35) * min(1,sy/sx)
            let ry = r*sx/sy
            for j in 0..<3 {
                let scale: CGFloat = [1.27,1.12,1][j]
                oval(sun,57,r*scale,ry*scale,cream.opacity(j == 2 ? (storm ? 0.48 : 1) : 0.13))
            }
            if night { oval(sun-12,49,r*0.88,ry*0.88,Color(ink:0x343659)) }
            func cloud(_ x:CGFloat,_ y:CGFloat,_ k:CGFloat) {
                var p = Path()
                p.move(to:CGPoint(x:x-60*k,y:y))
                for (dx,dy) in [(-37,3),(-23,5),(-7,11),(6,14),(17,6),(26,7),(39,3),(65,0)] {
                    let end = CGPoint(x:x+CGFloat(dx)*k,y:y-CGFloat(dy)*k)
                    p.addQuadCurve(to:end,control:CGPoint(x:end.x-6*k,y:end.y-2*k))
                }
                p.closeSubpath()
                let c = night ? Color(ink:0xb5a6c0) : cream
                ctx.fill(p,with:.color(c.opacity(night ? 0.32 : 0.8)))
                rect(x-23*k,y+3,49*k,1.2,c.opacity(0.55))
            }
            cloud(344,49,1.1)
            cloud(213,72,0.88)
            cloud(52,92,1.28)
            if storm { cloud(302,34,1.5); cloud(134,84,1.32) }
            if !miniature && !storm {
                for (x,y,k):(CGFloat,CGFloat,CGFloat) in [(189,39,1),(204,30,0.72),(211,45,0.54)] {
                    poly([x-k*8,y-k*4,x-k*2,y-k*3,x,y,x+k*6,y-k*4,x+k*10,y-k*4,x+k*4,y-k,x,y+k*3],night ? cream : dark)
                }
            }
            for layer in 0...1 {
                let base: CGFloat = layer == 0 ? 98 : 117
                let tint = layer == 0 ? far : mid
                var x:CGFloat = -20
                while x < 360 {
                    let b = 12+rng.next(24), a = base+rng.next(16)
                    poly([x,a,x+b,a-8-rng.next(18),x+2*b,a,x+2*b,160,x,160],tint.opacity(0.52))
                    x += b
                }
                x = -1
                while x < 360 {
                    let b = 5+rng.next(10), a = base+12-rng.next(18)
                    rect(x,a,b+1,155-a,tint)
                    if rng.next() > 0.5 { rect(x+2,a-5,2,6,tint) }
                    if !miniature {
                        for j in 0..<3 { rect(x+2+CGFloat(j)*3,a+3,1.3,2,cream.opacity(0.42)) }
                    }
                    x += b
                }
            }
            let name = place?.name.lowercased() ?? ""
            let cc = place?.country_code ?? ""
            let x:CGFloat = 252
            func spire(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat) {
                rect(x-a,y,a*2,146-y,dark)
                rect(x-a+2,y+1,a*0.55,145-y,mid)
                poly([x-a,y,x,y-1.9*a,x+a,y],dark)
                rect(x-0.85,y-2.8*a,1.7,a*2,dark)
                for i in 0..<3 { rect(x-a+2,y+CGFloat(i)*10+4,2,4,lamp) }
            }
            if (name == "paris" && cc == "FR") || name == "tokyo" {
                let iron = name == "tokyo" ? Color(ink:0xe96534) : dark
                for side: CGFloat in [-1,1] {
                    func u(_ v:CGFloat) -> CGFloat { x+side*v }
                    poly([x,22,u(3),42,u(7),76,u(16),105,u(35),136,u(20),136,u(10),107,u(3),77,x,53],iron)
                    for j in 0..<8 {
                        let y = 75+CGFloat(j)*4, a = (y-62)*0.32
                        line(u(a),y,u(-a),y+5,1.2,iron)
                    }
                }
                rect(x-1,15,2,25,iron)
                rect(x-3,29,6,5,iron)
                rect(x-10,75,20,4,iron)
                rect(x-20,103,40,6,iron)
                var arch = Path()
                arch.move(to:CGPoint(x:x-26,y:132))
                arch.addQuadCurve(to:CGPoint(x:x+26,y:132),control:CGPoint(x:x,y:91))
                ctx.stroke(arch,with:.color(iron),lineWidth:5)
                if name == "tokyo" {
                    rect(x-1.4,10,2.8,32,cream)
                    for t in 0..<4 { rect(x-1.5,12+CGFloat(t)*8,3,4,iron) }
                    for t in 0..<6 {
                        let y = 43 + CGFloat(t)*5
                        let a = 3 + CGFloat(t)*0.52
                        line(x-a,y,x+a,y+4,1.2,iron)
                        line(x-a,y+4,x+a,y,1.2,iron)
                    }
                    rect(x-6,39,12,7,iron)
                    rect(x-6,41,12,3,lamp)
                    rect(x-13,69,26,12,iron)
                    rect(x-13,71,26,7,dark)
                    rect(x-13,72,26,3,lamp)
                    rect(x-13,76,26,1,cream)
                    for side: CGFloat in [-1,1] {
                        line(x+side*8,87,x+side*11,96,5,cream)
                        line(x+side*16,110,x+side*22,120,9,cream)
                    }
                }
            } else if name == "london" {
                spire(x,62,12)
                rect(x-15,61,30,3,dark)
                rect(x-15,86,30,3,dark)
                oval(x,75,9,9,cream)
                line(x,75,x,69,1.7,dark)
                line(x,75,x+5,78,1.7,dark)
                for j in 0..<6 { spire(164+CGFloat(j)*12,112,5) }
            } else if ["JP","CN","VN","KR","TW","TH"].contains(cc) {
                rect(x-1,24,2,110,dark)
                for j in 0..<4 {
                    let y = 50+CGFloat(j)*21, a = 19+CGFloat(j)*5
                    rect(x-a*0.6,y,1.2*a,26,roof)
                    for n in -2...2 { rect(x+CGFloat(n)*4-1,y,2,17,cream) }
                    poly([x-a-6,y-4,x-a*0.65,y-4,x,y-18,x+a*0.65,y-4,x+a+6,y-4,x+a,y+2,x-a,y+2],dark)
                }
            } else if ["IT","TR","GR","IN","RU","HU"].contains(cc) {
                spire(x-37,84,5)
                spire(x+37,84,5)
                oval(x,87,25,31,dark)
                rect(x-25,87,50,60,dark)
                rect(x-4,48,8,15,dark)
                rect(x-1,36,2,20,dark)
                rect(x-28,87,56,4,roof)
                for i in -2...2 { rect(x+CGFloat(i)*9-2,96,4,15,cream) }
            } else {
                let a = CGFloat(55)+rng.next(24)
                spire(x+38,a+27,11)
                rect(x-49,86,19,55,dark)
                rect(x-16,a,32,80,dark)
                rect(x-11,a-9,22,10,dark)
                rect(x-6,a-16,12,10,dark)
                rect(x-1,a-42,2,40,dark)
                for i in -3...3 {
                    let xx = x+CGFloat(i)*4
                    rect(xx,a+4,1.8,70,i < 0 ? far : mid)
                    if !miniature {
                        for j in 0..<7 where rng.next() < 0.4 { rect(xx,a+5+CGFloat(j)*8,2,4,lamp) }
                    }
                }
            }
            var left: CGFloat = -4
            while left < 360 {
                let b = 13+rng.next(17), y = 116+rng.next(20)
                let wall = [roof,night ? mid : cream,night ? mid : lamp,far][Int(rng.next(4))]
                rect(left,y,b+1,155-y,wall)
                rect(left+b*0.76,y,b*0.25,155-y,dark.opacity(0.44))
                poly([left-2,y+1,left+3,y-8,left+b-4,y-8,left+b+1,y+1],rng.next() < 0.46 ? dark : roof)
                rect(left+b-6,y-13,3,8,dark)
                if !miniature {
                    for i in 0..<Int(b/6) {
                        for j in 0..<3 {
                            let light = night && rng.next() > 0.35
                            rect(left+3+CGFloat(i)*5.5,y+4+CGFloat(j)*8,2.6,4.9,light ? lamp : dark)
                        }
                    }
                }
                left += b
            }
            rect(0,149,360,41,mid)
            for _ in 0..<(miniature ? 18 : 125) {
                let a = rng.next(360)
                rect(a,150+rng.next(40),3+rng.next(22),0.5+rng.next(1.4),(abs(a-sun)<24 ? lamp : far).opacity(0.7))
            }
            rect(0,145,360,9,dark)
            rect(0,144,360,1.5,cream)
            for j in 0...4 {
                let a = CGFloat(j)*80-12
                var p = Path()
                p.move(to:CGPoint(x:a,y:169))
                p.addCurve(to:CGPoint(x:a+80,y:169),control1:CGPoint(x:a+4,y:144),control2:CGPoint(x:a+76,y:144))
                p.addLine(to:CGPoint(x:a+80,y:150))
                p.addLine(to:CGPoint(x:a,y:150))
                p.closeSubpath()
                ctx.fill(p,with:.color(dark))
                rect(a-5,151,10,20,dark)
                rect(a-9,169,18,4,dark)
                rect(a-2,133,4,13,dark)
                oval(a,132,2.5,2.5,lamp)
            }
            for (a,b) in [(4,95),(15,115),(25,108),(39,137),(352,87),(339,115),(322,128)] {
                let x = CGFloat(a), y = CGFloat(b)
                oval(x,y+37,8,37,dark)
                rect(x-2,y+34,4,155-y,dark)
            }
            poly([0,147,45,153,100,190,0,190],dark)
            poly([360,143,339,160,309,180,266,190,360,190],dark)
            if !miniature {
                poly([133,174,166,174,161,179,138,179],dark)
                poly([149,153,149,173,136,173],cream)
                poly([151,158,151,173,161,173],lamp)
                if sky == .fog { for y in [82,104,122,139] { rect(0,CGFloat(y),360,7,cream.opacity(0.36)) } }
                if sky == .thunder { poly([312,47,297,73,306,71,297,93,318,63,309,66,318,47],cream) }
            }
        }.clipped().accessibilityHidden(true)
    }
}

struct Grain: View {
    static let dots: Path = {
        var rng = Dice(seed:7), p = Path()
        for _ in 0..<5400 {
            p.addRect(CGRect(x:rng.next(400),y:rng.next(270),width:0.25+rng.next(1.2),height:0.6))
        }
        return p
    }()
    var body: some View {
        Canvas { ctx,_ in
            ctx.fill(Self.dots,with:.color(.black.opacity(0.1)))
            ctx.translateBy(x:-12,y:-7)
            ctx.fill(Self.dots,with:.color(.white.opacity(0.18)))
        }.allowsHitTesting(false)
    }
}

struct Flurry: View {
    var sky: Sky
    var seconds: Double
    var body: some View {
        Canvas { ctx, size in
            var rng = Dice(seed:1234), p = Path()
            let snow = sky == .snow
            for _ in 0..<(sky == .drizzle ? 32 : 78) {
                let rate = (snow ? 12.0 : 64.0) * (1+rng.next())
                let elapsed = rng.next(300)+(seconds.truncatingRemainder(dividingBy:3600))*rate
                let y = elapsed.truncatingRemainder(dividingBy:size.height+18)-9
                let x = rng.next(size.width+30)+(snow ? sin(elapsed*0.04)*6 : -y*0.15)
                if x < size.width*0.52 && y < size.height*0.4 { continue }
                if snow {
                    let s = rng.next(2.4)+1.5
                    p.addEllipse(in:CGRect(x:x,y:y,width:s,height:s))
                } else {
                    p.move(to:CGPoint(x:x,y:y))
                    p.addLine(to:CGPoint(x:x-1.2,y:y+8))
                }
            }
            if snow { ctx.fill(p,with:.color(.ivory.opacity(0.92))) }
            else { ctx.stroke(p,with:.color(.ivory.opacity(0.7)),lineWidth:1.2) }
        }.allowsHitTesting(false)
    }
}
