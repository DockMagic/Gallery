import SwiftUI

func dye(_ hex: Int, _ a: Double = 1) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255, opacity: a)
}

enum Weave {
    static func stroke(_ g: inout GraphicsContext, _ p: Path, _ w: CGFloat, _ col: Color, _ dx: CGFloat = 0, _ dy: CGFloat = 0) {
        g.stroke(p.offsetBy(dx: dx, dy: dy), with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    static func line(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat) -> Path {
        Path { p in
            p.move(to: CGPoint(x:x,y:y))
            p.addLine(to: CGPoint(x:u,y:v))
        }
    }
    static func cord(_ g: inout GraphicsContext, _ p: Path, _ w: CGFloat, _ light: Bool = false) {
        stroke(&g,p,w*1.23,dye(0x441908,0.74),0.06*w,0.22*w)
        stroke(&g,p,w*1.08,dye(0x75402A))
        stroke(&g,p,w*0.92,dye(light ? 0xEAC590 : 0xC8A37D),-0.03*w,-0.04*w)
        stroke(&g,p,w*0.68,dye(light ? 0xFFFAE4 : 0xFFECCE),-0.08*w,-0.11*w)
        stroke(&g,p,w*0.32,dye(0xFFFFED),-0.13*w,-0.21*w)
    }
    static func shade(_ g: inout GraphicsContext, _ r: CGRect, _ radius: CGFloat, _ colors: [Int], across: Bool = false) {
        let a = CGPoint(x:r.minX,y:r.minY)
        let b = across ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)
        g.fill(Path(roundedRect:r,cornerRadius:radius),with:.linearGradient(Gradient(colors:colors.map{dye($0)}),startPoint:a,endPoint:b))
    }
    static func wall(_ g: inout GraphicsContext, _ rail: Rail) {
        let d = rail.depth, l = rail.length, s = rail.scale
        shade(&g,CGRect(x:0,y:0,width:l,height:d),0,[0x722916,0xBA4E30,0xDB7749,0xC45D35,0x9A391E])
        // Paired diagonals cross the full clay backing, including the divider.
        let repeats = max(1,Int((l/(22*s)).rounded()))
        let pitch = l/CGFloat(repeats)
        for direction in [-1.0,1.0] {
            var net = Path()
            for i in -2...repeats+2 {
                let a = CGFloat(i)*pitch + variation(i)*s
                net.move(to: CGPoint(x:a,y:3*s))
                net.addLine(to: CGPoint(x:a+direction*pitch*1.5,y:d-5.6*s))
            }
            cord(&g,net,3.35*s)
        }
        let rod = CGRect(x:1.1*s,y:0.55*s,width:l-2.2*s,height:4.65*s)
        shade(&g,rod.offsetBy(dx:0,dy:1.3*s),2*s,[0x461708,0x60210F])
        shade(&g,rod,2*s,[0x683110,0xE6A051,0xB8662A,0x833F1A,0x4D200C])
        for i in 0..<repeats {
            let x = CGFloat(i)*pitch
            stroke(&g,line(x+2*s,2*s,x+pitch*0.8,2.5*s),0.52*s,dye(0x6A290D,0.6))
        }
        for end in [false,true] {
            var e = g
            if end { e.translateBy(x:l,y:0); e.scaleBy(x:-1,y:1) }
            e.scaleBy(x:s,y:s)
            for row in 0..<3 {
                let y = 11.5 + CGFloat(row)*(d/s-22)/2
                fringe(&e, 9.15,y, .pi/2, 7.3, 9.3)
            }
        }
    }

    static func loop(_ g: inout GraphicsContext, _ r: CGRect, _ active: Bool, _ pressed: Bool) {
        let b = r.insetBy(dx:0.2,dy:0.2).offsetBy(dx:0,dy:pressed ? 0.85 : 0)
        let radius = min(b.width,b.height)*0.31
        let wrap = CGRect(x:b.minX+1.5,y:b.minY-2.5,width:b.width-3,height:b.height+5)
        shade(&g,wrap,3,[0xA16943,0xFFE5B4,0xE1AD73,0xFFEDD1,0x955834],across:true)
        shade(&g,b.insetBy(dx:-1.2,dy:-1.2).offsetBy(dx:0,dy:0.7),radius+1,[0x763417,0x59220E])
        shade(&g,b,radius,active ? [0xFCDA96,0xFFF1CE,0xF5C580] : [0xE0AB6C,0xFFE9BA,0xF4D39D])
        for x in [b.minX,b.maxX] {
            let span = b.height*0.24
            cord(&g,line(x,b.midY-span,x,b.midY+span),pressed ? 2.3 : 3.4,active)
            if b.height > 12 {
                for offset in [-1.0,1.0] {
                    let y = b.midY + offset*1.5
                    cord(&g,line(x-1.15,y-0.48,x+1.15,y+0.48),2.3,active)
                }
            }
        }
    }

    // Begin at the binding, with the loose cut ends pointing down.
    static func fringe(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ length: CGFloat, _ width: CGFloat) {
        var f = g
        f.translateBy(x:x,y:y)
        f.rotate(by:.radians(angle))
        for i in -2...2 {
            let k = CGFloat(i)/4
            let v = length - 1.3*abs(k) - 0.4*variation(i)
            let u = width*k*0.88
            let p = Path { p in
                p.move(to:.init(x:u*0.34,y:0))
                p.addQuadCurve(to:.init(x:u,y:v),control:.init(x:u*0.56,y:v*0.67))
            }
            stroke(&f,p,width*0.28,dye(0x54200F,0.73),0.33,0.42)
            stroke(&f,p,width*0.23,dye(0xDAB58F))
            stroke(&f,p,width*0.14,dye(0xFFF5D9),-0.25,-0.1)
        }
        cord(&f,line(-width*0.24,1.6,width*0.24,1.6),2.3)
    }
}
