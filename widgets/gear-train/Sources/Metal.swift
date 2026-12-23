import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red:Double(hex >> 16 & 255)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255)
    }
}
let cream = Color(0xFFF2D3)
let gold = Color(0xFFCE74)
let mint = Color(0x87EAD6)
let pale = Color(0xC4D9D7)
let rust = Color(0xFF9071)
let ink = Color(0x08191D)

enum Alloy {
    case brass, nickel, enamel, copper
    var shades: [Color] {
        switch self {
        case .brass: return [0x704022,0xCA812C,0xF4BE54,0xFFF1A2,0xF9CF75].map { Color($0) }
        case .nickel: return [0x34424A,0x839299,0xC3CECA,0xF6FCF6,0xD4E1DA].map { Color($0) }
        case .enamel: return [0x074546,0x18736F,0x46BCAA,0xAEFBE1,0x69DEC0].map { Color($0) }
        case .copper: return [0x622F20,0xBD6633,0xED9052,0xFFD599,0xF4AD72].map { Color($0) }
        }
    }
    static func part(_ teeth: Int) -> Self {
        switch teeth { case 8,24: return .nickel
        case 12: return .copper
        default: return .brass }
    }
}

func circlePath(_ p: CGPoint, _ r: CGFloat) -> Path {
    Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
}
func point(_ p: CGPoint, _ r: CGFloat, _ angle: CGFloat) -> CGPoint {
    CGPoint(x:p.x+cos(angle)*r,y:p.y+sin(angle)*r)
}
func bar(_ a: CGPoint,_ b: CGPoint) -> Path {
    var p = Path()
    p.move(to:a)
    p.addLine(to:b)
    return p
}
func axial(_ colors: [Color],_ p: CGPoint,_ r: CGFloat) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:p.x-r*0.6,y:p.y-r*0.85),endPoint:CGPoint(x:p.x+r*0.6,y:p.y+r*0.85))
}
func screw(_ g: inout GraphicsContext,_ p: CGPoint,_ r: CGFloat, _ angle: CGFloat = -0.7) {
    g.fill(circlePath(CGPoint(x:p.x,y:p.y+0.7),r+1.2),with:.color(.black.opacity(0.65)))
    g.fill(circlePath(p,r),with:axial([Color(0xEADBB7),Color(0x819295),Color(0x354349)],p,r))
    let cut = bar(point(p,-r*0.76,angle),point(p,r*0.76,angle))
    g.stroke(cut,with:.color(ink),lineWidth:max(1,r*0.42))
}

// Pitch circles meet at the midpoint of tapered teeth. Subtract the spoke windows from the blank.
struct Blank {
    let body: Path
    let rim: CGFloat
    let hub: CGFloat
    let r: CGFloat
    init(radius r: CGFloat, teeth: Int, compact: Bool, displayTeeth: Int? = nil) {
        self.r = r
        let n = displayTeeth ?? (compact ? min(teeth,max(7,Int(r*0.8))) : teeth)
        let pitch = CGFloat.pi * 2 / CGFloat(n)
        let tooth = r * 2 / CGFloat(n)
        let root = r-tooth*1.08
        let tip = r+tooth*0.92
        var path = Path()
        for i in 0..<n {
            let a = CGFloat(i)*pitch
            for (t,h) in [(-0.5,root),(-0.34,root),(-0.17,tip-0.3),(-0.12,tip),(0.12,tip),(0.17,tip-0.3),(0.34,root)] {
                let v = point(.zero,h,a+t*pitch)
                if path.isEmpty { path.move(to:v) } else { path.addLine(to:v) }
            }
        }
        path.closeSubpath()
        let outer = root * (compact ? 0.78 : 0.83)
        let inner = compact ? r*0.30 : min(16,r*0.46)
        hub = inner
        rim = root
        if outer-inner > (compact ? 2 : 5) {
            let count = compact ? 4 : (teeth <= 12 ? 4 : teeth <= 24 ? 5 : 6)
            let sector = CGFloat.pi * 2 / CGFloat(count)
            for j in 0..<count {
                let a = CGFloat(j)*sector
                let b = a+sector
                let margin = sector*(compact ? 0.15 : 0.095)
                path.move(to:point(.zero,outer,a+margin))
                path.addArc(center:.zero,radius:outer,startAngle:.radians(a+margin),endAngle:.radians(b-margin),clockwise:false)
                path.addLine(to:point(.zero,inner*1.08,b-1.65*margin))
                path.addArc(center:.zero,radius:inner*1.08,startAngle:.radians(b-1.65*margin),endAngle:.radians(a+1.65*margin),clockwise:true)
                path.closeSubpath()
            }
        }
        body = path
    }
    func paint(_ g: inout GraphicsContext, _ p: CGPoint, _ angle: Double, _ alloy: Alloy,
               number: Int? = nil, jam: Bool = false) {
        let colors = alloy.shades
        let shape = body.applying(CGAffineTransform(translationX:p.x,y:p.y).rotated(by:angle))
        let depth = number == nil ? min(1.5,r*0.1) : 3.6
        let even = FillStyle(eoFill:true)
        func shifted(_ y: CGFloat) -> Path { shape.applying(CGAffineTransform(translationX:0,y:y)) }
        if r >= 5 { g.fill(shifted(depth+1.2),with:.color(.black.opacity(0.55)),style:even) }
        g.fill(shifted(depth),with:.color(colors[0]),style:even)
        if number != nil { g.fill(shifted(depth/2),with:.color(colors[1]),style:even) }
        g.fill(shape,with:axial([colors[3],colors[2],colors[1],colors[4],colors[2],colors[1]],p,r),style:even)
        g.stroke(shape,with:axial([colors[3],colors[4],colors[0]],p,r),lineWidth:number == nil ? 0.65 : 1.35)
        if r >= 17 {
            g.stroke(circlePath(p,rim*0.92),with:.color(colors[0].opacity(0.62)),lineWidth:1)
            g.stroke(circlePath(p,rim*0.89),with:.color(colors[3].opacity(0.8)),lineWidth:0.9)
        }
        if r < 6 {
            g.fill(circlePath(p,r*0.37),with:.color(jam ? Color(0xA32C22) : ink))
            g.fill(circlePath(point(p,r*0.64,angle),min(0.85,r*0.18)),with:.color(jam ? rust : cream))
            return
        }
        let pin = point(p,rim*0.91,angle - .pi/2)
        g.fill(circlePath(pin,max(1.4,min(4,r*0.072))),with:.color(ink))
        g.fill(circlePath(pin,max(1,min(3,r*0.055))),with:.color(jam ? rust : cream))
        g.fill(circlePath(p,hub),with:axial([colors[3],colors[0]],p,hub))
        if let number {
            g.fill(circlePath(p,hub-2),with:.color(jam ? Color(0xA32C22) : ink))
            g.draw(Text("\(number)").font(.system(size:hub>13 ? 13 : 11,weight:.bold,design:.rounded)).foregroundColor(cream),at:p)
        } else {
            screw(&g,p,max(1.2,hub*0.67),angle-0.6)
        }
        if jam {
            g.stroke(circlePath(p,rim*0.96),with:.color(rust),lineWidth:r<18 ? 1.5 : 3)
        }
    }
}

struct PegPlate: View {
    var body: some View {
        Canvas { g,s in
            let rect = CGRect(origin:.zero,size:s)
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:[Color(0x326169),Color(0x1F444A),Color(0x143037)]),startPoint:.zero,endPoint:CGPoint(x:s.width*0.55,y:s.height)))
            var top = Path(), low = Path(), dark = Path()
            for x in 0...46 {
                for y in 0...20 {
                    let p = Board.pointFor(x,y)
                    let r: CGFloat = (x%5==3 && y%5==0) ? 2.8 : 2.15
                    low.addPath(circlePath(CGPoint(x:p.x,y:p.y+0.85),r+0.55))
                    top.addPath(circlePath(CGPoint(x:p.x,y:p.y-0.45),r+0.5))
                    dark.addPath(circlePath(p,r))
                }
            }
            g.fill(low,with:.color(Color(0x7CA4A1).opacity(0.72)))
            g.fill(top,with:.color(Color(0x132A2F)))
            g.fill(dark,with:.color(Color(0x0C2024)))
            var grain = Path()
            for i in 0..<5400 {
                let x = CGFloat((i*7919)%6631)/10, y = CGFloat((i*i*19+37*i)%3313)/10
                grain.addRect(CGRect(x:x,y:y,width:1.2,height:0.6))
            }
            g.fill(grain,with:.color(.white.opacity(0.075)))
            for x in [13,s.width-13] {
                for y in [13,s.height-13] { screw(&g,CGPoint(x:x,y:y),5.3,x*y*0.065) }
            }
            for i in 0...46 {
                let x = Board.pointFor(i,0).x
                let h: CGFloat = i%5==3 ? 8 : 4
                for y in [4,s.height-4] {
                    g.stroke(bar(CGPoint(x:x,y:y),CGPoint(x:x,y:y+(y==4 ? h : -h))),with:.color(pale.opacity(0.54)),lineWidth:1.3)
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(ink,lineWidth:2))
    }
}
