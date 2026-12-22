import DockMagicKit
import SwiftUI

struct BreathingLineSkin: DockSkin {
    let id = "breathing-line"
    let name = "Breathing Line"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13, shadow: false) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .white.opacity(0.07),
                   selected: Light.amber.opacity(0.12), text: .white,
                   secondaryText: .white, separator: .white.opacity(0.25))
    }

    func background(_ c: SkinContext) -> some View { LineView(c: c) }
}

enum Light {
    static let amber = Color(red: 1, green: 0.71, blue: 0.41)
    static func brightness(_ seconds: Double) -> Double {
        0.76 + 0.10 * sin(seconds * .pi / 5)
    }

    static func strip(_ size: CGSize, vertical: Bool, left: Bool) -> CGRect {
        if vertical {
            return CGRect(x: left ? 0 : size.width - 2, y: 0, width: 2, height: size.height)
        }
        return CGRect(x: 0, y: size.height - 2, width: size.width, height: 2)
    }
}

struct LineView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced

    @State private var lastTile: CGRect?

    private var target: CGRect? {
        if let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) {
            return c.tiles[index]
        }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        let side = c.edge != .bottom
        let left = c.edge == .left
        let edge = Light.strip(c.size, vertical: side, left: left)
        let focus = target
        let tile = focus ?? lastTile ?? .zero
        let source: UnitPoint = side ? (left ? .leading : .trailing) : .bottom
        let length = side ? tile.height : tile.width
        let span = focus == nil ? 2 * max(c.size.width, c.size.height) : max(48, length * 1.55)
        let motion: Animation? = reduced ? nil : .easeInOut(duration: focus == nil ? 0.55 : 0.28)

        ZStack(alignment: .topLeading) {
            Color(white: 0.125)

            // A broad wash from the same edge keeps the whole tile in focus.
            RoundedRectangle(cornerRadius: min(10, min(tile.width, tile.height) * 0.24),
                             style: .continuous)
                .fill(EllipticalGradient(colors: [Light.amber.opacity(0.32),
                                                  Light.amber.opacity(0.19),
                                                  Light.amber.opacity(0.09)],
                                         center: source, endRadiusFraction: 1.1))
                .frame(width: tile.width, height: tile.height)
                .position(x: tile.midX, y: tile.midY)
                .opacity(focus == nil ? 0 : 1)
                .animation(motion, value: focus)

            ZStack(alignment: .topLeading) {
                DMAnimation(c, fps: 6) { time in
                    Light.amber.opacity(Light.brightness(time))
                }
                .opacity(focus == nil ? 1 : 0.55)
                .animation(motion, value: focus)

                LinearGradient(colors: [Light.amber.opacity(0), Light.amber,
                                        Color(red: 1, green: 0.96, blue: 0.83),
                                        Light.amber, Light.amber.opacity(0)],
                               startPoint: side ? .top : .leading,
                               endPoint: side ? .bottom : .trailing)
                    .frame(width: side ? 2 : span, height: side ? span : 2)
                    .position(x: side ? 1 : tile.midX, y: side ? tile.midY : 1)
                    .opacity(focus == nil ? 0 : 1)
                    .animation(motion, value: focus)
            }
            .frame(width: edge.width, height: edge.height)
            .clipped()
            .position(x: edge.midX, y: edge.midY)
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .onChange(of: focus, initial: true) { _, next in
            if let next { lastTile = next }
        }
    }
}
