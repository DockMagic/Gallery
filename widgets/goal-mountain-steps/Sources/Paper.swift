import SwiftUI

extension Color {
    init(paper rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    static let ink = Color(paper: 0x322842)
    static let plum = Color(paper: 0x675975)
    static let parchment = Color(paper: 0xfff9ef)
    static let vermilion = Color(paper: 0xb8422e)
}

// The points in the paper illustration are in a 420 × 180 design space.
private struct Cutouts {
    var g: GraphicsContext

    func layer(_ path: Path, _ rgb: Int, _ depth: CGFloat = 0) {
        var context = g
        if depth > 0 {
            context.addFilter(.shadow(color: Color(paper: 0x411834).opacity(0.28), radius: depth, x: -depth * 0.45, y: depth))
        }
        context.fill(path, with: .color(Color(paper: rgb)))
    }
    func cut(_ xy: [CGFloat], _ color: Int, _ depth: CGFloat = 0) {
        var path = Path()
        for i in stride(from: 0, to: xy.count, by: 2) {
            let p = CGPoint(x: xy[i], y: xy[i+1])
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        layer(path, color, depth)
    }
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Int, _ depth: CGFloat = 0) {
        layer(Path(ellipseIn: CGRect(x: x-r, y: y-r, width: r*2, height: r*2)), color, depth)
    }
    func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: Int) {
        var p = Path()
        func pt(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x:x+a*s, y:y+b*s) }
        p.move(to: pt(0,0))
        p.addQuadCurve(to: pt(18,-6), control: pt(4,-8))
        p.addCurve(to: pt(59,-12), control1: pt(22,-25), control2: pt(51,-31))
        p.addQuadCurve(to: pt(80,-6), control: pt(75,-18))
        p.addQuadCurve(to: pt(99,0), control: pt(95,-7))
        p.closeSubpath()
        layer(p, color, 2)
    }
    func fir(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ color: Int) {
        var p = Path()
        for i in 0..<4 {
            let a = CGFloat(i)
            let w = h*(0.09+a*0.032)
            let b = y - h*(0.63-0.19*a)
            p.move(to: CGPoint(x:x-w,y:b))
            p.addLine(to: CGPoint(x:x,y:b-h*(0.37+a*0.03)))
            p.addLine(to: CGPoint(x:x+w,y:b))
            p.closeSubpath()
        }
        p.addRect(CGRect(x:x-h*0.025,y:y-h*0.25,width:h*0.05,height:h*0.28))
        layer(p,color)
    }
    func flag(_ p: CGPoint, scale: CGFloat) {
        var ctx = g
        ctx.translateBy(x:p.x,y:p.y)
        ctx.scaleBy(x:scale,y:scale)
        let f = Cutouts(g:ctx)
        f.cut([-1.2,1, -1.2,-26, 1.2,-26, 1.2,1],0x38233d,0.6)
        f.cut([0,-25, 21,-25, 16,-19, 21,-13, 0,-13],0xfff4d2,1.8)
        f.cut([0,-24, 19,-24, 14.5,-19, 19,-14, 0,-14],0xf14332)
        f.cut([0,-24, 6,-24, 0,-14],0xc33532)
        f.circle(0,-26,1.6,0x452943)
    }
    func landscape() {
        g.fill(Path(CGRect(x:0,y:0,width:420,height:180)),with:.linearGradient(
            Gradient(colors:[Color(paper:0xf59b97),Color(paper:0xffcd99),Color(paper:0xffe4b2)]),
            startPoint:.zero,endPoint:CGPoint(x:0,y:112)))
        circle(92,66,36,0xffe4a1,3)
        circle(92,66,32,0xfff5cf)
        cloud(-29,49,0.87,0xffefd1)
        cloud(131,32,0.53,0xffdebd)
        cloud(377,36,0.73,0xffedd2)
        for (x,y,s): (CGFloat,CGFloat,CGFloat) in [(169,56,1),(191,49,0.72),(204,58,0.55)] {
            cut([x-8*s,y-3*s,x,y,x+7*s,y-5*s,x+1*s,y+2*s,x,y+3*s],0x794258)
        }
        cut([-5,84,34,67,68,92,115,77,132,84,156,69,203,94,251,65,303,96,367,64,389,76,425,51,425,186,-5,186],0xf2967c,3)
        cut([-5,76,27,102,51,94,97,112,139,91,149,93,178,74,221,105,250,91,325,118,396,80,425,94,425,186,-5,186],0xc76e74,3)
        cut([112,110,178,74,145,107,152,97],0xffc39b)
        cut([-4,96,40,112,69,109,119,130,172,117,227,130,367,108,425,86,425,185,-4,185],0x985878,4)
        // Folded ridgeline and alpenglow.
        cut([48,184,151,129,191,113,234,79,244,80,282,55,292,56,318,38,341,56,347,65,378,85,426,107,426,186],0x744f78,4)
        cut([48,184,151,129,191,113,234,79,244,80,282,55,292,56,318,38,283,89,254,104,198,145],0xe58979)
        cut([84,180,211,116,240,106,201,143],0xb76579)
        cut([318,38,310,84,327,100,315,125,356,183,413,182,354,128,347,90],0x573f68)
        cut([318,38,341,56,347,65,378,85,395,93,351,80,344,74,342,84,325,60,320,68,309,56,286,78,288,68,254,84,239,97,242,86,211,101,234,79,244,80,282,55,292,56],0xffe9cb,1.6)
        cut([318,38,341,56,347,65,378,85,395,93,351,80,344,74,342,84,325,60,320,68,309,56],0xefada7)
        cut([318,38,324,59,317,54,312,55],0xfff6df)
        cut([0,186,171,150,209,139,258,114,279,112,300,102,326,122,359,139,425,147,425,185],0x5b456e,3)
        cut([0,134,38,141,83,150,137,170,158,185,0,185],0x533c64,3)
        for i in 0..<17 {
            let x = CGFloat(i)*6
            fir(x,139+x*0.23,CGFloat((i*17)%19)+12,0x533c64)
        }
        cut([185,185,262,157,302,153,365,122,424,104,424,185],0x44355b,4)
        for i in 0..<16 {
            let x = CGFloat(i)*8
            fir(310+x,155-x*0.41,CGFloat((i*13)%23)+12,0x44355b)
        }
        cut([-4,146,43,154,102,178,138,185,-4,185],0x2c2847,4)
        cut([240,184,335,162,397,138,425,126,425,185],0x2c2847,4)
        for (x,y,h): (CGFloat,CGFloat,CGFloat) in [(7,157,36),(25,158,62),(46,166,37),(65,174,48),(80,178,20),(309,176,22),(340,172,42),(366,161,61),(386,156,39),(405,153,74),(419,144,44)] {
            fir(x,y,h,0x2c2847)
        }
    }
}

struct Trail: View {
    let progress: CGFloat
    let wind: CGFloat
    let camps: [Bool]
    var body: some View {
        ZStack {
            Canvas { ctx,size in
                ctx.scaleBy(x:size.width/420,y:size.height/180)
                Cutouts(g:ctx).landscape()
            }
            Footpath(progress:progress,wind:wind,camps:camps)
        }.clipShape(RoundedRectangle(cornerRadius:16,style:.continuous))
    }
}

struct Footpath: View, Animatable {
    var progress: CGFloat
    var wind: CGFloat
    let camps: [Bool]
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(progress,wind) }
        set { progress = newValue.first; wind = newValue.second }
    }
    // Rounded switchbacks, shared by the footpath, tents and flag.
    static let points: [CGPoint] = {
        let knots: [CGPoint] = [.init(x:117,y:171),.init(x:280,y:137),.init(x:203,y:121),
                                .init(x:319,y:96),.init(x:260,y:83),.init(x:318,y:38)]
        var list = [CGPoint]()
        for i in 0..<(knots.count-1) {
            let a = knots[i], b = knots[i+1]
            for j in 0..<40 {
                let t = CGFloat(j)/40
                let u = (1-cos(t * .pi))/2
                list.append(CGPoint(x:a.x+(b.x-a.x)*u,y:a.y+(b.y-a.y)*t))
            }
        }
        return list + [knots.last!]
    }()
    var body: some View {
        Canvas { ctx,size in
            ctx.scaleBy(x:size.width/420,y:size.height/180)
            let art = Cutouts(g:ctx)
            func position(_ f: CGFloat) -> CGPoint {
                let t = max(0,min(200,f*200))
                let i = min(199,Int(t))
                let a = Self.points[i], b = Self.points[i+1]
                let u = t-CGFloat(i)
                return CGPoint(x:a.x+(b.x-a.x)*u,y:a.y+(b.y-a.y)*u)
            }
            var route = Path()
            route.addLines(Self.points)
            ctx.stroke(route,with:.color(.ink.opacity(0.34)),style:StrokeStyle(lineWidth:3.8,lineCap:.round))
            ctx.stroke(route,with:.color(.parchment),style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[2,5]))
            ctx.stroke(route.trimmedPath(from:0,to:routeFraction(progress)),with:.color(Color(paper:0xffcf6a)),style:StrokeStyle(lineWidth:3,lineCap:.round))
            for i in camps.indices {
                let p = position(CGFloat(i+1)/CGFloat(camps.count))
                let color = camps[i] ? 0xffbf52 : 0xffefcf
                if camps.count > 8 {
                    art.circle(p.x,p.y,camps.count > 18 ? 2 : 3,color,1)
                } else {
                    let x = p.x, y = p.y
                    art.cut([x-10,y+2,x-3,y-10,x+6,y-9,x+12,y+2],0x452942,1.7)
                    art.cut([x-9,y+1,x-3,y-9,x+5,y-8,x+10,y+1],color)
                    art.cut([x-3,y-9,x+4,y+1,x+10,y+1,x+5,y-8],camps[i] ? 0xee6940 : 0xd99a85)
                    art.cut([x-6,y+1,x-3,y-5,x,y+1],0x572f44)
                }
            }
            art.cloud(56-wind*46,116-wind*5,0.91,0xffe3c3)
            art.cloud(335+wind*42,89-wind*5,0.8,0xffefd5)
            let p = position(progress)
            art.flag(p,scale:1.05)
        }
    }
    // TrimmedPath measures length, while progress is the fraction of switchbacks.
    static let lengths: [CGFloat] = {
        var sums: [CGFloat] = [0]
        for (a,b) in zip(points,points.dropFirst()) { sums.append(sums.last! + hypot(b.x-a.x,b.y-a.y)) }
        return sums
    }()
    func routeFraction(_ fraction: CGFloat) -> CGFloat {
        let t = max(0,min(200,fraction*200))
        let i = min(199,Int(t))
        let u = t-CGFloat(i)
        return (Self.lengths[i]*(1-u) + Self.lengths[i+1]*u)/Self.lengths.last!
    }
}

struct Ridge: View {
    var body: some View {
        Canvas { context, size in
            let s = min(size.width/80,size.height/60)
            context.translateBy(x:size.width-80*s,y:size.height-60*s)
            context.scaleBy(x:s,y:s)
            let a = Cutouts(g:context)
            a.circle(25,26,12,0xfff3bb,1.4)
            a.cut([4,60,26,35,35,40,66,21,82,34,82,62],0xec8f80,1.6)
            a.cut([0,61,27,37,33,36,50,17,62,30,66,31,82,46,82,61],0x73507a,2)
            a.cut([0,61,27,37,33,36,50,17,39,43,25,51,20,61],0xbb6676)
            a.cut([24,40,33,36,50,17,62,30,66,31,73,38,59,33,60,38,50,29,42,39,43,32,36,39],0xffefd9,0.8)
            a.cut([6,61,38,49,64,45,82,35,82,62],0x423559,1.6)
            a.fir(70,53,21,0x372d4f)
            a.fir(60,54,14,0x372d4f)
            a.flag(CGPoint(x:50,y:18),scale:0.55)
        }
    }
}
