import DockMagicKit
import SwiftUI

struct MonoSegmentsSkin: DockSkin {
    let id = "mono-segments"
    let name = "Mono Segments"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(c.tiles.indices, id: \.self) { i in
                Segment(rect: c.tiles[i], vertical: c.edge != .bottom, button: false,
                        hovered: c.hoveredIndex == i, pressed: c.pressedIndex == i)
            }
            if let rect = c.addButton {
                Segment(rect: rect, vertical: c.edge != .bottom, button: true,
                        hovered: c.hoveredControl == .add, pressed: c.pressedControl == .add)
            }
            if let rect = c.settingsButton {
                Segment(rect: rect, vertical: c.edge != .bottom, button: true,
                        hovered: c.hoveredControl == .settings, pressed: c.pressedControl == .settings)
            }
            if let rect = c.pinButton {
                Segment(rect: rect, vertical: c.edge != .bottom, button: true,
                        hovered: c.hoveredControl == .pin, pressed: c.pressedControl == .pin)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}

struct Segment: View {
    let rect: CGRect
    let vertical, button, hovered, pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(rect: CGRect, vertical: Bool, button: Bool, hovered: Bool, pressed: Bool) {
        self.rect = rect
        self.vertical = vertical
        self.button = button
        self.hovered = hovered
        self.pressed = pressed
    }

    static let duration = 0.16
    var shade: Double { pressed ? 0.24 : hovered ? 0.34 : 0.155 }
    var lift: CGFloat { hovered && !pressed ? 1.5 : 0 }
    var plate: CGRect {
        if button { return rect.insetBy(dx: 0.5, dy: 0.5) }
        let gap: CGFloat = 0.5
        return rect.insetBy(dx: vertical ? -1 : gap, dy: vertical ? gap : -1)
    }

    var body: some View {
        let radius = min(plate.width, plate.height) * (button ? 0.5 : 0.44)
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Color(white: shade, opacity: 0.96))
            .frame(width: plate.width, height: plate.height)
            .offset(y: reduceMotion ? 0 : -lift)
            .animation(.easeInOut(duration: Self.duration), value: shade)
            .position(x: rect.midX, y: rect.midY)
    }
}
