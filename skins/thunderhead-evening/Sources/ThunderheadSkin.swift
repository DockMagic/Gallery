import DockMagicKit
import SwiftUI

struct ThunderheadSkin: DockSkin {
    let id = "thunderhead"
    let name = "Thunderhead"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 15) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.05), text: .white,
                   secondaryText: .white, separator: .white.opacity(0.29))
    }
    func background(_ c: SkinContext) -> some View { Storm(c: c) }
}

struct Storm: View {
    let c: SkinContext

    var body: some View {
        let sky = Sky(size: c.size, side: c.edge != .bottom)
        let layers = sky.banks
        let active = (c.pressedIndex ?? c.hoveredIndex).flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let frame = RoundedRectangle(cornerRadius: 15, style: .continuous)
        ZStack {
            Canvas { g, _ in
                sky.landscape(&g, layers: layers)
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in
                    sky.animate(&g, layers: layers, time: time, active: active)
                }
            }
            Canvas { g, _ in
                for (i, rect) in c.tiles.enumerated() {
                    Self.light(&g, rect, i == c.hoveredIndex, i == c.pressedIndex)
                }
                if let rect = c.pinButton {
                    Self.light(&g, rect, c.hoveredControl == .pin, c.pressedControl == .pin, small: true)
                }
                if let rect = c.addButton {
                    Self.light(&g, rect, c.hoveredControl == .add, c.pressedControl == .add, small: true)
                }
                if let rect = c.settingsButton {
                    Self.light(&g, rect, c.hoveredControl == .settings, c.pressedControl == .settings, small: true)
                }
            }
            frame.strokeBorder(LinearGradient(colors: [ink(0xffddbc, 0.62), ink(0xd5b0ed, 0.23),
                                                       ink(0xaaa9ed, 0.42)], startPoint: .top, endPoint: .bottom),
                               lineWidth: 0.9)
        }
        .clipShape(frame)
    }

    static func light(_ g: inout GraphicsContext, _ rect: CGRect, _ hovered: Bool, _ pressed: Bool, small: Bool = false) {
        let shape = Sky.tile(rect, small: small)
        let active = hovered || pressed
        let shade = small ? 0.70 : (active ? 0.66 : 0.61)
        g.fill(shape, with: .color(ink(0x070620, shade)))
        guard active else { return }
        g.fill(shape, with: .color(ink(0x902c21, pressed ? 0.46 : 0.32)))
        var inner = g
        inner.clip(to: shape)
        inner.translateBy(x: rect.midX, y: rect.midY)
        inner.scaleBy(x: rect.width, y: rect.height)
        inner.fill(Path(CGRect(x: -1, y: -1, width: 2, height: 2)),
                   with: .radialGradient(Gradient(colors: [ink(0xff9136, 0.24),
                                                        ink(0xf26743, 0.16), ink(0xf17049, 0)]),
                                         center: CGPoint(x: 0.09, y: -0.10), startRadius: 0, endRadius: 0.72))
        let edge = Gradient(colors: [ink(0xffe3ab), ink(0xffaa79, 0.76), ink(0xff9469, 0.50)])
        let rim = Sky.tile(rect.insetBy(dx: -0.65, dy: -0.65), small: small)
        g.stroke(rim, with: .linearGradient(edge, startPoint: CGPoint(x: rect.midX, y: rect.minY),
                                             endPoint: CGPoint(x: rect.midX, y: rect.maxY)), lineWidth: pressed ? 1.8 : 1.15)
    }
}

func ink(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: alpha)
}
