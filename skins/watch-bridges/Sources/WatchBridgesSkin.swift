import DockMagicKit
import SwiftUI

struct WatchBridgesSkin: DockSkin {
    let id = "watch-bridges"
    let name = "Watch Bridges"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x241207), secondaryText: ink(0x422819), separator: ink(0x423632))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    func background(_ c: SkinContext) -> some View { Movement(c: c) }
}

struct Movement: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let bottom = c.edge == .bottom
        ZStack(alignment: .topLeading) {
            SteelBase(side: !bottom).equatable()
            Canvas { g, _ in
                if let f = c.addButton { seat(&g, f, c.hoveredControl == .add, c.pressedControl == .add) }
                if let f = c.settingsButton { seat(&g, f, c.hoveredControl == .settings, c.pressedControl == .settings) }
                if let f = c.pinButton { seat(&g, f, c.hoveredControl == .pin, c.pressedControl == .pin) }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let f = c.tiles[i]
                let box = bottom
                    ? CGRect(x: f.minX - 4, y: 0, width: f.width + 8, height: c.size.height)
                    : CGRect(x: 0, y: f.minY - 2.5, width: c.size.width, height: f.height + 5)
                let pressed = c.pressedIndex == i
                let up = c.hoveredIndex == i || pressed
                let travel = pressed ? 0.50 : (up ? (c.isPreview ? 0.88 : 1.0) : 0)
                Bridge(c: c, size: box.size, tile: f.size, side: !bottom, reduced: reduced, lift: travel)
                    .frame(width: box.width, height: box.height)
                    .animation(reduced || c.isPreview ? nil : .easeInOut(duration: pressed ? 0.1 : 0.4), value: travel)
                    .offset(x: box.minX, y: box.minY)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .allowsHitTesting(false)
    }
}

struct Bridge: View, Animatable {
    let c: SkinContext
    let size: CGSize
    let tile: CGSize
    let side: Bool
    let reduced: Bool
    var lift: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    var body: some View {
        let m = Fit(size,tile,side,lift)
        ZStack {
            if lift > 0 {
                let train = Gearwork(m)
                let opening = m.recess()
                Canvas { g, _ in
                    g.fill(opening,with:linear([0x1d1711,0x59422a,0x2d2117],.zero,pt(0,m.h)))
                }
                if reduced || c.isPreview {
                    Canvas { g, _ in
                        g.clip(to:opening)
                        train.draw(&g,phase:0.07)
                    }
                } else {
                    DMAnimation(c, fps:12) { t in
                        Canvas { g, _ in
                            g.clip(to:opening)
                            train.draw(&g,phase:t*0.6)
                        }
                    }
                }
            }
            Canvas { g, _ in plate(&g,m) }
        }
        .clipped()
    }
}

private struct SteelBase: View, Equatable {
    let side: Bool
    var body: some View {
        Canvas { g, size in mainPlate(&g, size, side: side) }
    }
}
