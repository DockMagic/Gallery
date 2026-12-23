import DockMagicKit
import SwiftUI

struct AgarPlateSkin: DockSkin {
    let id = "agar-plate"
    let name = "Agar Plate"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: ink(0xbd7116, 0.08), text: ink(0x381c12),
                   secondaryText: ink(0x5c3521), separator: ink(0x92501e, 0.64))
    }

    func background(_ c: SkinContext) -> some View { Bench(c: c) }
}

func ink(_ hex: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: opacity)
}

struct Dish {
    let rect: CGRect
    let side: Bool
    var unit: CGFloat { min(2.2, min(rect.width, rect.height) / 40) }
    var radius: CGFloat { min(13 * unit, 0.295 * min(rect.width, rect.height)) }
    var compact: Bool { !side && rect.width <= rect.height * 1.2 }
    // Preserve the extra padding gauges need on square bottom tiles.
    // Long labels have less inset at their ends than above and below.
    var inner: CGFloat { (side ? 5.55 : compact ? 4.45 : 6.55) * unit }
    var outer: CGFloat { (side ? 0 : compact ? -1.36 : -0.53) * min(1, unit) }
    var end: CGFloat { side || compact ? inner : min(3.33, 3.34 * unit) }
    func insetX(_ inset: CGFloat) -> CGFloat { inset > 0 ? inset * end / inner : inset }

    func shape(_ inset: CGFloat) -> Path {
        let r = rect.insetBy(dx: insetX(inset), dy: inset)
        return Path(roundedRect: r, cornerRadius: max(0, radius - inset), style: .circular)
    }

    var cultureMask: Path {
        var mask = shape(outer)
        mask.addPath(shape(inner))
        return mask
    }
}

struct Bench: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let dishes = c.tiles.map { Dish(rect: $0, side: side) }
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let bounds = CGRect(origin: .zero, size: size)
                g.agar(bounds, side: side, controls: [c.pinButton, c.separator, c.addButton, c.settingsButton].compactMap { $0 })
                for (index, dish) in dishes.enumerated() where dish.unit > 0 {
                    g.glass(dish, pressed: c.pressedIndex == index)
                }
            }
            if c.dockVisible || c.isPreview {
                Cultures(c: c, dishes: dishes, reduced: reduced)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}
