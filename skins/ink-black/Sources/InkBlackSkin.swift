import DockMagicKit
import SwiftUI

struct InkBlackSkin: DockSkin {
    let id = "ink-black"
    let name = "Ink Black"
    let shell = SkinShell.bare
    static let secondary = Color(.sRGB, white: 0.75, opacity: 1)
    static let vermilion = Color(.sRGB, red: 1, green: 64/255, blue: 28/255)

    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: Self.secondary, separator: .clear)
    }

    func background(_ c: SkinContext) -> some View { InkBackground(c: c) }
}

struct InkTrack {
    let diameter: CGFloat
    let point: CGPoint
    static let duration = 0.26

    init(size: CGSize, vertical: Bool, left: Bool, tiles: [CGRect],
         pin: CGRect?, trailing: [CGRect], index: Int?) {
        let length = vertical ? size.height : size.width
        let depth = vertical ? size.width : size.height
        let d = min(length, depth, max(7, min(10, depth * 0.18)))
        diameter = d
        let inset = d / 2 + 1.5
        // Keep the entire path between the pin and the trailing controls.
        let pinEnd = pin.map { vertical ? $0.maxY : $0.maxX } ?? 0
        let limit = trailing.map { vertical ? $0.minY : $0.minX }.min() ?? length
        let start = pinEnd + inset
        let end = limit - inset
        var target = start + d * 0.75
        if let i = index, tiles.indices.contains(i) {
            target = vertical ? tiles[i].midY : tiles[i].midX
        }
        let along = max(start, min(end, target))
        let across = left ? depth - inset : inset
        point = vertical ? CGPoint(x: across, y: along) : CGPoint(x: along, y: depth - inset)
    }
}

private struct InkBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let track = InkTrack(size: c.size, vertical: c.edge != .bottom, left: c.edge == .left,
                             tiles: c.tiles,
                             pin: c.pinButton, trailing: [c.separator, c.addButton, c.settingsButton].compactMap { $0 },
                             index: c.pressedIndex ?? c.hoveredIndex)
        Color.black.overlay(alignment: .topLeading) {
            Circle()
                .fill(InkBlackSkin.vermilion)
                .frame(width: track.diameter, height: track.diameter)
                .position(track.point)
                .animation(reduceMotion ? nil : .easeInOut(duration: InkTrack.duration), value: track.point)
                .animation(nil, value: c.size)
        }
    }
}
