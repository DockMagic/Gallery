import DockMagicKit
import SwiftUI

struct AlpineMeadowSkin: DockSkin {
    let id = "alpine-meadow"
    let name = "Alpine Meadow"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .white.opacity(0.32),
                   pressed: ink(0x67b6ee).opacity(0.27), selected: ink(0xffdb72).opacity(0.22),
                   text: ink(0x102849), secondaryText: ink(0x24415c), separator: ink(0x446c85).opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Meadow(c: c) }
}

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

enum Breeze {
    static func sideRidge(width: Double, height: Double) -> CGRect {
        let depth = min(height * 0.8, width * 0.94)
        return CGRect(x: 0, y: height-depth, width: width, height: depth)
    }

    static func noise(_ i: Int) -> Double {
        let n = sin(Double(i)*78.233 + 1.3)*43758.5453
        return n - floor(n)
    }
    static func lift(_ age: Double) -> Double {
        let t = min(1, max(0, age/2.4))
        return sin(.pi*t) * (1 + 0.09*sin(5 * .pi*t))
    }
    static func bend(_ x: Double, _ time: Double, _ focus: CGRect?, _ age: Double) -> Double {
        let wind = 0.14*sin(1.65*time-x*0.046) + 0.065*sin(2.4*time-x*0.13)
        guard let f = focus, x >= f.minX, x <= f.maxX else { return wind }
        return wind + (x < f.midX ? -0.72 : 0.72)*min(1, max(0, age*3))
    }
    static func local(_ r: CGRect, width: Double, height: Double, side: Int) -> CGRect {
        if side == 0 { return r }
        return CGRect(x: side < 0 ? r.minY : height-r.maxY,
                      y: side < 0 ? width-r.maxX : r.minX, width: r.height, height: r.width)
    }
}

private struct Meadow: View {
    let c: SkinContext
    @State private var entered = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var reduced
    var side: Int { c.edge == .bottom ? 0 : (c.edge == .left ? -1 : 1) }
    var length: Double { side == 0 ? c.size.width : c.size.height }
    var h: Double { side == 0 ? c.size.height : c.size.width }
    var focus: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return Breeze.local(c.tiles[i], width: c.size.width, height: c.size.height, side: side)
    }
    func orientFlowers(_ g: inout GraphicsContext) {
        if side < 0 { g.translateBy(x: h, y: 0); g.rotate(by: .degrees(90)) }
        if side > 0 { g.translateBy(x: 0, y: length); g.rotate(by: .degrees(-90)) }
    }
    var body: some View {
        ZStack {
            Canvas { g, _ in
                if side == 0 {
                    landscape(&g)
                } else {
                    var scene = g
                    sideLandscape(&scene)
                }
                var verge = g
                orientFlowers(&verge)
                verge.fill(Path(CGRect(x: 0, y: h-3, width: length, height: 3)), with: .color(ink(0x539147)))
                for r in c.occupied {
                    let active = focus == Breeze.local(r, width: c.size.width, height: c.size.height, side: side)
                    let p = Path(roundedRect: r, cornerRadius: min(8, r.height*0.24))
                    g.fill(p, with: .color(ink(active ? 0xfff9d8 : 0xf7fdff).opacity(active ? 0.83 : 0.62)))
                    g.stroke(p, with: .color(active ? ink(0x2879aa) : .white.opacity(0.6)), lineWidth: active ? 1.6 : 0.65)
                }
            }
            DMAnimation(c, fps: 9) { t in
                let age = reduced ? 3.0 : Date().timeIntervalSince(entered)
                Canvas { g, _ in
                    orientFlowers(&g)
                    grass(&g, t, age)
                    if let f = focus { butterfly(&g, f, age) }
                }
            }
        }
        .onChange(of: c.hoveredIndex) { _, i in
            if i != nil { entered = Date() }
        }
    }

    func landscape(_ g: inout GraphicsContext) {
        let bounds = CGRect(x: 0, y: 0, width: length, height: h)
        g.fill(Path(bounds), with: .linearGradient(Gradient(colors: [ink(0x92d5fa), ink(0xe5f8ff), ink(0xfff7cf)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        func poly(_ points: [CGPoint], _ rgb: Int) {
            var p = Path()
            p.addLines(points)
            p.closeSubpath()
            g.fill(p, with: .color(ink(rgb)))
        }
        for i in 0...Int(length/h)+1 {
            let x = (Double(i)-0.36)*h
            let y = (0.08+0.35*Breeze.noise(i))*h
            func pt(_ a: Double, _ b: Double) -> CGPoint { CGPoint(x: x+a*h, y: y+b*(h-y)) }
            poly([pt(-1.2,1),pt(-0.48,0.42),pt(-0.36,0.4),pt(0,0),pt(0.24,0.27),pt(0.31,0.25),pt(1.2,1)],0xaacde0)
            poly([pt(-1.2,1),pt(-0.48,0.42),pt(-0.36,0.4),pt(0,0),pt(-0.09,0.42),pt(0.13,1)],0xd0e4eb)
            poly([pt(-0.36,0.4),pt(0,0),pt(0.24,0.27),pt(0.31,0.25),pt(0.49,0.405),pt(0.28,0.34),pt(0.25,0.45),pt(0.04,0.22),pt(-0.1,0.49),pt(-0.14,0.29)],0xf9ffff)
        }
        for j in 0...1 {
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: h))
            for x in stride(from: 0.0, through: length+4, by: 4) {
                let wave = sin(x/h*2.3+Double(j)*3) + 0.45*cos(x/h*4)
                hill.addLine(to: CGPoint(x: x, y: h*(0.72+Double(j)*0.12+wave*0.071)))
            }
            hill.addLine(to: CGPoint(x: length, y: h))
            g.fill(hill, with: .color(ink(j == 0 ? 0x98c9bc : 0xbcdc83)))
        }
    }

    // Keep gravity in screen coordinates, with a compact mountain range at the foot.
    func sideLandscape(_ g: inout GraphicsContext) {
        let ridge = Breeze.sideRidge(width: h, height: length)
        let sky = Gradient(colors: [ink(0x92d5fa), ink(0xc7ecff), ink(0xe5f8ff)])
        g.fill(Path(CGRect(origin: .zero, size: c.size)), with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: ridge.midY)))
        g.translateBy(x: 0, y: ridge.minY)
        g.scaleBy(x: ridge.width, y: ridge.height)
        func layer(_ color: Int, _ points: [(Double,Double)]) {
            var p = Path()
            p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            p.closeSubpath()
            g.fill(p, with: .color(ink(color)))
        }
        layer(0xb7d5e7, [(0,0.38),(0.23,0.18),(0.5,0.42),(0.85,0.12),(1,0.29),(1,1),(0,1)])
        layer(0xffffff, [(0.09,0.30),(0.23,0.18),(0.37,0.31),(0.23,0.26),(0.19,0.31),(0.17,0.27)])
        layer(0xffffff, [(0.7,0.25),(0.85,0.12),(1,0.29),(0.89,0.23),(0.87,0.29),(0.81,0.21)])
        layer(0x94bad3, [(0,0.54),(0.3,0.23),(0.51,0),(0.69,0.22),(0.74,0.24),(1,0.53),(1,1),(0,1)])
        layer(0xc9e2ee, [(0,0.54),(0.51,0),(0.46,0.3),(0.55,0.7),(0,0.8)])
        layer(0xfaffff, [(0.25,0.27),(0.51,0),(0.69,0.22),(0.74,0.24),(0.82,0.33),(0.62,0.24),(0.57,0.29),(0.5,0.15),(0.38,0.34),(0.4,0.21)])
        for j in 0...1 {
            let y = j == 0 ? 0.52 : 0.7
            let d = j == 0 ? 0.15 : -0.13
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: y+d))
            hill.addCurve(to: CGPoint(x: 1, y: y-d), control1: CGPoint(x: 0.45, y: y+d*0.8), control2: CGPoint(x: 0.6, y: y-d))
            hill.addLine(to: CGPoint(x: 1, y: 1))
            hill.addLine(to: CGPoint(x: 0, y: 1))
            g.fill(hill, with: .color(ink(j == 0 ? 0x98c9bc : 0xbcdc83)))
        }
    }

    func grass(_ g: inout GraphicsContext, _ t: Double, _ age: Double) {
        let scale = min(1.25, max(0.69, h/50))
        let f = focus
        var blades = [Path(),Path(),Path()]
        var flowers = [Path(),Path(),Path()]
        var pollen = Path()
        for i in 0...Int(length/(1.45*scale)) {
            let x = Double(i)*1.45*scale
            let bloom = i%5 == 1 + Int(3*Breeze.noise(i/5+413))
            let height = scale*((bloom ? 3.1 : 2.2)+Breeze.noise(i)*3.7)
            let lean = Breeze.bend(x,t,f,age) + 0.55*(Breeze.noise(i+312)-0.5)
            let tip = CGPoint(x: x+lean*height, y: h-height/sqrt(1+lean*lean))
            let k = i%3
            blades[k].move(to: CGPoint(x: x-scale,y: h))
            blades[k].addLine(to: tip)
            blades[k].addLine(to: CGPoint(x: x+scale,y: h))
            if bloom {
                let r = scale*(0.78+0.53*Breeze.noise(i+92))
                for a in 0..<5 {
                    let angle = Double(a)*1.257+Double(i)
                    flowers[Int(3*Breeze.noise(i+122))].addEllipse(in: CGRect(x: tip.x+r*cos(angle)-r, y: tip.y+r*sin(angle)-r, width: r*2, height: r*2))
                }
                pollen.addEllipse(in: CGRect(x: tip.x-r*0.68,y: tip.y-r*0.68,width: r*1.36,height: r*1.36))
            }
        }
        for (i,color) in [0x38835a,0x7eb83c,0xa5cf52].enumerated() { g.fill(blades[i],with: .color(ink(color))) }
        for (i,color) in [0xffdf29,0xffffff,0x4979ef].enumerated() { g.fill(flowers[i],with: .color(ink(color))) }
        g.fill(pollen,with: .color(ink(0xffad19)))
    }

    func butterfly(_ g: inout GraphicsContext, _ f: CGRect, _ age: Double) {
        let age = min(2.4, max(0, age))
        let up = Breeze.lift(age)
        let x = f.maxX+5 < length ? f.maxX+2 : f.minX-2
        let flutter = sin(age*17)*min(1, up*3)
        g.translateBy(x: min(length-6,max(6,x))+up*sin(7*age)*1.4, y: h-7-up*h*0.53)
        g.rotate(by: .degrees(14+up*18*sin(age*6)))
        for sign in [-1.0,1.0] {
            var wing = g
            wing.scaleBy(x: sign*(0.94+0.30*flutter),y: 1)
            for r in [CGRect(x: 0,y: -1,width: 4,height: 4), CGRect(x: 0,y: -5,width: 5.2,height: 6)] {
                wing.fill(Path(ellipseIn: r),with: .color(ink(r.minY < -2 ? 0xffb52f : 0xff873d)))
                wing.stroke(Path(ellipseIn: r),with: .color(ink(0x633b32)),lineWidth: 0.7)
            }
        }
        g.fill(Path(ellipseIn: CGRect(x: -0.8,y: -3,width: 1.6,height: 6)), with: .color(ink(0x352b44)))
    }
}
