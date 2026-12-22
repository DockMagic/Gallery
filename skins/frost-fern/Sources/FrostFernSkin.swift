import DockMagicKit
import SwiftUI

struct FrostFernSkin: DockSkin {
    let id = "frost-fern"
    let name = "Frost Fern"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.cyan.opacity(0.09), text: .white,
                   secondaryText: .white, separator: Color.white.opacity(0.48))
    }
    func background(_ c: SkinContext) -> some View { FrostFernSkinBackground(c: c) }
}

struct Thaw: View {
    let tile: CGSize
    let side: Bool
    let erasing: Bool
    let pressed: Bool

    static let warmth = [
        Color(red: 0.58, green: 0.29, blue: 0.19),
        Color(red: 0.47, green: 0.24, blue: 0.24),
        Color(red: 0.36, green: 0.21, blue: 0.29)
    ]

    // Keep the melt wider than the warm light, including at the tile corners.
    // The extra taper along the Dock limits spill onto neighbouring Widgets.
    static func extent(_ tile: CGSize, side: Bool) -> CGSize {
        CGSize(width: tile.width * (side ? 2 : 1.68), height: tile.height * (side ? 1.68 : 2))
    }

    var body: some View {
        let extent = Self.extent(tile, side: side)
        let melt = Gradient(stops: [
            .init(color: .white, location: 0.80),
            .init(color: .clear, location: 1)
        ])
        let light = Gradient(stops: [
            .init(color: Self.warmth[0], location: 0),
            .init(color: Self.warmth[1], location: 0.39),
            .init(color: Self.warmth[2].opacity(0.58), location: 0.61),
            .init(color: .clear, location: 0.84)
        ])
        EllipticalGradient(gradient: erasing ? melt : light, center: .center,
                           startRadiusFraction: 0, endRadiusFraction: 0.5)
            .frame(width: extent.width, height: extent.height)
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.13),
                    .init(color: .white, location: 0.20),
                    .init(color: .white, location: 0.80),
                    .init(color: .clear, location: 0.87)
                ], startPoint: side ? .top : .leading, endPoint: side ? .bottom : .trailing)
            }
            .opacity(pressed || erasing ? 1 : 0.90)
    }
}

struct FrostFernSkinBackground: View {
    static let glass = [
        Color(red: 0.11, green: 0.39, blue: 0.59),
        Color(red: 0.026, green: 0.18, blue: 0.33),
        Color(red: 0.009, green: 0.08, blue: 0.195),
        Color(red: 0.018, green: 0.12, blue: 0.26),
        Color(red: 0.05, green: 0.29, blue: 0.5)
    ]
    let c: SkinContext
    @State private var cache = FrostCache()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let pattern = cache.layout(c)
        let side = pattern.side
        ZStack {
            LinearGradient(colors: Self.glass, startPoint: side ? .leading : .top, endPoint: side ? .trailing : .bottom)
            LinearGradient(colors: [.cyan.opacity(0.09), .clear, .blue.opacity(0.12), .clear, .cyan.opacity(0.08)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.42), lineWidth: 0.9)
            DMAnimation(c, fps: 1) { t in
                Canvas { g,_ in pattern.draw(&g, cycle: FreezeCycle(t)) }
            }
            .mask {
                ZStack {
                    Color.white
                    thaws(side: side, erasing: true).compositingGroup().blendMode(.destinationOut)
                }
                .compositingGroup()
            }
            thaws(side: side, erasing: false)
            if let control = c.pressedControl ?? c.hoveredControl {
                let box = control == .add ? c.addButton : (control == .settings ? c.settingsButton : c.pinButton)
                if let box {
                    Thaw(tile: box.size, side: side, erasing: false, pressed: c.pressedControl != nil)
                        .position(x: box.midX, y: box.midY)
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }

    private func thaws(side: Bool, erasing: Bool) -> some View {
        ZStack {
            ForEach(c.tiles.indices, id: \.self) { i in
                let tile = c.tiles[i]
                let active = c.pressedIndex == i || c.hoveredIndex == i
                ZStack {
                    if active {
                        Thaw(tile: tile.size, side: side, erasing: erasing, pressed: c.pressedIndex == i)
                            .transition(.scale(scale: 0.52).combined(with: .opacity))
                    }
                }
                .frame(width: tile.width, height: tile.height)
                .position(x: tile.midX, y: tile.midY)
                .animation(reduceMotion ? nil : .easeInOut(duration: active ? 0.43 : 2.6), value: active)
            }
        }
    }
}
