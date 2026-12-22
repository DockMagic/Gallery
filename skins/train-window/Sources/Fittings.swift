import SwiftUI

func vertical(_ colors: [Color], _ r: CGRect) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: r.midX, y: r.minY),
                    endPoint: CGPoint(x: r.midX, y: r.maxY))
}

func wood(_ g: inout GraphicsContext, _ size: CGSize, side: Bool) {
    let rect = CGRect(origin: .zero, size: size)
    let stain = [0x421810,0xac5530,0x783218,0x581e13,0x863e20,0x481a10,0xa85126,0x521d10].map {ink($0)}
    let end = side ? CGPoint(x: size.width, y: 0) : CGPoint(x: 0,y: size.height)
    g.fill(Path(rect), with: .linearGradient(Gradient(colors: stain),startPoint: .zero,endPoint: end))
    var grain = Path()
    let breadth = side ? size.width : size.height
    let length = side ? size.height : size.width
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { side ? CGPoint(x: y,y: x) : CGPoint(x: x,y: y) }
    for i in stride(from: CGFloat(2), through: breadth, by: 3.2) {
        grain.move(to: point(0, i))
        for j in stride(from: CGFloat(0), to: length, by: 140) {
            grain.addCurve(to: point(j+140,i),control1: point(j+50,i+4*sin(i)),control2: point(j+104,i-3))
        }
    }
    g.stroke(grain, with: .color(ink(0x2d0a04,0.38)),lineWidth: 1.1)
    let bead = Path(roundedRect: rect.insetBy(dx: 1.6,dy: 1.6), cornerRadius: 11.5)
    g.stroke(bead, with: .color(ink(0x311309)),lineWidth: 3)
    g.stroke(bead, with: vertical([ink(0xffdc86),ink(0xa65b22),ink(0xfec071)],rect),lineWidth: 1.3)
}

func rim(_ g: inout GraphicsContext, _ p: Pane) {
    let r = p.rect
    let path = p.path
    let brass = [0xffe297,0xb56625,0xffe895,0x986021,0xffcf73].map { ink($0) }
    g.stroke(path,with: .color(ink(0x2a0c07)),lineWidth: 6)
    if p.hot {
        g.stroke(path,with: .color(ink(0xff8215)),lineWidth: 5.4)
        g.stroke(path,with: .color(ink(p.down ? 0xffcc63 : 0xfff6af)),lineWidth: 3.3)
    } else {
        g.stroke(path,with: vertical(brass,r),lineWidth: 2.5)
    }
}

func lamp(_ original: GraphicsContext, _ p: Pane) {
    var g = original
    let r = p.rect
    let k = p.scale
    let narrow = r.width <= 1.65 * r.height
    g.translateBy(x: r.midX, y: r.minY - min(2.5, k * (narrow ? 2.6 : 1.5)))
    g.scaleBy(x: k,y: k)
    let s: CGFloat = (p.hot ? 1.12 : 0.91) * (r.width <= 1.2*r.height ? 0.85 : 1)
    g.scaleBy(x: s, y: narrow ? min(0.84,s) : s)
    let shade = polygon([(-6,2),(6,2),(11,11),(-11,11)])
    let cap = Path(roundedRect: CGRect(x: -5,y: -2,width: 10,height: 6), cornerRadius: 2)
    let bulb = Path(ellipseIn: CGRect(x: -4.4, y: 6,width: 8.8,height: 8.8))
    let edge = ink(0x431b0b)
    if p.hot {
        let pool = Path(ellipseIn: CGRect(x: -28,y: 0,width: 56,height: 32))
        g.fill(pool,with: .radialGradient(Gradient(colors: [ink(0xffb41c,0.78),ink(0xff8c0f,0)]),
                                           center: CGPoint(x: 0,y: 9),startRadius: 2,endRadius: narrow ? 16 : 21))
    }
    g.fill(cap,with: .color(ink(0x9b561a)))
    g.stroke(cap,with: .color(edge),lineWidth: 1.2)
    g.fill(bulb,with: .color(ink(p.hot ? 0xfffee4 : 0xffc56d)))
    g.stroke(bulb,with: .color(p.hot ? ink(0xffdc56) : edge),lineWidth: 1)
    let glass = p.hot ? [0xff9a13,0xfffa91,0xff9a13] : [0x894319,0xe89a45,0x894319]
    g.fill(shade,with: .linearGradient(Gradient(colors: glass.map { ink($0) }),
                                         startPoint: CGPoint(x: -9,y: 0),endPoint: CGPoint(x: 9,y: 0)))
    g.stroke(shade,with: .color(p.hot ? ink(0xffffbe) : edge),lineWidth: 1.6)
    g.fill(Path(CGRect(x: -11.6,y: 10,width: 23.2,height: 2)),with: .color(ink(p.hot ? 0xfffdca : 0xf4be67)))
}

func drapes(_ original: GraphicsContext, _ p: Pane, swing: CGFloat) {
    let r = p.rect
    let k = p.scale
    for sign: CGFloat in [1,-1] {
        var g = original
        g.translateBy(x: sign > 0 ? r.minX : r.maxX, y: r.minY)
        g.scaleBy(x: k * sign, y: k)
        let width: CGFloat = p.hot ? 21 : 16
        let pull = p.hot ? 5.2 + 1.8 * swing * sign : 3.5
        let hem = p.hot ? 10 + 4 * swing * sign : 6
        let drop: CGFloat = p.hot ? 53 : 48
        var cloth = Path()
        cloth.move(to: CGPoint(x: 0, y: 16))
        cloth.addQuadCurve(to: CGPoint(x: 16,y: 0),control: .zero)
        cloth.addLine(to: CGPoint(x: width,y: 0))
        cloth.addQuadCurve(to: CGPoint(x: pull,y: 31),control: CGPoint(x: width-1,y: 17))
        cloth.addQuadCurve(to: CGPoint(x: hem,y: drop-2),control: CGPoint(x: pull+1,y: 43))
        cloth.addQuadCurve(to: CGPoint(x: 0,y: drop),control: CGPoint(x: hem/2,y: drop+2))
        cloth.closeSubpath()
        let shades = p.hot ? [0xa21126,0xff5039,0xb32023] : [0x580d1b,0xbc3241,0x761023]
        g.fill(cloth,with: vertical(shades.map { ink($0) },CGRect(x: 0,y: 0,width: width,height: drop)))
        g.stroke(cloth,with: .color(ink(0x460d18)),lineWidth: 1.1)
        g.fill(polygon([(3,10),(width*0.69,3),(pull*0.5,31),(hem*0.55,drop-1),(1,drop-1),(2,31)]),
               with: .color(ink(0x410d24,0.65)))
        g.fill(polygon([(0,29),(pull+2,28),(pull+2,32),(0,34)]),with: .color(ink(0xffcc60)))
    }
}
