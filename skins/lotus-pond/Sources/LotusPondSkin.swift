import DockMagicKit
import SwiftUI

struct LotusPondSkin: DockSkin {
    let id = "lotus-pond"
    let name = "Lotus Pond"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .white.opacity(0.035),
                   text: .white, secondaryText: .white.opacity(0.94), separator: .white.opacity(0.45))
    }

    func background(_ c: SkinContext) -> some View { Pond(c: c) }
}

struct Pond: View {
    let c: SkinContext
    @State private var entered: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shore = Shore(c)
        let focus = c.pressedIndex ?? c.hoveredIndex
        let moving = c.tiles.indices.filter { i in focus.map { abs($0 - i) <= 2 } ?? false }
        // Keep each crest under the two rocking neighbours on either side.
        let range = shore.spread(tiles: c.tiles, focus: focus)
        let start = entered
        ZStack {
            Canvas { g, _ in
                shore.water(g)
                g.clip(to: shore.bank)
                for i in c.tiles.indices where !moving.contains(i) {
                    Lily.paint(g, rect: c.tiles[i], index: i)
                }
                if let r = c.addButton {
                    Lily.paint(g, rect: r, index: 0, lit: c.hoveredControl == .add || c.pressedControl == .add,
                               down: c.pressedControl == .add, button: true)
                }
                if let r = c.settingsButton {
                    Lily.paint(g, rect: r, index: 2, lit: c.hoveredControl == .settings || c.pressedControl == .settings,
                               down: c.pressedControl == .settings, button: true)
                }
                if let r = c.pinButton {
                    Lily.paint(g, rect: r, index: 1, lit: c.hoveredControl == .pin || c.pressedControl == .pin,
                               down: c.pressedControl == .pin, button: true)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    if let f = focus, c.tiles.indices.contains(f) {
                        g.clip(to: shore.bank)
                        let age = reduceMotion ? 1.8 : start.map { max(0, Date().timeIntervalSince($0)) } ?? t
                        shore.ripples(g, at: c.tiles[f], age: age, spread: range)
                        for i in moving {
                            let pose = Tide.pose(age: age, distance: i-f)
                            Lily.paint(g, rect: c.tiles[i], index: i, lift: pose.lift, tilt: pose.tilt,
                                       lit: i == f, down: i == c.pressedIndex)
                        }
                    }
                    shore.visitor?.dragonfly(g, t: t, side: shore.side)
                }
            }
            Canvas { g, _ in
                for flower in shore.decor { flower.bud(g) }
            }
        }
        .onChange(of: focus) { _, _ in entered = Date() }
    }
}
