import SwiftUI

func ink(_ n: Int, _ a: Double = 1) -> Color {
    Color(red: Double(n >> 16) / 255, green: Double((n >> 8) & 255) / 255,
          blue: Double(n & 255) / 255, opacity: a)
}

func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

struct Brush {
    var c: GraphicsContext
    var seed: UInt64 = 34881
    mutating func noise() -> Double {
        seed = seed &* 6364136223846793005 &+ 1
        return Double(seed >> 40) / 16777216
    }

    func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
        Path(ellipseIn: CGRect(x: x-w/2, y: y-h/2, width: w, height: h))
    }
    func dot(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
        c.fill(oval(x,y,w,h), with: .color(color))
    }
    func line(_ p: Path, _ color: Color, _ width: Double) {
        c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    func arc(_ x: Double, _ y: Double, _ u: Double, _ v: Double, _ a: Double, _ b: Double,
             _ color: Color, _ width: Double) {
        var p = Path()
        p.move(to: pt(x,y))
        p.addQuadCurve(to: pt(a,b), control: pt(u,v))
        line(p,color,width)
    }
    func wash(_ shape: Path, _ colors: [Color], _ from: CGPoint, _ to: CGPoint) {
        c.fill(shape, with: .linearGradient(Gradient(colors: colors), startPoint: from, endPoint: to))
    }
    func halo(_ x: Double, _ y: Double, _ r: Double, _ color: Color) {
        c.fill(oval(x,y,2*r,2*r), with: .radialGradient(Gradient(colors: [color,color.opacity(0)]),
                center: pt(x,y), startRadius: 0, endRadius: r))
    }

    // Local y runs from the base to the tip. Overlapping washes form the midrib.
    func blade(_ x: Double, _ y: Double, _ dx: Double, _ dy: Double, _ w: Double,
               _ dark: Int, _ light: Int, petal: Bool = false) {
        var b = self
        let length = max(0.01, hypot(dx,dy))
        b.c.translateBy(x: x, y: y)
        b.c.rotate(by: .radians(atan2(dx,-dy)))
        b.c.scaleBy(x: w, y: length)
        var p = Path()
        p.move(to: .zero)
        p.addCurve(to: pt(0,-1), control1: pt(-0.48,-0.18), control2: pt(-0.81,petal ? -1.15 : -0.59))
        p.addCurve(to: .zero, control1: pt(0.64,petal ? -1.04 : -0.73), control2: pt(0.57,-0.28))
        b.wash(p,[ink(dark,0.97),ink(light,0.78),ink(light,0.95)],pt(0.18,0),pt(-0.2,-1))
        b.c.clip(to: p)
        var shade = Path()
        shade.move(to: .zero)
        shade.addQuadCurve(to: pt(0,-1), control: pt(-0.16,-0.54))
        shade.addLine(to: pt(0.8,-1))
        shade.addLine(to: pt(0.8,0))
        b.c.fill(shade,with:.color(ink(dark,0.24)))
        b.arc(0,0,-0.14,-0.45,0,-0.97,ink(0xfff4bb,0.56),0.025)
        for j in 1...3 {
            let t = Double(j) * -0.18
            for side in [-1.0,1.0] {
                b.arc(-0.05,t,side*0.18,t-0.09,side*(petal ? 0.26 : 0.46),petal ? -0.97 : t-0.26,ink(0xffffce,0.31),0.018)
            }
        }
    }

    func flower(_ x: Double, _ y: Double, _ scale: Double, _ angle: Double) {
        var b = self
        b.c.translateBy(x: x, y: y)
        b.c.rotate(by: .radians(angle))
        b.c.scaleBy(x: scale, y: scale * 0.86)
        for i in 0..<9 {
            let a = Double(i)*2*Double.pi/9
            let r = 15.5 + sin(7*a)*1.7
            b.blade(0,0,cos(a)*r,sin(a)*r,12,0xb62951,i%3 == 0 ? 0xffb7a3 : 0xf87b89, petal:true)
        }
        b.dot(0,0,11,10,ink(0x8d4025))
        for i in 0..<18 {
            let a = Double(i)*2.4, r = sqrt(Double(i))*1.14
            b.dot(r*cos(a),r*sin(a),2.5,2.5,ink(i%3 == 0 ? 0xffef93 : 0xf4ab23))
        }
    }

    func spike(_ x: Double, _ y: Double, _ scale: Double, _ tilt: Double) {
        var b = self
        b.c.translateBy(x:x,y:y)
        b.c.rotate(by:.radians(tilt))
        b.c.scaleBy(x:scale,y:scale)
        b.arc(0,0,-2,-10,0,-31,ink(0x555586),1.4)
        for i in 0..<6 {
            let f = 1 - 0.09*Double(i), h = Double(i) * -5
            b.blade(0,h,-8*f,-11*f,8*f,0x493081,0xb795e9,petal:true)
            b.blade(0,h-1,8*f,-9*f,8*f,0x5f3897,0x916ed0,petal:true)
            b.blade(0,h,0,-9*f,6*f,0x5e42a0,0xd4adee,petal:true)
        }
    }

    func foliage(_ species: Species, _ stage: Int) {
        // The first two leaves stay low, even as the center stem sends out new branches.
        let mint = species == .mint, violet = species == .lavender
        let height = 20 + Double(min(stage,10)) * (violet ? 5.4 : 7.3)
        let top = 150 - height
        arc(90,151,80,132,92,top,ink(0x355e3a),2.5)
        arc(89,151,79,132,91,top,ink(0xc1cc61),0.8)
        if stage >= 3 {
            for side in [-1.0,1.0] {
                let f = min(1,Double(stage-2)/6)
                let tx = 88+side*31*f
                let ty = 134-(side < 0 ? 46.0 : 36.0)*f + (violet ? 6 : 0)
                arc(87,139,tx-side*8,130,tx,ty,ink(0x47704a),1.9)
                if stage >= 5 {
                    blade(tx-side*6,ty+19,side*21,-24,mint ? 19 : 9,0x205c47,0x72ad79)
                }
                if mint || stage < 9 {
                    blade(tx,ty,-side*12,-23,mint ? 21 : 9,0x386748,0x9cbe50)
                } else if violet {
                    spike(tx,ty,side < 0 ? 0.91 : 0.76,side*0.32)
                } else {
                    flower(tx,ty,side < 0 ? 0.86 : 0.68,side*0.3)
                }
            }
        }
        for i in 0..<(2+min(stage,9)) {
            let side = i%2 == 0 ? -1.0 : 1.0
            let t = Double(i)
            let x = 87 + 3*sin(t*0.78+2.8)
            let y = 137-t*(violet ? 5.2 : 7.15)
            let l = 27 + 6*cos(t*1.6)
            let w = mint ? 20.0 : violet ? 7.0 : 13.0
            blade(x,y,side*l,-14-7*sin(t*1.6+1),w,i%3 == 0 ? 0x145948 : 0x266540,
                  [0x78ad46,0x9bbb46,0x4ea582,0x69af55][i%4])
        }
        if stage >= 7 {
            let k = Double(stage-5)/5
            if violet { spike(92,top,k,0.1) }
            else if mint {
                blade(92,top,12,-18,18,0x31673b,0xb4cd55)
                blade(92,top,-17,-12,16,0x276340,0x65ae5c)
            } else { flower(92,top,k,-0.24) }
        }
    }

    mutating func glass(_ species: Species, _ stage: Int, small: Bool) {
        var jar = Path()
        jar.move(to:pt(36,16))
        jar.addLine(to:pt(36,29))
        jar.addCurve(to:pt(18,57),control1:pt(36,38),control2:pt(18,39))
        jar.addQuadCurve(to:pt(19,165),control:pt(13,117))
        jar.addCurve(to:pt(43,188),control1:pt(20,181),control2:pt(27,186))
        jar.addQuadCurve(to:pt(139,188),control:pt(90,196))
        jar.addQuadCurve(to:pt(161,165),control:pt(160,185))
        jar.addQuadCurve(to:pt(162,57),control:pt(167,114))
        jar.addCurve(to:pt(144,29),control1:pt(162,39),control2:pt(144,38))
        jar.addLine(to:pt(144,16))
        jar.closeSubpath()
        for j in 0..<6 {
            dot(90,189,178-Double(j*14),20-Double(j*2),ink(0x295447,0.055))
        }
        wash(jar,[ink(0x589a95,0.58),ink(0xecffff,0.78),ink(0xffffff,0.32),ink(0xeaffef,0.44),ink(0x629e96,0.49),ink(0xffffff,0.84)],pt(16,0),pt(166,0))
        line(jar,ink(0x427976,0.85),small ? 4 : 1.6)
        arc(22,167,20,193,91,188,ink(0x36716d,0.65),3)
        arc(91,188,160,193,158,166,ink(0x36716d,0.65),3)
        halo(84,99,76,ink(0xfffdd7,0.74))
        var soil = Path(roundedRect: CGRect(x:22,y:146,width:136,height:37),cornerRadius:16)
        soil.addEllipse(in:CGRect(x:30,y:160,width:120,height:26))
        wash(soil,[ink(0x542e29),ink(0x9e6044),ink(0x533932)],pt(0,145),pt(0,187))
        for i in 0..<(small ? 22 : 105) {
            let x = 27+noise()*126
            let y = 151+noise()*(29-abs(x-90)*0.13)
            let d = 1.4+noise()*7
            dot(x,y,d,d*0.68,ink([0xe4b881,0x362820,0xce7849,0x473125][i%4],0.72))
        }
        dot(90,147,137,26,ink(0x466738))
        for i in 0..<(small ? 17 : 71) {
            let x = 29+noise()*120, y = 139+noise()*15
            let d = 5+noise()*13
            dot(x,y,d,d*0.76,ink([0x354d26,0x598a33,0x8da638,0xb6c450,0x427549][i%5],0.85))
        }
        foliage(species,stage)
        for x in [46.0,128.0,113.0,62.0] {
            for i in -1...1 {
                blade(x,148,Double(i)*10,-9-noise()*12,6,0x305935,0xbad249)
            }
        }
        if !small {
            for _ in 0..<48 {
                let d = 1+noise()*2.8
                dot(29+noise()*121,139+noise()*14,d,d,ink(0xffe68a,0.76))
            }
        }
        arc(25,123,18,54,32,48,ink(0xffffff,0.9),6)
        arc(34,77,35,56,41,53,ink(0xffffff,0.74),2)
        arc(153,70,160,112,154,142,ink(0xffffff,0.82),4)
        arc(27,159,25,182,53,181,ink(0xffffff,0.53),4)
        dot(28,134,4,8,.white)
        arc(40,27,90,35,142,27,ink(0x317576,0.66),2)
        let rim = Path(roundedRect:CGRect(x:29,y:9,width:122,height:14),cornerRadius:6)
        wash(rim,[ink(0x629c93),ink(0xeeffff),ink(0xbfe0da),ink(0x80aaa2)],pt(29,0),pt(151,0))
        line(rim,ink(0x367570),small ? 3 : 1)
        let lip = oval(90,11,121,11)
        wash(lip,[ink(0x699b95),ink(0xe8fffd)],pt(0,5),pt(0,17))
        line(lip,ink(0x568780),small ? 3 : 1.3)
        arc(32,12,84,22,146,13,.white,2)
        arc(37,31,91,39,143,31,ink(0xba7a3d),3)
        arc(37,30,91,36,143,30,ink(0xfad891),1.3)
        for s in [-1.0,1.0] {
            var bow = Path()
            bow.move(to:pt(130,33))
            bow.addCurve(to:pt(130,33),control1:pt(130+24*s,8),control2:pt(130+31*s,43))
            bow.addQuadCurve(to:pt(130+14*s,55),control:pt(130+s*8,37))
            line(bow,ink(0x99582c),2.5)
            line(bow,ink(0xeebc75),1.1)
        }
        dot(130,33,6,6,ink(0xb06d33))
    }
}

struct Jar: View, Equatable {
    let species: Species
    let stage: Int
    var body: some View {
        Canvas { context, size in
            let s = min(size.width/180, size.height/200)
            context.translateBy(x:size.width/2-90*s,y:size.height/2-100*s)
            context.scaleBy(x:s,y:s)
            var brush = Brush(c:context)
            brush.glass(species,stage,small:s < 0.4)
        }.accessibilityHidden(true)
    }
}

struct Cutting: View {
    let plant: Species
    var body: some View {
        Canvas { c,size in
            c.scaleBy(x:size.width/44,y:size.height/44)
            let b = Brush(c:c)
            b.arc(11,41,23,33,26,11,ink(0x39613a),1.8)
            b.blade(19,31,-12,-16,10,0x236549,0x8db34c)
            b.blade(17,34,21,-9,10,0x24643b,0x6fa96a)
            switch plant {
            case .cosmos: b.flower(26,15,0.89,0.3)
            case .mint:
                b.blade(22,24,16,-19,18,0x116246,0x79b743)
                b.blade(23,22,-10,-19,15,0x368047,0xadc956)
            case .lavender:
                b.spike(22,25,0.72,0.35)
                b.spike(27,28,0.56,0.63)
            }
        }.frame(width:32,height:32).accessibilityHidden(true)
    }
}
