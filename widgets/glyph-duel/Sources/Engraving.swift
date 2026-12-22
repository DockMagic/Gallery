import SwiftUI

extension Color {
    init(ink n: Int) {
        self.init(red: Double(n >> 16) / 255, green: Double((n >> 8) & 255) / 255, blue: Double(n & 255) / 255)
    }
    static let foil = Color(ink: 0xf1c578)
    static let ivory = Color(ink: 0xffedbf)
    static let night = Color(ink: 0x101320)
}
extension Sigil {
    var inks: [Color] {
        let values: [Int]
        switch self {
        case .flame: values = [0x461822,0xae3323,0xf57837]
        case .tide: values = [0x092544,0x105482,0x53cde0]
        case .stone: values = [0x102e2c,0x216053,0x87c493]
        case .wild: values = [0x301942,0x754191,0xdf9ce9]
        }
        return values.map { Color(ink: $0) }
    }
}

// All plates use a 136 by 192 point printing grid.
struct Plate {
    var g: GraphicsContext
    let gold = Color.foil, light = Color.ivory
    func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x:x,y:y) }
    func line(_ a: Double,_ b: Double,_ c: Double,_ d: Double,_ color: Color,_ w: Double = 1) {
        var p = Path()
        p.move(to: point(a,b))
        p.addLine(to: point(c,d))
        g.stroke(p, with: .color(color), lineWidth:w)
    }
    func dot(_ x: Double,_ y: Double,_ r: Double,_ color: Color, ring: Double = 0) {
        let p = Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
        if ring > 0 { g.stroke(p,with:.color(color),lineWidth:ring) }
        else { g.fill(p,with:.color(color)) }
    }
    func polygon(_ xy: [Double],_ color: Color) {
        var p = Path()
        p.move(to:point(xy[0],xy[1]))
        for i in stride(from:2,to:xy.count,by:2) { p.addLine(to:point(xy[i],xy[i+1])) }
        p.closeSubpath()
        g.fill(p,with:.color(color))
    }
    func star(_ x: Double,_ y: Double,_ r: Double,_ c: Color) {
        let k = r * 0.24
        polygon([x,y-r*1.3,x+k,y-k,x+r,y,x+k,y+k,x,y+r*1.3,x-k,y+k,x-r,y,x-k,y-k],c)
    }
    func rays(_ x: Double,_ y: Double,_ start: Double,_ end: Double,_ count: Int,_ c: Color) {
        for i in 0..<count {
            let t = Double(i)*2*Double.pi/Double(count)
            let r = end - (i % 2 == 0 ? 0 : (end-start)*0.32)
            line(x+cos(t)*start,y+sin(t)*start,x+cos(t)*r,y+sin(t)*r,c,i % 4 == 0 ? 1.5 : 0.75)
        }
    }
    func frame(_ back: Bool) {
        for pad: Double in [1,4,9] {
            let p = Path(roundedRect:CGRect(x:pad,y:pad,width:136-2*pad,height:192-2*pad),cornerRadius: max(2,10-pad))
            g.stroke(p,with:.color(pad == 4 ? gold.opacity(0.6) : gold),lineWidth: pad == 4 ? 0.8 : 1.6)
        }
        for x: Double in [9,127] {
            for y: Double in [9,183] {
                dot(x,y,5,gold)
                dot(x,y,3,.night)
                star(x,y,2.4,light)
            }
            for y: Double in [41,96,151] {
                polygon([x,y-8,x+3,y,x,y+8,x-3,y],gold)
            }
        }
        for y: Double in [9,183] {
            polygon([53,y,68,y-4,83,y,68,y+4],gold)
            dot(68,y,1.7,.night)
        }
        if !back {
            line(17,135,59,135,gold)
            line(77,135,119,135,gold)
            star(68,135,5,gold)
        }
    }
    func sky(_ colors: [Color]) {
        let base = colors[0]
        dot(68,79,50,gold,ring:1.3)
        dot(68,79,47,gold.opacity(0.6),ring:0.7)
        rays(68,79,21,46,88,gold.opacity(0.64))
        dot(68,79,28,base)
        dot(68,79,26,gold,ring:1)
        dot(68,79,23,gold)
        for x: Double in [18,118] {
            let s: Double = x < 68 ? 1 : -1
            star(x,20,4,light)
            star(x+15*s,30,3,gold)
            star(x,48,2,gold)
            for i in 0..<5 {
                let dx = Double(i)*5
                line(x+6*s+dx*s,16,x+10*s+dx*s,22,gold.opacity(0.7))
            }
            dot(x+29*s,25,1.5,gold)
        }
        star(68,20,5,light)
        dot(58,21,1.2,gold)
        dot(78,21,1.2,gold)
    }
    func flame(_ colors: [Color]) {
        let dark = colors[0], red = colors[1], orange = colors[2]
        var p = Path()
        p.move(to:point(73,32))
        func curve(_ a: Double,_ b: Double,_ c: Double,_ d: Double,_ x: Double,_ y: Double) {
            p.addCurve(to:point(x,y),control1:point(a,b),control2:point(c,d))
        }
        curve(39,57,67,66,44,80)
        curve(50,70,45,62,37,57)
        curve(43,81,16,92,42,116)
        curve(55,128,86,129,100,109)
        curve(118,83,91,80,98,62)
        curve(86,69,91,77,84,81)
        curve(88,60,66,54,73,32)
        g.fill(p,with:.color(red))
        g.stroke(p,with:.color(dark),lineWidth:5)
        g.stroke(p,with:.color(gold),lineWidth:2)
        func lick(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ c: Color) {
            var f = Path()
            f.move(to:point(x,y))
            f.addCurve(to:point(x-w*0.1,y+h),control1:point(x+w*0.3,y+h*0.43),control2:point(x-w,y+h*0.62))
            f.addCurve(to:point(x,y),control1:point(x+w*0.72,y+h*0.85),control2:point(x+w*0.16,y+h*0.18))
            g.fill(f,with:.color(c))
        }
        lick(65,48,33,76,orange)
        lick(40,81,18,32,orange)
        lick(94,77,19,37,orange)
        lick(77,76,25,47,gold)
        lick(60,85,24,38,gold)
        lick(67,92,16,30,light)
        for i in 0..<4 {
            let x = Double(i)*2.7
            line(38+x,93-x,41+x,105-x,dark,1.1)
            line(95+x,89+x,91+x,104+x,dark,1.1)
            line(65+x,56+x*2,61+x,71+x*2,red,1.3)
        }
        for (x,y) in [(48.0,47.0),(88,43),(28,72),(107,64)] { lick(x,y,7,12,light) }
    }
    func wave(_ colors: [Color]) {
        let dark = colors[0], blue = colors[1], sea = colors[2]
        var p = Path()
        p.move(to:point(14,99))
        p.addCurve(to:point(99,55),control1:point(54,98),control2:point(44,25))
        p.addQuadCurve(to:point(109,79),control:point(112,63))
        p.addCurve(to:point(79,92),control1:point(87,57),control2:point(68,79))
        p.addQuadCurve(to:point(122,90),control:point(96,110))
        p.addLine(to:point(122,115))
        p.addQuadCurve(to:point(14,115),control:point(70,139))
        p.closeSubpath()
        g.fill(p,with:.color(blue))
        g.stroke(p,with:.color(dark),lineWidth:4)
        g.stroke(p,with:.color(light),lineWidth:1.6)
        for i in 0..<11 {
            let t = Double(i)
            var s = Path()
            s.move(to:point(15,101+t*1.45))
            s.addCurve(to:point(90,54+t*1.4),control1:point(50+t*2,97+t*3),control2:point(44+t,40+t*2))
            g.stroke(s,with:.color(i % 3 == 0 ? light : i % 2 == 0 ? dark : sea),lineWidth:1.5)
            var q = Path()
            q.move(to:point(75-t*2,80+t*3))
            q.addQuadCurve(to:point(121,94+t*2),control:point(84-t,118+t*1.5))
            g.stroke(q,with:.color(i % 3 == 0 ? sea : dark),lineWidth:1.6)
        }
        for (x,y,r) in [(45.0,73.0,3.0),(52,64,4),(61,55,5),(71,50,6),(80,49,5),(90,51,6),(99,56,5),(105,62,6),(108,69,4),(104,75,4),(96,70,5),(88,68,3),(82,71,3),(76,78,3),(85,97,3),(94,99,5),(106,97,3),(114,93,4),(119,90,3)] {
            dot(x,y,r+0.8,dark)
            dot(x,y,r,light)
            dot(x-1,y+2,r*0.55,sea)
        }
        for i in 0..<15 {
            let x = 51+Double(i)*4.4
            dot(x,44+abs(x-78)*0.5-Double(i%3)*4,Double(i%3+1)*0.65,light)
        }
    }
    func mountain(_ colors: [Color]) {
        let dark = colors[0], green = colors[1], mint = colors[2]
        func peak(_ x: Double,_ y: Double,_ w: Double,_ h: Double) {
            polygon([x-w,y+h,x,y,x+w,y+h],dark)
            polygon([x-w,y+h,x,y,x-3,y+0.36*h,x+2,y+0.4*h,x-w*0.24,y+h],mint)
            for i in 1...9 {
                let k = Double(i)/10
                line(x-4*k*w/5,y+k*h,x-w*(0.31+k*0.6),y+h,dark,1.6)
                line(x+4*k*w/5,y+k*h,x+w*(0.1+k*0.8),y+h,green,1.5)
            }
            polygon([x-w*0.55,y+h*0.55,x,y,x+w*0.46,y+h*0.46,x+6,y+h*0.31,x+4,y+h*0.43,x-1,y+h*0.25,x-11,y+h*0.55,x-10,y+h*0.39],light)
            line(x-w,y+h,x,y,gold,1.4)
            line(x,y,x+w,y+h,gold,1.4)
        }
        peak(39,65,25,38)
        peak(98,59,24,40)
        peak(67,39,47,72)
        polygon([13,89,78,114,123,87,123,117,68,128,13,117],dark)
        for i in 0...5 {
            let y = 91+Double(i)*4
            line(16,y,47,y+10,mint,1)
            line(120,y-3,80,y+15,mint,1)
        }
        for x: Double in [22,32,43,91,102,113] {
            let y = 76+min(x-18,118-x)
            polygon([x-6,y+14,x,y,x+6,y+14,x+3,y+13,x+8,y+21,x-8,y+21,x-3,y+13],dark)
            line(x,y,x-5,y+14,gold)
            line(x,y+6,x-7,y+21,mint)
            line(x,y+20,x,y+25,dark,2)
        }
    }
    func eclipse(_ colors: [Color]) {
        dot(68,79,31,gold)
        dot(68,73,29,colors[0])
        rays(68,74,13,28,40,colors[2])
        polygon([31,74,68,56,105,74,68,92],gold)
        dot(68,74,15,colors[0])
        dot(68,74,12,colors[2],ring:1.4)
        star(68,74,9,light)
        for x: Double in [27,109] { star(x,102,6,light) }
        star(68,117,4,gold)
    }
    func owl() {
        let ink = Color(ink:0x191734)
        let brass = Color(ink:0xbd803e)
        rays(68,94,49,63,60,brass)
        dot(68,94,51,gold,ring:2)
        dot(68,94,47,brass,ring:1)
        for x: Double in [23,113] {
            star(x,30,7,light)
            star(x,162,7,light)
            dot(x,47,2,gold)
            dot(x,145,2,gold)
        }
        dot(68,34,12,gold)
        dot(73,29,11,ink)
        star(76,29,5,light)
        for x: Double in [46,90] {
            let s: Double = x < 68 ? 1 : -1
            polygon([x-26*s,55,x+22*s,73,x+22*s,151,x-9*s,127,x-23*s,102,x-18*s,82],gold)
            polygon([x-21*s,64,x+22*s,79,x+22*s,145,x-6*s,124,x-19*s,100,x-14*s,82],ink)
            for j in 0..<4 {
                let y = Double(j)*6
                line(x-12*s,102+y,x+16*s,126+y,brass,2)
            }
            rays(x,91,16,22,16,gold)
            dot(x,91,18,gold)
            dot(x,91,15,ink)
            dot(x,91,11,brass,ring:2)
            star(x,91,8,light)
            line(x-18*s,66,x+20*s,83,light,3)
        }
        polygon([68,92,76,109,68,124,60,109],gold)
        polygon([68,98,73,109,68,119],brass)
        star(68,162,10,light)
        for x: Double in [44,92] { dot(x,157,2,gold) }
    }
}
struct Tarot: View {
    var sigil: Sigil?
    var repeatPlay = false
    var body: some View {
        let inks = sigil?.inks ?? [Color(ink:0x15142d),Color(ink:0x332850),.foil]
        ZStack {
            RoundedRectangle(cornerRadius:10)
                .fill(RadialGradient(colors:[inks[1], inks[0]],center:.init(x:0.5,y:0.38),startRadius:5,endRadius:96))
            Canvas { context, _ in
                let plate = Plate(g:context)
                plate.frame(sigil == nil)
                if let sigil {
                    plate.sky(inks)
                    switch sigil {
                    case .flame: plate.flame(inks)
                    case .tide: plate.wave(inks)
                    case .stone: plate.mountain(inks)
                    case .wild: plate.eclipse(inks)
                    }
                } else { plate.owl() }
            }
            if let sigil {
                Text(sigil.rawValue.uppercased()).tracking(1.6)
                    .font(.system(size:18,weight:.bold,design:.serif))
                    .position(x:68,y:150)
                Text(repeatPlay ? "Repeat −1" : sigil == .wild ? "Beats all three" : "Beats \(sigil.prey.rawValue)")
                    .font(.system(size:12,weight:.semibold))
                    .foregroundStyle(repeatPlay ? Color.white : Color.ivory)
                    .position(x:68,y:169)
            }
        }
        .foregroundStyle(Color.ivory)
        .frame(width:136,height:192)
        .drawingGroup()
    }
}
