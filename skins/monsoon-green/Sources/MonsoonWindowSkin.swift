import DockMagicKit
import SwiftUI

struct MonsoonWindowSkin: DockSkin {
    let id = "monsoon-window"
    let name = "Monsoon Window"
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: pigment(0x58dfa3, 0.14), text: .white, secondaryText: .white,
                   separator: pigment(0xbdffe3, 0.57))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 11) }
    func background(_ c: SkinContext) -> some View { MonsoonView(c: c) }
}

struct Garden: Equatable, View {
    let size: CGSize
    let side: Bool
    let controls: [CGRect]
    var tiles: [CGRect] = []
    var w: CGFloat { size.width }
    var h: CGFloat { size.height }
    var leaves: [Banana] {
        func blade(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat,
                   _ half: CGFloat, _ bend: CGFloat, _ young: Bool = false) -> Banana {
            Banana(base: CGPoint(x: x, y: y), tip: CGPoint(x: u, y: v),
                   breadth: half, arch: bend, young: young)
        }
        if side {
            let a = min(w, h * 0.39)
            return [
                blade(w * 1.14, -a * 0.21, w * 0.08, a * 1.58, a * 0.33, a * 0.14),
                blade(-w * 0.14, a * 0.28, w * 0.94, a * 0.86, a * 0.32, a * 0.29, true),
                blade(-w * 0.27, h + a * 0.09, w * 0.79, h - a * 1.09, a * 0.32, a * 0.19),
                blade(w * 1.17, h - a * 0.17, w * 0.075, h - a * 0.37, a * 0.35, a * 0.34, true),
                blade(-w * 0.14, h + a * 0.16, w * 0.78, h - a * 0.14, a * 0.2, a * 0.11)
            ]
        }
        let a = min(h * 2.48, w * 0.48)
        return [
            blade(-0.09*a, h*0.28, a*1.16, h*0.84, h*0.43, h*0.41),
            blade(-0.07*a, h*0.93, a*0.82, h*0.57, h*0.43, h*0.43, true),
            blade(-0.07*a, h*1.35, a*0.59, h*0.87, h*0.31, h*0.32),
            blade(w+0.1*a, h*0.23, w-a*1.07, h*0.71, h*0.41, h*0.46),
            blade(w+0.08*a, h*0.94, w-a*0.95, h*0.65, h*0.47, h*0.39, true),
            blade(w+0.12*a, h*1.11, w-a*0.60, h*0.97, h*0.26, h*0.18)
        ]
    }

    var body: some View {
        Canvas { g, _ in
            let area = Path(CGRect(origin: .zero, size: size))
            let reach = side ? h : w
            let depth = side ? w : h
            g.fill(area, with: .linearGradient(Gradient(colors: [
                pigment(0x126348), pigment(0x034131), pigment(0x001f1e)]),
                startPoint: .zero, endPoint: CGPoint(x: side ? w : 0, y: side ? 0 : h)))
            let count = max(1, Int(reach / max(1, depth * 3.6)))
            for i in 0..<count {
                let t = (CGFloat(i) + 0.5) / CGFloat(count)
                let p = side ? CGPoint(x: w * 0.12, y: h*t) : CGPoint(x: w*t, y: h * 0.1)
                g.fill(area, with: .radialGradient(Gradient(colors: [pigment(0x57efa8, 0.28), .clear]),
                                                    center: p, startRadius: 0, endRadius: depth * 1.62))
                var haze = g
                haze.opacity = 0.33
                let start = side ? CGPoint(x: w*1.34, y: p.y + w*0.68) : CGPoint(x: p.x - h*1.75, y: h*1.5)
                let end = side ? CGPoint(x: w*0.12, y: p.y - w*0.87) : CGPoint(x: p.x + h*1.21, y: h*0.83)
                Banana(base: start, tip: end, breadth: depth*0.43, arch: depth*0.48).paint(haze, detail: false)
            }
            for leaf in leaves { leaf.paint(g) }
            // Keep the canopy luminous outside the first and last tile.
            // Build up the shadow only where labels can sit, with a soft
            // transition at each edge and more room around the side controls.
            let dim = 0x001a12
            let fade = min(0.47, depth * (side ? 1.65 : 2.65) / max(1, reach))
            let veil = Gradient(stops: [
                .init(color: pigment(dim, 0.04), location: 0),
                .init(color: pigment(dim, 0.14), location: fade * 0.58),
                .init(color: pigment(dim, 0.53), location: fade),
                .init(color: pigment(dim, 0.53), location: 1-fade),
                .init(color: pigment(dim, 0.14), location: 1-fade*0.58),
                .init(color: pigment(dim, 0.04), location: 1)
            ])
            g.fill(area, with: .linearGradient(veil, startPoint: .zero,
                      endPoint: CGPoint(x: side ? 0 : w, y: side ? h : 0)))
            g.drawLayer { shade in
                shade.addFilter(.blur(radius: 2.4))
                for tile in tiles {
                    let d = side ? tile.midY : tile.midX
                    let onFrond = min(d, reach-d) < reach*fade || tile == tiles.first || tile == tiles.last
                    let insetX = min(tile.width*0.06, side ? 3 : 1.5)
                    let insetY = min(tile.height*0.08, side ? 5 : 2)
                    let box = tile.insetBy(dx: insetX, dy: insetY)
                    let round = min(box.width, box.height) * 0.18
                    shade.fill(Path(roundedRect: box, cornerRadius: round),
                               with: .color(pigment(dim, onFrond ? 0.66 : 0.27)))
                }
            }
            for r in controls {
                let shade = Path(ellipseIn: r.insetBy(dx: -0.4, dy: -0.4))
                g.fill(shade, with: .color(pigment(0x00261c, 0.67)))
                g.stroke(shade, with: .color(pigment(0xb1efb7, 0.32)), lineWidth: 0.55)
            }
            g.stroke(Path(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5),
                          cornerRadius: 10.5), with: .color(pigment(0xafefbc, 0.29)), lineWidth: 1)
        }
    }
}

struct MonsoonView: View {
    let c: SkinContext
    @State private var entered = Date()
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let garden = Garden(size: c.size, side: c.edge != .bottom,
                            controls: [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }, tiles: c.tiles)
        let foliage = garden.leaves
        let tips = [foliage[1].tip, foliage[garden.side ? 3 : 4].tip]
        let target = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            garden.equatable()
            DMAnimation(c, fps: 10) { t in
                let elapsed = reduced ? 2.0 : (c.isPreview ? 0.72 : Date().timeIntervalSince(entered))
                Canvas { g, size in
                    Shower.rain(&g, size, t)
                    for (i, tip) in tips.enumerated() {
                        Shower.drip(&g, tip, size.height, t, i)
                    }
                    if let index = target, c.tiles.indices.contains(index) {
                        Shower.focus(&g, c.tiles[index], size, garden.side, elapsed, c.pressedIndex != nil)
                    }
                    if let control = c.pressedControl ?? c.hoveredControl {
                        let r = control == .add ? c.addButton : (control == .settings ? c.settingsButton : c.pinButton)
                        if let r { Shower.plate(&g, r, c.pressedControl != nil) }
                    }
                }
            }
        }
        .onChange(of: target) { _, _ in entered = Date() }
    }
}
