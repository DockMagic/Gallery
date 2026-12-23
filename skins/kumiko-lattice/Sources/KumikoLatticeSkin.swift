import DockMagicKit
import SwiftUI

struct KumikoLatticeSkin: DockSkin {
    let id = "kumiko-lattice"
    let name = "Kumiko Lattice"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: woodColor(0x301708), secondaryText: woodColor(0x56311B), separator: woodColor(0x3B1805))
    }
    func background(_ c: SkinContext) -> some View { Screen(c: c) }
}

func woodColor(_ rgb: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: opacity)
}

private struct Screen: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let side = c.edge != .bottom
        let still = reduceMotion || c.isPreview
        let thickness = side ? c.size.width : c.size.height
        let controls: [(SkinControl, CGRect?)] = [(.pin, c.pinButton), (.add, c.addButton), (.settings, c.settingsButton)]
        let unit = min(1.7, max(0.78, thickness / 77))
        ZStack(alignment: .topLeading) {
            if c.dockVisible || c.isPreview {
                Lattice(size: c.size, side: side, unit: unit, divider: c.separator, buttons: controls.compactMap { $0.1 })
                    .equatable()
                ForEach(c.tiles.indices, id: \.self) { i in
                    let tile = c.tiles[i]
                    let pressed = c.pressedIndex == i
                    let active = c.hoveredIndex == i || pressed
                    let frame = Joinery(size: tile.size, side: side, unit: unit)
                    Window(joint: frame, opening: active ? (c.isPreview ? 0.61 : 1) : 0,
                           pressure: pressed ? 1 : 0)
                        .animation(still ? nil : .linear(duration: active ? 1.20 : 1.42), value: active)
                        .animation(still ? nil : .easeOut(duration: pressed ? 0.11 : 0.28), value: pressed)
                        .frame(width: tile.width + 8, height: tile.height + 8)
                        .position(x: tile.midX, y: tile.midY)
                }
                ForEach(controls.indices, id: \.self) { i in
                    let (control, rect) = controls[i]
                    if let r = rect, c.hoveredControl == control || c.pressedControl == control {
                        Rectangle().fill(woodColor(0xFFB746, c.pressedControl == control ? 0.76 : 0.46))
                            .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                    }
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }
}
