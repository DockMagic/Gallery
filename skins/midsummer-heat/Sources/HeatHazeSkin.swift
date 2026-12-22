import DockMagicKit
import SwiftUI

struct HeatHazeSkin: DockSkin {
    let id = "heat-haze"
    let name = "Heat Haze"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Noon.rgb(0x268aba).opacity(0.10),
                   text: Noon.rgb(Noon.ink), secondaryText: Noon.rgb(Noon.label),
                   separator: Noon.rgb(0x925215).opacity(0.28))
    }

    func background(_ c: SkinContext) -> some View {
        let scene = Prairie(c: c)
        return ZStack {
            Canvas { ctx, size in scene.land(&ctx, size) }
            DMAnimation(c, fps: 8) { time in
                Canvas { ctx, size in scene.air(&ctx, size, time) }
            }
            Canvas { ctx, _ in scene.plates(&ctx) }
        }
    }
}

enum Noon {
    static let ink = 0x381c0b, label = 0x593411
    static let cream = 0xfff5bf, blue = 0x9bdcff, deep = 0x83c9ef
    static func rgb(_ n: Int) -> Color {
        Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
    }
    static func angle(_ t: Double, _ ring: Int) -> Double {
        t * 360 / (ring == 0 ? 48 : -72)
    }
    static func shadeAtBase(_ r: CGRect?, height: CGFloat, unit: CGFloat, side: Bool) -> CGRect? {
        guard side, let r else { return r }
        return r.maxY >= height-unit*0.21 ? r : nil
    }
    static func strength(_ x: CGFloat, shade: CGRect?) -> CGFloat {
        guard let r = shade else { return 1 }
        return min(1, max(0, max(r.minX-x, x-r.maxX)/12))
    }
    static func wave(_ x: Double, _ t: Double) -> Double {
        0.6*sin(x*0.16-t*1.45) + 0.4*sin(x*0.29+t*1.1)
    }
}

struct SunSpot {
    let bounds: CGRect
    var center: CGPoint { CGPoint(x: bounds.midX, y: bounds.midY) }
    var radius: CGFloat { bounds.width / 2 }

    // Fit the full orbit once per layout, including stroke and space for the hover outline.
    static func fit(size: CGSize, side: Bool, preferRight: Bool, obstacles: [CGRect]) -> SunSpot? {
        let u = min(size.width, size.height)
        let blocked = obstacles.map { $0.insetBy(dx: side ? -3 : -5, dy: -3) }
        let limit = side ? min(u*0.65, size.height-u*0.6) : u*0.55
        let margin = max(3, u*0.08)
        for d in stride(from: floor(u*0.52), through: 7, by: -1) {
            let last = size.width-margin-d
            let xs = [margin, last] + blocked.flatMap { [$0.maxX, $0.minX-d] }
            let ys = [margin] + blocked.map { $0.maxY }.filter { $0 >= margin && $0+d <= limit }
            for y in ys.sorted() where y+d <= limit {
                for x in xs.sorted(by: { preferRight ? $0 > $1 : $0 < $1 }) where x >= margin && x <= last {
                    guard side || x+d <= u || x >= size.width-u*1.6 else { continue }
                    let box = CGRect(x: x, y: y, width: d, height: d)
                    if !blocked.contains(where: { $0.intersects(box.insetBy(dx: 0.01, dy: 0.01)) }) {
                        return SunSpot(bounds: box)
                    }
                }
            }
        }
        return nil
    }
}

private struct Prairie {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var unit: CGFloat { min(c.size.width, c.size.height) }
    let sun: SunSpot?

    init(c: SkinContext) {
        self.c = c
        let controls = [c.pinButton, c.addButton, c.settingsButton, c.separator].compactMap { $0 }
        sun = SunSpot.fit(size: c.size, side: c.edge != .bottom, preferRight: c.edge == .right,
                          obstacles: c.tiles + controls)
    }
    var shade: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i].insetBy(dx: -1, dy: -1)
    }

    func land(_ g: inout GraphicsContext, _ s: CGSize) {
        let h = s.height, w = s.width, u = unit
        let line = h - u * (side ? 0.55 : 0.18)
        let sky = [0xffce38, 0xffed79, 0xfff5aa, 0xffcb48].map(Noon.rgb)
        g.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: sky),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: line)))
        let field = CGRect(x: 0, y: line, width: w, height: h-line)
        g.fill(Path(field), with: .linearGradient(Gradient(colors: [Noon.rgb(0xffb533), Noon.rgb(0xda6922)]),
            startPoint: CGPoint(x: 0,y: line), endPoint: CGPoint(x: 0,y: h)))
        g.fill(Path(CGRect(x: 0,y: line,width: w,height: 0.9)), with: .color(Noon.rgb(0xfff6bb)))
        if let sun {
            let r = sun.radius
            g.fill(Path(ellipseIn: sun.bounds), with: .radialGradient(
                Gradient(colors: [.white.opacity(0.48), .white.opacity(0)]),
                center: sun.center, startRadius: 0, endRadius: r))
            let inset = r * (r < 5 ? 0.16 : 0.48)
            g.fill(Path(ellipseIn: sun.bounds.insetBy(dx: inset, dy: inset)), with: .color(.white))
        }

        // Seed heads and bent blades in two depths, with irregular clumps.
        var seed: UInt32 = 427
        func random() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 8)/16777216
        }
        for layer in 0...1 {
            var grass = Path()
            var x: CGFloat = -3
            while x < w {
                let y = layer == 0 ? line+u*0.055 : h+1
                let length = u * (0.06+random()*0.19) * (side ? 1.85 : 1)
                for j in 0...3 {
                    let tip = CGPoint(x: x+u*(CGFloat(j)-1.1)*0.079, y: y-length*(0.42+random()*0.64))
                    grass.move(to: CGPoint(x: x-0.7,y: y))
                    grass.addQuadCurve(to: tip, control: CGPoint(x: x,y: tip.y+length*0.3))
                    grass.addLine(to: CGPoint(x: x+0.8,y: y))
                    grass.closeSubpath()
                    if j == 2 && random() > 0.53 {
                        grass.addEllipse(in: CGRect(x: tip.x-0.8,y: tip.y-2.6,width: 1.6,height: 3.6))
                    }
                }
                x += max(2,u*(0.06+random()*0.22))
            }
            g.fill(grass, with: .color(Noon.rgb(layer == 0 ? 0xe99b18 : 0xa84a13).opacity(0.8)))
        }
    }

    func air(_ g: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let u = unit
        if let sun, sun.radius >= 5 {
            let count = sun.radius >= 7 ? 2 : 1
            for i in 0..<count {
                let a = Noon.angle(t,i)
                let r = sun.radius * (i == count-1 ? 0.91 : 0.72)
                for offset in [0.0, 120, 240] {
                    var arc = Path()
                    arc.addArc(center: sun.center, radius: r, startAngle: .degrees(a+offset),
                               endAngle: .degrees(a+offset+88), clockwise: false)
                    g.stroke(arc, with: .color(.white), lineWidth: min(1.2, sun.radius*0.14))
                }
            }
        }
        let stop = Noon.shadeAtBase(shade, height: s.height, unit: u, side: side)
        let base = s.height-u*(side ? 0.17 : 0.076)
        for row in 0...1 {
            var band = Path()
            let n = max(1,Int(ceil(s.width/3)))
            for i in 0...n {
                let x = s.width*CGFloat(i)/CGFloat(n)
                let strength = Noon.strength(x, shade: stop)
                let delta = Noon.wave(x+Double(row)*14,t)*strength
                let y = base+u*(0.045*CGFloat(row)+0.032*delta)
                let p = CGPoint(x: x,y: y)
                if i == 0 { band.move(to: p) } else { band.addLine(to: p) }
            }
            band.addLine(to: CGPoint(x: s.width,y: s.height))
            band.addLine(to: CGPoint(x: 0,y: s.height))
            band.closeSubpath()
            g.fill(band, with: .color(Noon.rgb(row == 0 ? 0xffef94 : 0xf5891e).opacity(0.85)))
        }
    }

    func plates(_ g: inout GraphicsContext) {
        func plate(_ frame: CGRect, _ hover: Bool, _ down: Bool) {
            let active = hover || down
            let rect = frame.insetBy(dx: -0.6,dy: -0.6)
            let radius = min(unit*0.17,min(rect.width,rect.height)*0.28)
            let p = Path(roundedRect: rect, cornerRadius: radius)
            let fill = down ? Noon.deep : active ? Noon.blue : Noon.cream
            g.fill(p, with: .color(Noon.rgb(fill).opacity(active ? 1 : 0.79)))
            g.stroke(p, with: .color(active ? Noon.rgb(0x2488b8) : .white.opacity(0.72)), lineWidth: active ? 1.4 : 0.8)
        }
        for (i,r) in c.tiles.enumerated() { plate(r,c.hoveredIndex == i,c.pressedIndex == i) }
        if let r = c.addButton { plate(r,c.hoveredControl == .add,c.pressedControl == .add) }
        if let r = c.settingsButton { plate(r,c.hoveredControl == .settings,c.pressedControl == .settings) }
        if let r = c.pinButton { plate(r,c.hoveredControl == .pin,c.pressedControl == .pin) }
    }
}
