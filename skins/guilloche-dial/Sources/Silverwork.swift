import SwiftUI

extension CGRect {
    func inset(_ d: CGFloat) -> CGRect { insetBy(dx: d, dy: d) }
    func shift(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: midX+x, y: midY+y) }
}

func ramp(_ rgb: [Int], _ from: CGPoint, _ to: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: rgb.map(silver)), startPoint: from, endPoint: to)
}

func polish(_ r: CGRect) -> GraphicsContext.Shading {
    ramp([0x425062, 0xe6f3fc, 0x738294, 0xffffff, 0xa1acb8, 0x596473,
          0xe4eaf0, 0xfffffa, 0x586676, 0xc1cfdf, 0xffffff, 0x475364],
         CGPoint(x:r.minX, y:r.minY), CGPoint(x:r.maxX, y:r.maxY))
}

struct Cartouche {
    let r: CGRect
    let side: Bool
    let index: Int
    var unit: CGFloat { min(1.35, min(min(r.width, r.height) / 46, (side ? r.width : r.height) / 64)) }
    var compact: Bool {
        side ? r.height < r.width * 0.86 || r.height <= 48 : r.width < r.height * 1.19
    }
    var insetX: CGFloat {
        if side {
            if compact && r.width < 54 { return -2.3 }
            return min(3.95, max(1.65, (r.width - 46) / 6.6))
        }
        return compact ? -3.38 : -2.1
    }
    var insetY: CGFloat { compact ? -3.38 : (side ? 3.9 : 4.65) }
    var screws: [CGPoint] {
        let b = r.inset(4.1 * unit)
        return [CGPoint(x:b.minX,y:b.minY), CGPoint(x:b.maxX,y:b.minY),
                CGPoint(x:b.maxX,y:b.maxY), CGPoint(x:b.minX,y:b.maxY)]
    }

    // Each shoulder flares from the straight lip into a round screw seat.
    // The short gauge has a bowed rim, tangent to its clear central disc.
    func outline(_ depth: CGFloat = 0) -> Path {
        let inset = depth * (compact ? 0.55 : (side ? 0.85 : 1))
        let u = unit
        var path = Path()
        for n in 0..<4 {
            let corner = screws[n]
            let dx: CGFloat = n == 0 || n == 3 ? 1 : -1
            let dy: CGFloat = n < 2 ? 1 : -1
            let reversed = n == 1 || n == 3
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: corner.x + dx * u * (reversed ? y : x),
                        y: corner.y + dy * u * (reversed ? x : y))
            }
            let halfX = abs(corner.x - r.midX) / u
            let halfY = abs(corner.y - r.midY) / u
            let h = reversed ? halfX : halfY
            let w = reversed ? halfY : halfX
            let x = (reversed ? insetY : insetX) - 4.1 + inset
            let y = (reversed ? insetX : insetY) - 4.1 + inset
            let radius = 5.95 - inset
            let reachX = min(w, 15)
            let reachY = min(h, 15)
            if n == 0 { path.move(to: at(x,h)) }
            if compact && (!side || reversed || r.width < 54) {
                path.addCurve(to: at(x+4.3,9), control1: at(x,h*0.68), control2: at(x+4.3,13))
                path.addCurve(to: at(-radius,0), control1: at(x+4.3,5), control2: at(-radius,5))
            } else {
                path.addLine(to: at(x,reachY))
                path.addCurve(to: at(-radius,0), control1: at(x,reachY*0.42), control2: at(-radius,6))
            }
            path.addCurve(to: at(0,-radius), control1: at(-radius,-0.552*radius), control2: at(-0.552*radius,-radius))
            if compact && (!side || !reversed || r.width < 54) {
                path.addCurve(to: at(9,y+4.3), control1: at(5,-radius), control2: at(5,y+4.3))
                path.addCurve(to: at(w,y), control1: at(13,y+4.3), control2: at(w*0.68,y))
            } else {
                path.addCurve(to: at(reachX,y), control1: at(6,-radius), control2: at(reachX*0.42,y))
                path.addLine(to: at(w,y))
            }
        }
        path.closeSubpath()
        return path
    }

    func draw(_ g: inout GraphicsContext) {
        let u = unit
        let face = outline()
        let top = CGPoint(x:r.midX, y:r.minY)
        let bottom = CGPoint(x:r.midX, y:r.maxY)
        g.stroke(face, with:.color(silver(0x101c30).opacity(0.8)), lineWidth: 2.9 * u)
        g.fill(face, with:ramp([0xa8b6c6, 0xf3f5f5, 0xe4e9ed, 0xf5f6f5, 0xa5b2bf],top,bottom))
        g.stroke(face, with:polish(r), lineWidth:1.6*u)
        g.stroke(outline(0.31), with:.color(silver(0x243144)), lineWidth:1.27*u)
        g.stroke(outline(1.4), with:.color(silver(0xffffff)), lineWidth:(compact ? 0.83 : 1.28)*u)
        g.stroke(outline(2.61), with:ramp([0x3c4b60,0x627489,0x354255],top,bottom), lineWidth:(compact ? 0.88 : 1.22)*u)
        g.stroke(outline(3.58), with:.color(.white.opacity(0.87)), lineWidth:0.65*u)
    }

    func fasten(_ g: inout GraphicsContext, lit: Bool) {
        for (n, centre) in screws.enumerated() {
            var metal = g
            metal.translateBy(x:centre.x, y:centre.y)
            let s = unit * (side ? 1.05 : 1)
            metal.scaleBy(x:s,y:s)
            func disk(_ radius: CGFloat) -> Path {
                Path(ellipseIn:CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2))
            }
            metal.fill(disk(4.97), with:ramp([0x26364c,0x8896a5,0xffffff],
                     CGPoint(x:-2,y:-4), CGPoint(x:2,y:4)))
            metal.fill(disk(4.13), with:.color(silver(0x05132c)))
            let steel = lit ? [0xcaffff,0x43ceff,0x0061ff,0x002dd9,0x149bff] :
                              [0xb2ddff,0x3e80c8,0x123c7d,0x00153e,0x1e5393]
            metal.fill(disk(3.66),with:ramp(steel,CGPoint(x:-1.6,y:-3.3),CGPoint(x:1.6,y:3.3)))
            metal.rotate(by:.degrees(Double((index * 67 + n * 119 + n*n*11) % 145) - 70))
            let slit = CGRect(x:-3.35,y:-0.73,width:6.7,height:1.46)
            metal.fill(Path(slit.offsetBy(dx:0,dy:0.62)),with:.color(silver(lit ? 0x81efff : 0x6397ce)))
            metal.fill(Path(slit),with:.color(silver(0x010c24)))
        }
    }
}

struct Casework {
    let size: CGSize
    let side: Bool
    var breadth: CGFloat { side ? size.width : size.height }
    var length: CGFloat { side ? size.height : size.width }
    var rect: CGRect { CGRect(origin:.zero,size:size) }
    func border(_ d: CGFloat) -> Path {
        let radius = min(18, min(breadth * 0.24, length * 0.25))
        return Path(roundedRect:rect.inset(d),cornerRadius:max(0,radius-d))
    }
    var bevel: CGFloat { side ? 1.65 : 1.95 }

    func draw(_ g: inout GraphicsContext, texture: CGImage?) {
        g.fill(border(0), with:.color(silver(0x323b48)))
        g.fill(border(0.6), with:polish(rect))
        g.stroke(border(bevel), with:.color(silver(0x364151)), lineWidth:1.05)
        drawField(g, texture: texture)
    }

    // The light mask and the silver must rotate and sample exactly together.
    func drawField(_ g: GraphicsContext, texture: CGImage?) {
        var field = g
        field.clip(to:border(bevel+0.5))
        if side {
            field.translateBy(x:breadth, y:0)
            field.rotate(by:.degrees(90))
        }
        let bounds = CGRect(x:0,y:0,width:length,height:breadth)
        if let texture {
            field.draw(Image(decorative:texture,scale:2), in:bounds)
        } else {
            field.fill(Path(bounds), with:polish(bounds))
        }
    }

    func socket(_ g: inout GraphicsContext, _ button: CGRect, _ lit: Bool, _ down: Bool) {
        let radius = min(button.width,button.height) * 0.5 + (button.height < 20 ? 1.2 : 0)
        let rim = CGRect(x:button.midX-radius,y:button.midY-radius,width:2*radius,height:2*radius)
        let high = rim.shift(-radius*0.3,-radius), low = rim.shift(radius*0.3,radius)
        g.fill(Path(ellipseIn:rim.inset(-1.4)),with:ramp([0x202c3c,0x667582,0xffffff],high,low))
        g.fill(Path(ellipseIn:rim),with:polish(rim))
        let colors = down ? [0x79a8de,0xdcf4ff] : (lit ? [0xffdf99,0xfffcf3,0x70baff] : [0xd5dee8,0xf8fafb,0xe5e9ef])
        g.fill(Path(ellipseIn:rim.inset(1.55)),with:ramp(colors,high,low))
        g.stroke(Path(ellipseIn:rim.inset(1.55)),with:.color(silver(0x445674)),lineWidth:0.85)
    }
}
