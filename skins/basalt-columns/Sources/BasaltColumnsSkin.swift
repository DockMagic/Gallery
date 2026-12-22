import DockMagicKit
import SwiftUI

struct BasaltColumnsSkin: DockSkin {
    let id = "basalt-columns"
    let name = "Basalt Columns"
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .black.opacity(0.16),
                   selected: foam.opacity(0.08), text: .white, secondaryText: .white,
                   separator: foam.opacity(0.52))
    }
    func background(_ c: SkinContext) -> some View { Shore(c: c) }
}

private let foam = Color(red: 0.69, green: 0.87, blue: 0.84)

enum Tide {
    static func phase(_ t: Double) -> Double {
        min(1, t.truncatingRemainder(dividingBy: 16) / 7)
    }
    static func count(_ width: CGFloat) -> Int {
        max(2, Int((width / 21).rounded()))
    }
    static func light(_ noise: Double, _ lift: CGFloat, _ front: Bool) -> Double {
        0.34 + 0.032*noise + lift*0.04 + (front ? 0.012 : 0)
    }
    static func sample(_ key: Int) -> Double {
        let raw = sin(Double(key + 17) * 12.9898) * 43758.5453
        return raw - floor(raw)
    }
    static func elevation(_ key: Int, _ step: CGFloat) -> CGFloat {
        (sample(key) - 0.5) * step * 0.56
    }
    static func crest(_ f: Double, _ u: Double) -> Double {
        2.9 + 0.95*sin(f*16 - u*9) + 0.52*cos(f*38 + u*13) + 0.24*sin(f*81)
    }
    static func slate(_ value: Double) -> Color {
        Color(red: value * 0.76, green: value * 0.89, blue: value)
    }
}

private struct Shore: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.035, green: 0.065, blue: 0.09),
                                    Color(red: 0.07, green: 0.18, blue: 0.2)],
                           startPoint: .top, endPoint: .bottom)
            ForEach(c.tiles.indices, id: \.self) { i in
                bed(c.tiles[i], i, c.hoveredIndex == i || c.pressedIndex == i)
            }
            if let r = c.addButton { bed(r, 7, c.hoveredControl == .add) }
            if let r = c.settingsButton { bed(r, 8, c.hoveredControl == .settings) }
            if let r = c.pinButton { bed(r, 9, c.hoveredControl == .pin) }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, s in
                    let u = Tide.phase(t + 1.0)
                    guard u < 1 else { return }
                    let length = min(420, s.width * 0.95)
                    let x = (s.width + length) * u - length
                    var wave = Path()
                    var froth = Path()
                    for j in 0...100 {
                        let f = Double(j) / 100
                        let y = s.height - Tide.crest(f, u)
                        let p = CGPoint(x: x + f * length, y: y)
                        if j == 0 { wave.move(to: p) } else { wave.addLine(to: p) }
                        if j % 3 == 0 {
                            let d = 0.6 + Tide.sample(j)*1.8
                            froth.addEllipse(in: CGRect(x: p.x, y: y - d*0.82, width: d*1.5, height: d))
                        }
                    }
                    let ink = GraphicsContext.Shading.linearGradient(
                        Gradient(colors: [.clear, foam, .white, foam, .clear]),
                        startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + length, y: 0))
                    g.drawLayer { wash in
                        wash.translateBy(x: 0, y: 1.6)
                        wash.opacity = 0.56
                        wash.stroke(wave, with: ink, lineWidth: 3.3)
                    }
                    g.stroke(wave, with: ink, lineWidth: 2.1)
                    g.fill(froth, with: ink)
                }
            }
        }.clipped()
    }
    func bed(_ r: CGRect, _ seed: Int, _ active: Bool) -> some View {
        let side = c.edge != .bottom
        let w = min(c.size.width - 6, r.width + (side ? (r.width < 32 ? -1 : 0) : 1))
        let h = max(14, r.height + (side ? 1 : (r.height < 32 ? 0 : 6)))
        return Columns(seed: seed, lift: active ? 1 : 0)
            .frame(width: w, height: h)
            .animation(reduce ? nil : .easeInOut(duration: 0.32), value: active)
            .position(x: r.midX, y: r.midY)
    }
}

private struct Columns: View, Animatable {
    let seed: Int
    var lift: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let n = Tide.count(w)
            let pitch = w / CGFloat(n)
            let top = 3 * (1 - lift)
            let rows = max(1, Int(((h - 3) / 21).rounded()))
            let step = (h - 3) / CGFloat(rows)
            let ry = min(pitch * 0.27, step * 0.31)
            func polygon(_ points: [CGPoint]) -> Path {
                Path { p in p.addLines(points); p.closeSubpath() }
            }
            let cut = min(6, w * 0.15, h * 0.14)
            let shape = polygon([CGPoint(x: cut,y: top), CGPoint(x: w-cut,y: top),
                                 CGPoint(x: w,y: top+cut), CGPoint(x: w,y: h-cut),
                                 CGPoint(x: w-cut,y: h), CGPoint(x: cut,y: h),
                                 CGPoint(x: 0,y: h-cut), CGPoint(x: 0,y: top+cut)])
            g.clip(to: shape)
            g.fill(shape, with: .color(Tide.slate(0.075)))
            // Project each terrace from back to front. Nearer rock hides the
            // lower portions of the long vertical faces behind it.
            for row in 0..<rows {
                let front = row == rows - 1
                let shift = (rows - row).isMultiple(of: 2)
                for col in 0..<(shift ? n+1 : n) {
                    let key = seed * 7907 + row * 331 + col * 13
                    let noise = Tide.sample(key + 1)*2 - 1
                    let x = (CGFloat(col) + (shift ? 0 : 0.5)) * pitch
                    let y = top + (CGFloat(row) + 0.37) * step + Tide.elevation(key, step)
                    let a = pitch * 0.5 - 0.32
                    let tilt = 0.12 + Tide.sample(key + 2)*0.24
                    func pt(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint {
                        CGPoint(x: x + dx*a, y: y + (dy - dx*tilt)*ry)
                    }
                    let l = pt(-1,0.36), m = pt(0.19,1), r = pt(1,0.42)
                    let cap = polygon([pt(-0.19,-1),pt(1,-0.36),r,m,l,pt(-1,-0.42)])
                    let base = h + 2
                    let b = CGPoint(x: m.x,y: base)
                    let v = Tide.light(noise, lift, front)
                    func wall(_ p: CGPoint, _ q: CGPoint, _ shade: Double) {
                        let face = polygon([p,q,CGPoint(x: q.x,y: base),CGPoint(x: p.x,y: base)])
                        g.fill(face, with: .linearGradient(
                            Gradient(colors: [Tide.slate(shade),Tide.slate(shade*0.52)]),
                            startPoint: m, endPoint: CGPoint(x: m.x,y: m.y+step*0.72)))
                    }
                    wall(l,m,v*0.74)
                    wall(m,r,v*0.39)
                    var seam = Path()
                    seam.addLines([m,b])
                    g.stroke(seam, with: .color(foam.opacity(0.17)), lineWidth: 0.7)
                    g.fill(cap, with: .linearGradient(Gradient(colors: [Tide.slate(v+0.045),Tide.slate(v-0.035)]),
                                                     startPoint: pt(-1,-1), endPoint: pt(1,1)))
                    var lip = Path()
                    lip.addLines([l,m,r])
                    g.stroke(lip, with: .color(foam.opacity(0.27)), lineWidth: 0.8)
                }
            }
            let veil = Tide.slate(0.18)
            g.fill(shape, with: .linearGradient(
                Gradient(colors: [.clear, veil.opacity(0.37), veil.opacity(0.46), veil.opacity(0.37), .clear]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            g.stroke(shape, with: .color(foam.opacity(0.26+lift*0.71)), lineWidth: 1.4+lift*1.6)
            if lift > 0 {
                let bursts = max(1, Int(w / 66))
                let span = w / CGFloat(bursts)
                for i in 0..<bursts {
                    let key = seed * 701 + i * 107
                    let center = span * (Double(i) + 0.23 + Tide.sample(key)*0.54)
                    let height = min(h*0.16, 10) * (0.65 + Tide.sample(key+1)*0.35)
                    for j in 0..<32 {
                        let k = key + j*3 + 2
                        let air = j >= 20
                        let dx = Tide.sample(k)*2 - 1
                        let plume = (1 - abs(dx)*0.73) * height
                        let rise = plume * (air ? 0.55 + Tide.sample(k+1) : 0.42*Tide.sample(k+1))
                        let d = (air ? 0.85 : 2.2) + Tide.sample(k+2)*(air ? 1.65 : 3.8)
                        let x = center + dx * min(span*0.42, 26) * lift
                        let y = h - lift * (1 + rise)
                        let drop = CGRect(x: x-d/2, y: y-d*0.4, width: d, height: d*(air ? 1.1 : 0.72))
                        g.fill(Path(ellipseIn: drop), with: .color(foam.opacity(lift * (air ? 0.94 : 0.59))))
                    }
                }
            }
        }
    }
}
