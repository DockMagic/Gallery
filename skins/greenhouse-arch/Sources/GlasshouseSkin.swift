import DockMagicKit
import SwiftUI

struct GlasshouseSkin: DockSkin {
    let id = "glasshouse"
    let name = "Glasshouse"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: paint(0x529966, 0.11), text: paint(Paints.ink),
                   secondaryText: paint(Paints.caption), separator: paint(0x48736a))
    }

    func background(_ c: SkinContext) -> some View { Conservatory(c: c) }
}

enum Paints {
    static let ink = 0x073728
    static let caption = 0x21503e
    static let shade = 0xb3dbce
    static let openShade = 0x83c2b6
}

func paint(_ value: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255,
          blue: Double(value & 255) / 255, opacity: opacity)
}

struct HousePlan {
    let bounds: CGRect
    let vertical: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    let clearOf: [CGRect]

    init(_ c: SkinContext) {
        bounds = CGRect(origin: .zero, size: c.size)
        vertical = c.edge != .bottom
        tiles = c.tiles
        controls = [c.addButton, c.settingsButton, c.pinButton, c.separator].compactMap { $0 }
        clearOf = tiles + controls
    }

    // Expand to the shared iron posts, stopping before any controls.
    func bay(_ index: Int) -> CGRect {
        let tile = tiles[index]
        var left = vertical ? 1.7 : max(1.7, tile.minX - 2.4)
        var right = vertical ? bounds.width - 1.7 : min(bounds.width - 1.7, tile.maxX + 2.4)
        var top = vertical ? max(1.5, tile.minY - 1.3) : 1.6
        var bottom = vertical ? min(bounds.height - 1.5, tile.maxY + 1.2) : bounds.height - 1.7
        for r in controls {
            if r.maxX <= tile.minX { left = max(left, r.maxX + 1.7) }
            if r.minX >= tile.maxX { right = min(right, r.minX - 1.7) }
            if r.maxY <= tile.minY { top = max(top, r.maxY + 1.7) }
            if r.minY >= tile.maxY { bottom = min(bottom, r.minY - 1.7) }
        }
        return CGRect(x: left, y: top, width: max(0, right-left), height: max(0, bottom-top))
    }

    var glazing: Path {
        var path = Path()
        for i in tiles.indices {
            let r = bay(i)
            let arch = Pane(size: r.size, lift: 0).arch
            path.addPath(arch, transform: CGAffineTransform(translationX: r.minX, y: r.minY))
        }
        return path
    }

    func canPlant(_ box: CGRect) -> Bool {
        bounds.insetBy(dx: 0.65, dy: 0.65).contains(box)
            && !clearOf.contains { $0.intersects(box) }
    }
}

enum Sun {
    static func cycle(_ length: CGFloat) -> Double { max(56, length / 16) }
    static func position(_ seconds: Double, length: CGFloat) -> CGFloat {
        length * (0.5 - 0.53 * cos(seconds * 2 * .pi / cycle(length)))
    }
}

struct Conservatory: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let plan = HousePlan(c)
        let glass = plan.glazing
        let moving = c.dockVisible && !reduceMotion && !c.isPreview
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                g.fill(Path(plan.bounds), with: .linearGradient(
                    Gradient(colors: [paint(0x94c9b5), paint(0xecfae9), paint(0xb6ded2)]),
                    startPoint: .zero, endPoint: CGPoint(x: plan.vertical ? c.size.width : 0,
                                                       y: plan.vertical ? 0 : c.size.height)))
                let buttons = [
                    (c.pinButton, c.pressedControl == .pin, c.hoveredControl == .pin),
                    (c.addButton, c.pressedControl == .add, c.hoveredControl == .add),
                    (c.settingsButton, c.pressedControl == .settings, c.hoveredControl == .settings)
                ]
                for (r, down, over) in buttons {
                    guard let r else { continue }
                    let state = down ? 0xffd57b : over ? 0xfff3b9 : 0xe5f6e6
                    g.fill(Path(ellipseIn: r), with: .color(paint(state)))
                }
                for index in plan.tiles.indices { architecture(&g, plan.bay(index)) }
            }
            ForEach(plan.tiles.indices, id: \.self) { index in
                let frame = plan.bay(index)
                let active = (c.pressedIndex ?? c.hoveredIndex) == index
                if frame.width > 6 && frame.height > 6 {
                    ZStack {
                        Sash(lift: active ? 1 : 0, pressed: c.pressedIndex == index)
                            .animation(moving ? .easeInOut(duration: active ? 0.46 : 0.29) : nil, value: active)
                        if active && (moving || c.isPreview) {
                            Breath(preview: c.isPreview)
                        }
                    }
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                }
            }
            DMAnimation(c, fps: 6) { seconds in
                Canvas { g, _ in
                    let length = plan.vertical ? c.size.height : c.size.width
                    let x = Sun.position(seconds, length: length)
                    let reach = min(215, max(68, length * 0.26))
                    let start = plan.vertical ? CGPoint(x: -23, y: x-reach) : CGPoint(x: x-reach, y: 0)
                    let end = plan.vertical ? CGPoint(x: 23, y: x+reach) : CGPoint(x: x+reach, y: reach*0.74)
                    let ray = Gradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: paint(0xffe389, 0.23), location: 0.35),
                        .init(color: paint(0xfff7bb, 0.53), location: 0.44),
                        .init(color: paint(0xfffbd6, 0.50), location: 0.47),
                        .init(color: paint(0xffffda, 0.14), location: 0.49),
                        .init(color: paint(0xffed98, 0.34), location: 0.55),
                        .init(color: .clear, location: 1)])
                    g.fill(glass, with: .linearGradient(ray, startPoint: start, endPoint: end))
                }
            }
            Canvas { g, _ in
                cornice(&g, plan)
                plantings(&g, plan)
            }
        }
    }
}
