import SwiftUI

extension Color {
    init(pigment: Int) {
        self.init(red: Double(pigment >> 16)/255, green: Double((pigment >> 8)&255)/255, blue: Double(pigment&255)/255)
    }
    static let ink = Color(pigment: 0x302b26)
    static let paper = Color(pigment: 0xf6eedb)
    static let lake = Color(pigment: 0x215854)
    static let rust = Color(pigment: 0xa43619)
}
private struct Grain {
    var value: UInt32 = 58
    mutating func next() -> CGFloat {
        value = value &* 1664525 &+ 1013904223
        return CGFloat(value >> 8) / 16777216
    }
}

struct Easel: View {
    var small = false
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let u = small ? min(w,h)/64 : min(w,h)/600
            var grain = Grain()
            let edge = small ? min(8.5,max(2,5.6*u)) : 19*u
            let board = Path(roundedRect:CGRect(origin:.zero,size:size),cornerRadius:small ? 6*u : 12)
            ctx.clip(to:board)
            ctx.fill(board,with:.linearGradient(Gradient(colors:[0x795038,0xe3a660,0xa46634,0x995123,0xd59957,0x754223].map{Color(pigment:$0)}),startPoint:.zero,endPoint:CGPoint(x:w,y:h)))
            for _ in 0..<(small ? 75 : 890) {
                let x = grain.next()*w
                var p = Path()
                p.move(to:CGPoint(x:x,y:0))
                p.addQuadCurve(to:CGPoint(x:x+u*4,y:h),control:CGPoint(x:x+u*(grain.next()*8-4),y:h*0.4))
                ctx.stroke(p,with:.color((grain.next()>0.5 ? Color.black : .paper).opacity(0.04+grain.next()*0.14)),lineWidth:u*(0.2+grain.next()*1.2))
            }
            let paints = [0x33332b,0xffdfae,0x316662,0xbf4622,0x243938,0xe9992f,0xf1e1be,0x55716b,0x7c2d21]
            for k in 0..<(small ? 14 : 58) {
                let side = k%4
                let x = side == 0 ? grain.next()*edge : side == 1 ? w-grain.next()*edge : grain.next()*w
                let y = side == 2 ? grain.next()*edge : side == 3 ? h-grain.next()*edge : grain.next()*h
                let color = Color(pigment:paints[k%paints.count])
                var brush = ctx
                brush.translateBy(x:x,y:y)
                brush.rotate(by:.radians(grain.next()*2.6))
                let length = edge*(0.45+grain.next()*2.4)
                for i in 0..<(small ? 5 : 24) {
                    let v = edge*(grain.next()-0.5)
                    var mark = Path()
                    mark.move(to:CGPoint(x:-length*grain.next(),y:v))
                    mark.addQuadCurve(to:CGPoint(x:length*grain.next(),y:v+edge*0.3),control:CGPoint(x:0,y:v+0.45*edge))
                    brush.stroke(mark,with:.color((i%8 == 7 ? Color.white : color).opacity(i%8 == 7 ? 0.32 : 0.72)),lineWidth:edge*(0.03+grain.next()*0.16))
                }
                for _ in 0..<(small ? 2 : 14) {
                    let d = (0.04+grain.next()*0.2)*edge
                    brush.fill(Path(ellipseIn:CGRect(x:edge*(grain.next()*5-2.5),y:edge*(grain.next()*5-2.5),width:d,height:d)),with:.color(color.opacity(0.85)))
                }
            }
            if small {
                for (px,py,shade) in [(0.06,0.16,0x255751),(0.05,0.26,0xffdfad),(0.29,0.015,0xba3b1a),
                                      (0.02,0.72,0xae3618),(0.13,0.96,0xf0b43d),(0.21,0.99,0x253f3b),
                                      (0.98,0.69,0x286563),(0.985,0.46,0xffdea4),(0.84,0.04,0xe6bc80),
                                      (0.83,0.98,0xb33d1c),(0.91,0.98,0xf4ddac)] {
                    for j in 0..<14 {
                        let x = px*w + edge*(grain.next()-0.5)
                        let y = py*h + edge*(grain.next()-0.5)
                        var path = Path()
                        path.move(to:CGPoint(x:x-edge*1.8*grain.next(),y:y+edge*1.1))
                        path.addLine(to:CGPoint(x:x+edge*1.6*grain.next(),y:y-edge*1.5))
                        ctx.stroke(path,with:.color(Color(pigment:shade).opacity(j == 0 ? 1 : 0.76)),
                                   lineWidth:edge*(0.08+0.22*grain.next()))
                    }
                }
            }
            ctx.stroke(board,with:.color(.black.opacity(0.45)),lineWidth:2*u)
            let page = CGRect(x:edge,y:edge,width:max(1,w-2*edge),height:max(1,h-2*edge))
            ctx.fill(Path(page.offsetBy(dx:u,dy:2*u)),with:.color(.black.opacity(0.55)))
            ctx.fill(Path(page),with:.linearGradient(Gradient(colors:[Color(pigment:0xe4d4b7),.paper,Color(pigment:0xfff8e9),Color(pigment:0xeadabe)]),startPoint:CGPoint(x:0,y:h),endPoint:CGPoint(x:w*0.3,y:-h*0.12)))
            if !small {
                for _ in 0..<5200 {
                    let a = CGRect(x:page.minX+page.width*grain.next(),y:page.minY+page.height*grain.next(),width:grain.next()*2+0.2,height:0.7)
                    ctx.fill(Path(ellipseIn:a),with:.color(.ink.opacity(grain.next()*0.11)))
                }
            }
        }.allowsHitTesting(false)
    }
}

// Pressed steel spring clip, drawn in a 100 x 50 unit space.
struct Clip: View {
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/100,y:s.height/50)
            let steel = [0x25211f,0x988572,0xf3e6cc,0xb5a58e,0x70614e,0x382d25,0x201c18].map{Color(pigment:$0)}
            func metal(_ rect: CGRect,_ r: CGFloat) {
                let shape = Path(roundedRect:rect,cornerRadius:r)
                g.fill(shape,with:.linearGradient(Gradient(colors:steel),startPoint:CGPoint(x:0,y:rect.minY),endPoint:CGPoint(x:0,y:rect.maxY)))
                g.stroke(shape,with:.color(.black.opacity(0.86)),lineWidth:1)
            }
            metal(CGRect(x:23,y:14,width:54,height:26),6)
            metal(CGRect(x:1,y:30,width:98,height:16),3)
            var tab = Path()
            tab.move(to:CGPoint(x:13,y:38))
            tab.addLine(to:CGPoint(x:32,y:10))
            tab.addCurve(to:CGPoint(x:68,y:10),control1:CGPoint(x:39,y:-2),control2:CGPoint(x:61,y:-2))
            tab.addLine(to:CGPoint(x:87,y:38))
            tab.closeSubpath()
            g.fill(tab,with:.linearGradient(Gradient(colors:steel),startPoint:CGPoint(x:13,y:0),endPoint:CGPoint(x:86,y:6)))
            g.stroke(tab,with:.color(.black.opacity(0.8)),lineWidth:1.5)
            let hole = Path(ellipseIn:CGRect(x:43,y:7,width:14,height:14))
            g.fill(hole,with:.color(Color(pigment:0x382619)))
            g.stroke(hole,with:.color(.paper.opacity(0.6)),lineWidth:2)
            metal(CGRect(x:4,y:34,width:92,height:8),3)
        }.aspectRatio(2,contentMode:.fit).shadow(color:.black.opacity(0.45),radius:1,y:1.5).allowsHitTesting(false)
    }
}

struct ScaleStrip: View {
    let count: Int
    var body: some View {
        HStack(spacing:0) {
            ForEach(0..<count,id:\.self) { n in
                Rectangle().fill(Color(white:Double(Photo.grey(Double(n)/Double(count-1)))/255))
            }
        }.overlay(Rectangle().strokeBorder(Color.ink.opacity(0.5),lineWidth:0.6))
    }
}

struct BlankSheet: View {
    var body: some View {
        Canvas { g,size in
            g.scaleBy(x:size.width/160,y:size.height/100)
            func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Color) {
                g.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
            }
            func triangle(_ x: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Color) {
                var p = Path()
                p.move(to:CGPoint(x:x,y:0))
                p.addLine(to:CGPoint(x:x+w,y:-h))
                p.addLine(to:CGPoint(x:x+w,y:h))
                p.closeSubpath()
                g.fill(p,with:.color(color))
            }
            var grain = Grain()
            for i in 0..<5 {
                let x = CGFloat(i)*26+13
                for _ in 0..<52 {
                    var p = Path()
                    let y = grain.next()*39+10
                    p.move(to:CGPoint(x:x+grain.next()*3,y:y))
                    p.addLine(to:CGPoint(x:x+24-grain.next()*3,y:y-4))
                    g.stroke(p,with:.color(Color(white:Double(i)*0.235).opacity(0.74)),lineWidth:1+grain.next()*3)
                }
            }
            g.translateBy(x:19,y:87)
            g.rotate(by:.degrees(-12))
            triangle(0,29,8,Color(pigment:0xd89d5d))
            triangle(0,11,3.2,.ink)
            box(29,-8,108,16,.ink)
            box(29,-6,108,3,Color(white:0.39))
            box(29,4,108,4,.black)
            box(123,-8,4,16,Color(pigment:0xe4a653))
            box(127,-8,10,16,.rust)
        }.aspectRatio(1.6,contentMode:.fit).shadow(color:.black.opacity(0.22),radius:0.7,y:1)
    }
}
