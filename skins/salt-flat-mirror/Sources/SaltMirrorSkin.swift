import DockMagicKit
import SwiftUI

struct SaltMirrorSkin: DockSkin {
    let id = "salt-mirror"
    let name = "Salt Mirror"
    var colors: SkinColors {
        SkinColors(hover: .white.opacity(0.14), pressed: SaltWater.ink.opacity(0.12),
                   selected: .white.opacity(0.32), text: SaltWater.ink,
                   secondaryText: SaltWater.muted, separator: SaltWater.ink.opacity(0.28))
    }
    func background(_ c: SkinContext) -> some View { SaltWater(c: c) }
}

struct SaltWater: View {
    let c: SkinContext
    static let ink = Color(red: 0.105, green: 0.18, blue: 0.26)
    static let muted = Color(red: 0.21, green: 0.29, blue: 0.38)
    static let blue = Color(red: 0.67, green: 0.84, blue: 0.98)
    static let rose = Color(red: 1, green: 0.81, blue: 0.86)
    static let lake = Color(red: 0.64, green: 0.82, blue: 0.94)
    @State private var entry = Date.distantPast

    static func wave(_ age: Double) -> Double {
        let remaining = max(0, min(1, 1 - age / 1.65))
        return remaining * remaining
    }

    static func drift(_ time: Double, _ speed: Double, _ offset: Double, _ span: Double) -> Double {
        let turns = (time * speed + offset) / span
        return (turns - floor(turns)) * span
    }

    var focus: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }

    var body: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: Self.blue, location: 0),
                .init(color: Color(red: 0.87, green: 0.87, blue: 0.98), location: 0.23),
                .init(color: Self.rose, location: 0.4),
                .init(color: Color(red: 1, green: 0.94, blue: 0.86), location: 0.5),
                .init(color: Self.rose, location: 0.60),
                .init(color: Color(red: 0.84, green: 0.86, blue: 0.96), location: 0.77),
                .init(color: Self.lake, location: 1)
            ], startPoint: .top, endPoint: .bottom)
            Canvas { g, size in
                let w = size.width, h = size.height
                g.fill(Path(CGRect(x: 0, y: h/2 - 0.5, width: w, height: 1)), with: .color(.white.opacity(0.86)))
                ridges(&g, size)
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, size in
                    let age = Date().timeIntervalSince(entry)
                    clouds(&g, size, t, age)
                    if let r = focus { shimmer(&g, r, age) }
                }
            }
        }
        .clipped()
        .onChange(of: c.hoveredIndex) { entry = Date() }
    }

    // Each pair of adjacent rows shares the same perturbed zigzag.
    func ridges(_ g: inout GraphicsContext, _ s: CGSize) {
        let u = min(s.width, s.height)
        let step = u * 0.48
        guard step > 0 else { return }
        let side = c.edge != .bottom
        let depth = side ? s.height * 0.49 : u * 0.29
        let count = Int(s.width / step) + 3
        var p = Path()
        func node(_ i: Int, _ row: Int) -> CGPoint {
            let noise = sin(Double(i * 37 + row * 83))
            let x = (Double(i) * 0.5 + 0.06 * noise) * step
            let dip = (i + row).isMultiple(of: 2) ? 0.0 : 0.25
            let y = (Double(row) + dip + noise * 0.09 - 0.36) * u * 0.16
            return CGPoint(x: x, y: s.height - y)
        }
        for row in 0...Int(depth / (u * 0.16)) {
            p.move(to: node(-1,row))
            for i in 0...(count * 2) {
                let a = node(i,row)
                p.addLine(to: a)
                if !(i + row).isMultiple(of: 2) {
                    p.addLine(to: node(i,row+1))
                    p.move(to: a)
                }
            }
        }
        let bottom = CGPoint(x: 0, y: s.height)
        let end = CGPoint(x: 0, y: s.height - min(depth,u * 0.52))
        g.stroke(p, with: .linearGradient(Gradient(colors: [.white.opacity(0.97), .white.opacity(0.0)]), startPoint: bottom, endPoint: end), lineWidth: 1.15)
        if side {
            for x in [0.0, s.width] {
                let inner = x == 0 ? u * 0.28 : x - u * 0.28
                g.stroke(p, with: .linearGradient(Gradient(colors: [.white.opacity(0.86), .white.opacity(0)]), startPoint: CGPoint(x:x,y:0), endPoint: CGPoint(x:inner,y:0)), lineWidth: 1)
            }
        }
    }

    func clouds(_ g: inout GraphicsContext, _ s: CGSize, _ t: Double, _ age: Double) {
        let u = min(s.width,s.height)
        guard u > 0 else { return }
        let side = c.edge != .bottom
        let n = side ? max(1, Int(s.height / u * 0.72)) : max(2, Int(s.width / u * 0.76))
        let span = s.width + u
        for i in 0..<n {
            let k = Double(i)
            let scale = u * (0.74 + 0.21 * cos(4*k))
            let offset = side ? u * (0.82 + k * 0.78) : u * 0.88 + k * span / Double(n)
            let x = Self.drift(t, side ? 1.4 : 1.35 + 0.42 * sin(k*2), offset, span) - u/2
            let y = side ? (k + 0.64) * s.height * 0.5 / Double(n) : u * (0.255 + 0.044 * sin(k*4))
            var cloud = Path()
            cloud.move(to: CGPoint(x:-0.48,y:0))
            cloud.addCurve(to: CGPoint(x:-0.23,y:-0.09), control1: CGPoint(x:-0.45,y:-0.05), control2: CGPoint(x:-0.36,y:-0.12))
            cloud.addCurve(to: CGPoint(x:0.10,y:-0.12), control1: CGPoint(x:-0.18,y:-0.27), control2: CGPoint(x:0.03,y:-0.27))
            cloud.addCurve(to: CGPoint(x:0.31,y:-0.055), control1: CGPoint(x:0.19,y:-0.17), control2: CGPoint(x:0.28,y:-0.13))
            cloud.addQuadCurve(to: CGPoint(x:0.49,y:0), control: CGPoint(x:0.44,y:-0.055))
            cloud.addQuadCurve(to: CGPoint(x:-0.48,y:0), control: CGPoint(x:0,y:0.048))
            for reflected in [false,true] {
                let reflection = CGRect(x:x-scale/2, y:s.height-y-scale*0.03, width:scale, height:scale*0.27)
                let strength = Self.wave(age)
                if reflected, strength > 0, let tile = focus, tile.intersects(reflection) {
                    let patch = reflection.intersection(tile)
                    var outside = g
                    var mask = Path(CGRect(origin:.zero,size:s))
                    mask.addRect(patch)
                    outside.clip(to:mask, style:FillStyle(eoFill:true))
                    paint(outside)
                    for j in 0..<6 {
                        var strip = g
                        let h = patch.height / 6
                        strip.clip(to: Path(CGRect(x:patch.minX,y:patch.minY+Double(j)*h,width:patch.width,height:h)))
                        strip.translateBy(x:strength*scale*0.10*sin(Double(j)*1.6+age*13),y:0)
                        paint(strip)
                    }
                } else { paint(g) }

                func paint(_ context: GraphicsContext) {
                    var layer = context
                    layer.translateBy(x:x, y:reflected ? s.height-y : y)
                    layer.scaleBy(x:scale,y:reflected ? -scale : scale)
                    layer.fill(cloud, with: .linearGradient(Gradient(colors: [.white.opacity(reflected ? 0.72 : 0.95), .white.opacity(0.32)]), startPoint: CGPoint(x:0,y:-0.20), endPoint: .zero))
                }
            }
        }
    }

    func shimmer(_ g: inout GraphicsContext, _ r: CGRect, _ age: Double) {
        let box = r.insetBy(dx: 0.8, dy: 0.8)
        let u = min(box.width,box.height)
        let shape = Path(roundedRect: box, cornerRadius: u * 0.21)
        g.fill(shape, with: .color(.white.opacity(0.38)))
        g.stroke(shape, with: .color(Color(red:0.29,green:0.48,blue:0.65).opacity(0.71)), lineWidth: 1.5)
        g.clip(to: shape)
        let strength = Self.wave(age)
        for i in 0..<4 {
            let phase = Double(i) + min(1.65,age) * 5
            let width = box.width * (0.45 + Double(i)*0.16 + strength*0.24*sin(phase))
            let x = box.midX - width/2 + strength*u*0.11*cos(phase)
            let y = box.maxY - u*(0.08 + Double(i)*0.08 + strength*0.045*sin(phase*2))
            let ring = CGRect(x:x,y:y,width:width,height:u*0.105)
            g.stroke(Path(ellipseIn:ring),with:.color(.white.opacity(0.52 + strength*0.48)),lineWidth:1.2)
        }
    }
}
