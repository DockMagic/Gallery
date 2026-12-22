import DockMagicKit
import SwiftUI

struct PaperWhiteSkin: DockSkin {
    let id = "paper-white"
    let name = "Paper White"
    static let ink = 0.105
    static let grey = 0.39
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14, shadow: true) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.055),
                   text: Color(white: Self.ink), secondaryText: Color(white: Self.grey),
                   separator: .black.opacity(0.17))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.982, green: 0.978, blue: 0.967),
                                    Color(red: 0.94, green: 0.935, blue: 0.922)],
                           startPoint: .top, endPoint: .bottom)
            if let grain = Self.grain {
                Image(decorative: grain, scale: 2)
                    .resizable(resizingMode: .tile).opacity(0.031)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                PaperCard(rect: c.tiles[i], hovered: c.hoveredIndex == i, pressed: c.pressedIndex == i)
            }
            if let r = c.addButton {
                PaperCard(rect: r, hovered: c.hoveredControl == .add, pressed: c.pressedControl == .add)
            }
            if let r = c.settingsButton {
                PaperCard(rect: r, hovered: c.hoveredControl == .settings, pressed: c.pressedControl == .settings)
            }
            if let r = c.pinButton {
                PaperCard(rect: r, hovered: c.hoveredControl == .pin, pressed: c.pressedControl == .pin)
            }
        }.frame(width: c.size.width, height: c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // One small monochrome texture shared by every pointer state.
    static let grain: CGImage? = {
        var seed: UInt32 = 183
        let samples = (0..<(256 * 256)).map { _ -> UInt8 in
            seed = 1664525 &* seed &+ 1013904223
            return UInt8(seed >> 24)
        }
        guard let provider = CGDataProvider(data: Data(samples) as CFData) else { return nil }
        return CGImage(width: 256, height: 256, bitsPerComponent: 8, bitsPerPixel: 8,
                       bytesPerRow: 256, space: CGColorSpaceCreateDeviceGray(),
                       bitmapInfo: [], provider: provider, decode: nil, shouldInterpolate: false,
                       intent: .defaultIntent)
    }()
}

struct PaperCard: View {
    let rect: CGRect
    let hovered: Bool
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static let response = 0.34
    static let damping = 0.72
    var depth: CGFloat { pressed ? 0.24 : hovered ? 1 : 0 }
    var unit: CGFloat { min(1, min(rect.width, rect.height) / 44) }
    var body: some View {
        let z = depth
        let shape = RoundedRectangle(cornerRadius: 10 * unit, style: .continuous)
        shape.fill(Color.white.opacity(0.94))
            .overlay(shape.strokeBorder(.black.opacity(0.105), lineWidth: 0.65))
            .shadow(color: .black.opacity(0.18), radius: unit * (0.4 + z), y: unit * z)
            .shadow(color: .black.opacity(0.17), radius: unit * (1 + 3 * z), y: unit * 3 * z)
            .frame(width: rect.width, height: rect.height)
            .scaleEffect(reduceMotion ? 1 : 0.975 + 0.025 * z)
            .offset(y: reduceMotion ? 0 : -1.6 * unit * z)
            .opacity(hovered || pressed ? 1 : 0)
            .animation(reduceMotion ? nil : .spring(response: Self.response, dampingFraction: Self.damping), value: z)
            .position(x: rect.midX, y: rect.midY)
    }
}
