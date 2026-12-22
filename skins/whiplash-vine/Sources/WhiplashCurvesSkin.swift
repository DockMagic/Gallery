import DockMagicKit
import SwiftUI

struct WhiplashCurvesSkin: DockSkin {
    let id = "whiplash-curves"
    let name = "Whiplash Curves"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: Ink.gold.opacity(0.14), pressed: Ink.rose.opacity(0.25),
                   selected: Ink.olive.opacity(0.15), text: Ink.text, secondaryText: Ink.secondary,
                   separator: Ink.dark.opacity(0.65))
    }

    func background(_ c: SkinContext) -> some View { Poster(c: c) }
}

enum Ink {
    static func color(_ hex: Int) -> Color {
        Color(.sRGB, red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
              blue: Double(hex & 255) / 255)
    }
    static let text = color(0x2B190F), secondary = color(0x45281B)
    static let dark = color(0x462A1B), olive = color(0x565D24)
    static let rose = color(0xAC4E4D), wine = color(0x7B3025), gold = color(0xCD882B)
    static let gilt = color(0xFFD277), cream = color(0xFFF2D1), paper = color(0xF9E6B9)
    static let edge = color(0xE2B973)
}

struct Layout {
    let bounds: CGRect
    let side: Bool
    let clear: CGFloat
    let gaps: [CGRect]
    let excluded: Path
    func flanksFocus(_ gap: CGRect) -> Bool {
        guard let tile = focus else { return false }
        if side { return gap.maxY == tile.minY || gap.minY == tile.maxY }
        return gap.maxX == tile.minX || gap.minX == tile.maxX
    }
    let focus: CGRect?
    let pressed: Bool

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        let bar = CGRect(origin: .zero, size: c.size)
        side = vertical
        bounds = bar
        let frames = c.occupied + [c.separator].compactMap { $0 }
        var mask = Path()
        for rect in frames { mask.addRect(rect) }
        excluded = mask
        let margin = c.tiles.map { r in
            vertical ? min(r.minX, bar.width - r.maxX) : min(r.minY, bar.height - r.maxY)
        }.min() ?? 8
        clear = max(0, min(margin, 13))
        var spans = [CGRect]()
        var end: CGFloat = 0
        let sorted = frames.sorted { vertical ? $0.minY < $1.minY : $0.minX < $1.minX }
        func appendGap(_ next: CGFloat) {
            let distance = next - end
            guard distance >= 3 else { return }
            spans.append(vertical ? CGRect(x: 0, y: end, width: bar.width, height: distance)
                                  : CGRect(x: end, y: 0, width: distance, height: bar.height))
        }
        for frame in sorted {
            appendGap(vertical ? frame.minY : frame.minX)
            end = max(end, vertical ? frame.maxY : frame.maxX)
        }
        appendGap(vertical ? bar.height : bar.width)
        gaps = spans
        pressed = c.pressedIndex != nil
        if let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) {
            focus = c.tiles[index]
        } else {
            focus = nil
        }
    }
}

struct Poster: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let layout = Layout(c)
        let border = Border(layout)
        ZStack {
            Canvas { g, size in
                let mid = size.width * 0.5
                g.fill(Path(layout.bounds), with: .linearGradient(
                    Gradient(colors: [Ink.edge, Ink.paper, Ink.edge]),
                    startPoint: CGPoint(x: layout.side ? 0 : mid, y: 0),
                    endPoint: layout.side ? CGPoint(x: size.width, y: 0) : CGPoint(x: mid, y: size.height)))
                for tile in c.occupied {
                    let hot = layout.focus == tile
                    let tint = hot ? [Ink.gilt, Ink.paper, Ink.gilt] : [Ink.paper, Ink.cream, Ink.paper]
                    let panel = Path(roundedRect: tile, cornerRadius: min(11, tile.height * 0.20))
                    g.fill(panel, with: .linearGradient(Gradient(colors: tint),
                        startPoint: CGPoint(x: tile.midX, y: tile.minY),
                        endPoint: CGPoint(x: tile.midX, y: tile.maxY)))
                    if min(tile.width, tile.height) > 30 {
                        Ornament.wash(&g, tile, active: hot)
                    }
                }
                g.clip(to: layout.excluded, options: .inverse)
                border.printBase(in: &g)
                for (i, gap) in layout.gaps.enumerated() {
                    if layout.side || !layout.flanksFocus(gap) {
                        Ornament.jewel(&g, at: CGPoint(x: gap.midX, y: gap.midY),
                                       radius: Ornament.radius(gap, vertical: layout.side), rose: i % 2 == 0)
                    }
                }
                Ornament.caps(&g, c)
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in
                    g.clip(to: layout.excluded, options: .inverse)
                    border.trace(in: &g, time: time)
                }
            }
            if let tile = layout.focus {
                Climber(tile: tile, layout: layout, instant: c.isPreview || still || !c.dockVisible)
                    .id(c.pressedIndex ?? c.hoveredIndex)
            }
        }
    }
}
