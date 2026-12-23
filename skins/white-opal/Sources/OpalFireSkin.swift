import DockMagicKit
import SwiftUI

struct OpalFireSkin: DockSkin {
    let id = "opal-fire"
    let name = "Opal Fire"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.20, green: 0.14, blue: 0.21),
                   secondaryText: Color(red: 0.36, green: 0.28, blue: 0.36),
                   separator: Color(red: 0.55, green: 0.33, blue: 0.31))
    }
    func background(_ c: SkinContext) -> some View { OpalFireSkinBackground(c: c) }
}

struct OpalLayout {
    let bar: Stone
    var stones: [Stone] = []
    var focus: Int?
    var press: Int?
    // The outer capsule minus all settings, including the three controls.
    var gap: Path {
        var cutout = bar.path(0.85)
        for stone in stones { cutout.addPath(stone.path()) }
        return cutout
    }

    init(_ c: SkinContext) {
        let side = c.edge != .bottom
        let bounds = CGRect(origin: .zero, size: c.size)
        bar = Stone(box: bounds, radius: min(c.size.width, c.size.height)*0.49, upright: side)
        focus = c.hoveredIndex
        press = c.pressedIndex
        for (i, r) in c.tiles.enumerated() {
            stones.append(.plate(r, side: side, seed: i+1))
        }
        for (index, rect) in [c.addButton, c.settingsButton, c.pinButton].enumerated() {
            guard let rect else { continue }
            let n = stones.count
            if (index == 0 && c.hoveredControl == .add) ||
               (index == 1 && c.hoveredControl == .settings) ||
               (index == 2 && c.hoveredControl == .pin) { focus = n }
            if (index == 0 && c.pressedControl == .add) ||
               (index == 1 && c.pressedControl == .settings) ||
               (index == 2 && c.pressedControl == .pin) { press = n }
            let size = min(rect.width, rect.height)
            let box = CGRect(x:rect.midX-size/2, y:rect.midY-size/2, width:size, height:size)
            stones.append(Stone(box: box, radius: size*0.5, seed: index+41, button:true, side:side))
        }
    }
}

struct OpalFireSkinBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let layout = OpalLayout(c)
        let active = layout.press ?? layout.focus
        ZStack {
            Canvas { g, _ in
                layout.bar.drawBar(g)
                g.clip(to: layout.bar.path())
                for stone in layout.stones { stone.veins(g) }
                for stone in layout.stones { stone.drawStone(g) }
            }
            if c.isPreview || reduced {
                Canvas { g, _ in
                    g.clip(to: layout.bar.path())
                    if let active, layout.stones.indices.contains(active) {
                        layout.stones[active].blaze(g, 0.54, layout.press == nil ? 0 : 1, gap: layout.gap)
                    }
                }
            } else if c.dockVisible {
                DMAnimation(c, fps: 6) { t in
                    Canvas { g, _ in
                        g.clip(to: layout.bar.path())
                        for stone in layout.stones.prefix(6) where !stone.button && stone.seed % 2 == 1 {
                            stone.flicker(g, CGFloat(t))
                        }
                    }
                }
                Tilt(layout: layout, active: active)
                ZStack {
                    if let active, layout.stones.indices.contains(active) {
                        RimEvent(stone: layout.stones[active], bar: layout.bar, gap: layout.gap,
                                 pressed: active == layout.press)
                            .id(active)
                            .transition(.opacity)
                    }
                }
                .animation(.easeOut(duration: 0.17), value: active)
            }
            Canvas { g, _ in
                g.clip(to: layout.bar.path())
                for stone in layout.stones { stone.rim(g) }
            }
        }
    }
}
