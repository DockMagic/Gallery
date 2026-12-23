import SwiftUI

extension Color {
    init(ink: Int) {
        self.init(red: Double(ink >> 16 & 255)/255, green: Double(ink >> 8 & 255)/255, blue: Double(ink & 255)/255)
    }
}
let navy = Color(ink: 0x0d3042), deep = Color(ink: 0x092433), petrol = Color(ink: 0x15576a)
let paper = Color(ink: 0xffefc6), whiteInk = Color(ink: 0xfff9dd), tan = Color(ink: 0xe3b77c)
let red = Color(ink: 0xe64527), rust = Color(ink: 0x962f22), sun = Color(ink: 0xffbc36)
let sea = Color(ink: 0x159aac), surf = Color(ink: 0x80d5cb), sky = Color(ink: 0x97d9d4)

func posterFont(_ size: Double, weight: Font.Weight = .black) -> Font {
    .system(size: size, weight: weight).width(.condensed)
}
func signed(_ v: Int) -> String { v < 0 ? "−\(v.magnitude)" : v > 0 ? "+\(v)" : "0" }
func tonnes(_ v: Int) -> String { "\(v) t" }
func ease(_ v: Double) -> Double {
    let x = min(1, max(0,v))
    return x*x*(3-2*x)
}
func mix(_ a: Double,_ b: Double,_ t: Double) -> Double { a + (b-a)*t }

struct Press {
    var g: GraphicsContext
    func at(_ x: Double,_ y: Double,_ scale: Double = 1,_ degrees: Double = 0) -> Press {
        var c = g
        c.translateBy(x: x, y: y)
        c.rotate(by: .degrees(degrees))
        c.scaleBy(x: scale, y: scale)
        return Press(g: c)
    }
    func box(_ c: Color,_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double = 0) {
        g.fill(Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:r), with:.color(c))
    }
    func dot(_ c: Color,_ x: Double,_ y: Double,_ r: Double) {
        g.fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2)), with:.color(c))
    }
    func poly(_ c: Color,_ xy: Double...) {
        var path = Path()
        for i in stride(from:0,to:xy.count-1,by:2) {
            let point = CGPoint(x:xy[i],y:xy[i+1])
            if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
        }
        path.closeSubpath()
        g.fill(path, with:.color(c))
    }
    func label(_ title: String,_ x: Double,_ y: Double,_ size: Double,_ color: Color = navy,_ weight: Font.Weight = .black) {
        g.draw(Text(title).font(posterFont(size, weight: weight)).foregroundColor(color),at:CGPoint(x:x,y:y))
    }
    func bird() {
        poly(navy,-14,-4,-5,-3,0,0,6,-5,14,-6,6,-3,0,4,-6,-1)
    }

    func coast() {
        box(sky,0,0,600,566)
        dot(sun,504,137,55)
        poly(whiteInk,391,120,445,115,457,109,478,110,494,117,536,120)
        poly(whiteInk,0,154,47,149,72,137,92,137,103,141,119,148,190,154)
        at(109,108,0.85,-6).bird()
        at(143,119,0.55,9).bird()
        at(79,124,0.52,-12).bird()
        poly(Color(ink:0x58b4b8),0,198,92,168,184,193,371,208,485,162,522,178,600,142,600,242,0,242)
        poly(petrol,397,228,513,189,554,195,600,168,600,244,390,244)
        poly(petrol,0,181,48,203,82,201,176,226,0,233)
        let l = at(47,203)
        l.poly(whiteInk,-9,0,-4,-37,4,-37,9,0)
        l.poly(red,-7,-12,-6,-23,6,-23,7,-12)
        l.poly(navy.opacity(0.24),0,0,0,-37,4,-37,9,0)
        l.box(navy,-7,-40,14,4)
        l.box(navy,-5,-48,10,8)
        l.box(sun,-3,-47,6,6)
        l.poly(red,-8,-48,0,-55,8,-48)
        poly(navy,0,195,26,203,53,198,75,212,103,217,142,238,0,237)
        box(sea,0,229,600,210)
        for (x,y,w) in [(0,229,120),(465,229,135),(18,239,122),(515,244,70),(0,259,56),(534,267,66),(12,295,98),(490,309,82),(36,334,159),(402,359,123),(66,366,56),(0,351,90),(549,344,51)] {
            box(surf,Double(x),Double(y),Double(w),3)
        }
        box(whiteInk,33,276,31,3)
        box(whiteInk,531,283,52,3)
        box(whiteInk,20,337,52,3)
        box(whiteInk,443,361,105,3)
    }

    // Front profiles share a ground line. Roof height, width and bodywork track mass.
    func vehicle(_ v: Vehicle, detailed: Bool = true) {
        let w = 14 + Double(v.rawValue)*1.6
        let h = [0.0,22,28,32,36][v.rawValue]
        let color: Color
        let shade: Color
        switch v {
        case .car: (color, shade) = (red,rust)
        case .van: (color, shade) = (whiteInk,tan)
        case .bus: (color, shade) = (sun,Color(ink:0xd5681b))
        case .truck: (color, shade) = (surf,Color(ink:0x247a7a))
        }
        box(deep,-w-1, -3, w*2+2,5,2)
        for x in [-w+1,w-8] { box(deep,x,-10,7,11,2) }
        if !detailed {
            box(color,-w,-h,2*w,h-3,4)
            box(navy,-w+3,-h+4,2*w-6,h*0.35,1)
            return
        }
        if v == .truck {
            box(tan,-w,-h,2*w,22,2)
            box(paper,-w,-h,2*w,4,1)
            for k in -3...3 { box(paper,Double(k)*5-1,-h+4,2,6) }
        }
        let roof = v == .truck ? -h+8 : -h
        let inset: Double = v == .car ? 5 : 2
        poly(color,-w,-10,-w+inset,roof+2,-w+inset+3,roof,w-inset-3,roof,w-inset,roof+2,w,-10)
        box(whiteInk.opacity(0.8),-w+inset+2,roof,w*2-2*inset-4,2,1)
        box(shade,-w,-13,w*2,10,2)
        box(color,-w,-14,w*2,8,2)
        let b = w-inset-2
        let top = roof+4
        poly(navy,-w+3,-13,-b,top,b,top,w-3,-13)
        poly(petrol,-w+5,-13,-b,top,-2,top,-8,-13)
        if v == .bus || v == .truck { box(color,-1,top,2,-13-top) }
        for s in [-1.0,1.0] {
            box(navy,s*w-2,-17,4,4,1)
            dot(whiteInk,s*(w-5),-9,2.4)
        }
        box(navy,-6,-11,12,5,1)
        box(paper,-w+2,-5,2*w-4,2,1)
        if v == .truck { box(navy,-8,-13,16,9,1); box(paper,-6,-10,12,1.5) }
    }

    func cabin() {
        box(navy,-2,-143,4,45)
        poly(red,2,-143,35,-137,2,-129)
        box(navy,-16,-122,32,3)
        for x in [-92.0,92.0] {
            let stack = at(x,-116)
            stack.box(rust,-14,0,28,58)
            stack.box(red,-14,0,19,55)
            stack.box(whiteInk,-14,15,28,7)
            stack.box(navy,-16,-2,32,10,2)
        }
        poly(tan,-148,-34,-129,-83,129,-83,148,-34)
        box(whiteInk,-126,-83,252,50)
        box(navy,-139,-83,278,6)
        box(whiteInk,-68,-105,136,25)
        box(red,-76,-109,152,6,2)
        for k in -3...3 {
            let x = Double(k)*18
            box(navy,x-7,-100,14,15,1)
            poly(petrol,x-7,-100,x+3,-100,x-4,-85,x-7,-85)
        }
        for k in -5...5 {
            let x = Double(k)*22
            box(petrol,x-8,-72,16,14,2)
            box(navy,x-8,-72,16,5)
        }
        box(red,-140,-53,280,6)
        for s in [-1.0,1.0] {
            let post = at(s*151,-54)
            post.box(navy,-5,-15,10,32)
            post.dot(whiteInk,0,-16,7)
            post.dot(s < 0 ? red : Color(ink:0x1a9376),0,-16,4.5)
        }
    }

    static func spot(_ lane: Int,_ depth: Int) -> CGPoint {
        let d = Double(depth)
        return CGPoint(x:Double(lane-3)*(48+5*d),y:-8+40*d)
    }

    func ferry(_ game: Trip?, hover: Int?, skipLast: Bool) {
        cabin()
        poly(rust,-224,76,224,76,190,123,-190,123)
        poly(red,-218,76,214,76,183,119,-183,119)
        poly(navy,-226,75,226,75,201,110,-201,110)
        poly(whiteInk,-180,-47,180,-47,226,78,-226,78)
        poly(petrol,-168,-45,168,-45,211,76,-211,76)
        for lane in 0..<7 {
            let a = Double(lane)-3.5
            let b = a+1
            if hover == lane {
                let risk = abs(game?.prediction(lane) ?? 0) > Trip.limit
                poly((risk ? red : sun).opacity(0.65),48*a,-45,48*b,-45,60*b,76,60*a,76)
            }
            for depth in 0..<3 {
                let pt = Press.spot(lane,depth)
                let span = 48 + Double(depth)*5
                box(surf.opacity(0.5),pt.x-span*0.36,pt.y+1,span*0.72,2)
                if lane > 0 {
                    let x = a*(47+Double(depth)*4)
                    poly(paper.opacity(0.7),x-1,pt.y-34,x+1,pt.y-34,x+1+a*3,pt.y-4,x-1+a*3,pt.y-4)
                }
            }
        }
        if let game {
            var depths = Array(repeating:0,count:7)
            for item in game.loads.dropLast(skipLast ? 1 : 0) {
                let d = depths[item.lane]
                let pt = Press.spot(item.lane,d)
                at(pt.x,pt.y,0.87+Double(d)*0.07).vehicle(item.vehicle)
                depths[item.lane] += 1
            }
        }
        for s in [-1.0,1.0] {
            poly(tan,s*168,-46,s*176,-46,s*223,76,s*211,76)
            for j in 0..<5 {
                let d = Double(j)
                box(whiteInk,s*(174+d*11)-2,-60+d*30,4,19)
            }
            poly(whiteInk,s*172,-60,s*177,-60,s*222,63,s*217,63)
            let ring = at(s*198,87)
            ring.dot(red,0,0,12)
            ring.box(whiteInk,-3,-12,6,24)
            ring.box(whiteInk,-12,-3,24,6)
            ring.dot(navy,0,0,6)
        }
        if let game, !game.ended {
            for lane in 0..<7 {
                let x = Double(lane-3)*53
                let full = game.count(lane) == 3
                box(full ? petrol : hover == lane ? sun : paper,x-23,81,46,25,4)
                label(full ? "Full" : signed(lane-3),x,93,full ? 14 : 18,full ? whiteInk : navy)
            }
        } else {
            label("F E R R Y   B A L L A S T",0,93,16,paper)
        }
    }
}
