import SwiftUI
import DockMagicKit

struct Glass: View {
    let c: SkinContext
    var body: some View {
        Canvas { g, _ in
            func plate(_ r: CGRect, hot: Bool, down: Bool, small: Bool = false) {
                let corner = min(9, min(r.width, r.height) * (small ? 0.32 : 0.22))
                let active = hot || down
                let path = Path(roundedRect: r, cornerRadius: corner, style: .continuous)
                let milk = Color(rgb: active ? 0xffe5a0 : 0xfffcf4)
                g.fill(path, with: .color(milk.opacity(small ? 0.68 : active ? 0.36 : 0.39)))
                if active {
                    let outer = r.insetBy(dx: -0.55, dy: -0.55)
                    g.stroke(Path(roundedRect: outer, cornerRadius: corner + 0.55, style: .continuous),
                             with: .color(Color(rgb: down ? 0xb02b32 : 0xed5427)), lineWidth: small ? 1.5 : 2.4)
                }
                let edge = r.insetBy(dx: 0.9, dy: 0.9)
                g.stroke(Path(roundedRect: edge, cornerRadius: corner - 0.9, style: .continuous),
                         with: .color(Color.white.opacity(active ? 0.95 : 0.61)), lineWidth: 1.1)
            }
            for (i, r) in c.tiles.enumerated() {
                plate(r, hot: i == c.hoveredIndex, down: i == c.pressedIndex)
            }
            if let r = c.pinButton { plate(r, hot: c.hoveredControl == .pin, down: c.pressedControl == .pin, small: true) }
            if let r = c.addButton { plate(r, hot: c.hoveredControl == .add, down: c.pressedControl == .add, small: true) }
            if let r = c.settingsButton { plate(r, hot: c.hoveredControl == .settings, down: c.pressedControl == .settings, small: true) }
        }
    }
}
