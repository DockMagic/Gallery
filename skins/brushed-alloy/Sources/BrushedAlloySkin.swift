import DockMagicKit
import SwiftUI

struct BrushedAlloySkin: DockSkin {
    let id = "brushed-alloy"
    let name = "Brushed Alloy"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.blue.opacity(0.07),
                   text: Alloy.ink, secondaryText: Alloy.secondary, separator: Alloy.steel(0.33))
    }

    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        return ZStack {
            Canvas { g, size in
                Alloy.machine(&g, size, side)
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g, size in
                    let length = side ? size.height : size.width
                    let p = Alloy.position(t) * length
                    let span = min(320, max(85, length * 0.29))
                    let a = side ? CGPoint(x: 0, y: p-span) : CGPoint(x: p-span, y: 0)
                    let b = side ? CGPoint(x: 24, y: p+span) : CGPoint(x: p+span, y: 24)
                    let light = Gradient(colors: [0,0.05,0.24,0.35,0.24,0.05,0].map { Color.white.opacity($0) })
                    g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(light, startPoint: a, endPoint: b))
                }
            }
            Canvas { g, _ in
                for (i, rect) in c.tiles.enumerated() {
                    Alloy.pocket(&g, rect, c.hoveredIndex == i, c.pressedIndex == i, false)
                }
                if let r = c.addButton { Alloy.pocket(&g, r, c.hoveredControl == .add, c.pressedControl == .add, true) }
                if let r = c.settingsButton { Alloy.pocket(&g, r, c.hoveredControl == .settings, c.pressedControl == .settings, true) }
                if let r = c.pinButton { Alloy.pocket(&g, r, c.hoveredControl == .pin, c.pressedControl == .pin, true) }
            }
        }
    }
}

enum Alloy {
    static let ink = Color(red: 0.085, green: 0.105, blue: 0.135)
    static let secondary = Color(red: 0.20, green: 0.23, blue: 0.27)
    static func steel(_ v: Double) -> Color {
        Color(red: v-0.02, green: v, blue: v+0.025)
    }
    static func position(_ t: Double) -> Double {
        0.5 - 0.62 * cos(t * .pi / 48)
    }
    static func ramp(_ r: CGRect, _ stops: [Double], across: Bool = false) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: stops.map(steel)), startPoint: r.origin,
                        endPoint: CGPoint(x: across ? r.maxX : r.minX, y: across ? r.minY : r.maxY))
    }
    static func machine(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool) {
        let r = CGRect(origin: .zero, size: size)
        func rim(_ d: CGFloat) -> Path {
            Path(roundedRect: r.insetBy(dx: d, dy: d), cornerRadius: 12-d)
        }
        g.fill(rim(0), with: ramp(r, [0.98,0.55,0.28]))
        g.fill(rim(0.6), with: ramp(r, [0.58,0.97,0.71,0.45,0.91,0.98,0.57,0.84,0.42], across: !side))
        g.fill(rim(2.3), with: ramp(r,[0.43,0.96]))
        g.fill(rim(3), with: ramp(r,[0.84,0.92,0.83,0.78,0.72,0.81]))
        g.stroke(rim(0.95), with: .color(.white.opacity(0.83)), lineWidth: 0.7)
        g.clip(to: rim(3))
        g.opacity = 0.57
        g.fill(Path(r), with: ramp(r,[0.45,0.97,0.73,0.41,0.88,0.97,0.52,0.82], across: !side))
        g.opacity = 1
        // Fixed seed keeps the horizontal brush marks stable through hover changes.
        var seed: UInt32 = 847
        func unit() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 8) / 16777216
        }
        for level in 0..<4 {
            var marks = Path()
            for _ in 0..<Int(size.width * size.height / 36) {
                let x = unit() * (size.width+65)-65
                let y = unit() * size.height
                marks.move(to: CGPoint(x: x, y: y))
                marks.addLine(to: CGPoint(x: x+5+unit()*60, y: y))
            }
            let tint = level.isMultiple(of: 2) ? ink : Color.white
            g.stroke(marks, with: .color(tint.opacity([0.085,0.24,0.055,0.15][level])), lineWidth: 0.4)
        }
    }

    static func pocket(_ g: inout GraphicsContext, _ frame: CGRect, _ hover: Bool, _ down: Bool, _ control: Bool) {
        let r = frame.insetBy(dx: 0.65, dy: 0.65)
        let short = min(r.width,r.height)
        guard short > 4 else { return }
        let radius = min(control ? 6 : 10, short * 0.23)
        func outline(_ d: CGFloat) -> Path {
            Path(roundedRect: r.insetBy(dx: d, dy: d), cornerRadius: max(0,radius-d))
        }
        g.stroke(outline(0), with: ramp(r,[0.37,0.68,0.97]), lineWidth: 1.2)
        g.stroke(outline(0.9), with: ramp(r,[0.28,0.58,0.77]), lineWidth: 1.2)
        let active = hover || down
        let face = active ? Color(red: 0.88, green: 0.95, blue: 1) : steel(0.93)
        g.fill(outline(1.4), with: .color(face.opacity(down ? 0.50 : 0.58)))
        g.stroke(outline(1.8), with: .color(ink.opacity(down ? 0.24 : 0.08)), lineWidth: 0.9)
        guard active else { return }
        let blue = Color(red: 0, green: 0.39, blue: 0.93)
        g.stroke(outline(2), with: .color(blue.opacity(0.20)), lineWidth: control ? 2 : 5)
        g.stroke(outline(1), with: .color(Color(red: 0.06, green: 0.31, blue: 0.64)), lineWidth: 3.6)
        g.stroke(outline(1), with: .color(Color(red: 0.96, green: 0.995, blue: 1)), lineWidth: 1.85)
        guard !control else { return }
        let p = CGPoint(x: r.midX, y: r.minY+2.6)
        let lamp = Path(ellipseIn: CGRect(x:p.x-3.2, y:p.y-3.2, width:6.4,height:6.4))
        g.stroke(lamp, with: .color(.white), lineWidth: 2)
        g.fill(lamp, with: .radialGradient(Gradient(colors: [.cyan,blue,Color.indigo]), center: p, startRadius: 0, endRadius: 3))
    }
}
