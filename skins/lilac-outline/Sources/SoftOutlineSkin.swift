import DockMagicKit
import SwiftUI

enum Sticker {
    static let ink = Color(red: 54/255, green: 22/255, blue: 72/255)
    static let lilac = Color(red: 232/255, green: 216/255, blue: 252/255)
    static let enter = 0.28
    static let leave = 0.16

    // A cubic ease-out with a small outward excursion before settling.
    static func inset(_ phase: CGFloat, span: CGFloat) -> CGFloat {
        let u = 1 - phase
        return min(5, span * 0.11) * u * u * (3 * u - 2)
    }
}

struct SoftOutlineSkin: DockSkin {
    let id = "soft-outline"
    let name = "Soft Outline"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: Sticker.ink.opacity(0.07),
                   selected: Sticker.ink.opacity(0.05), text: Sticker.ink,
                   secondaryText: Sticker.ink, separator: Sticker.ink.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View {
        let height = min(c.size.width, c.size.height)
        let rim = RoundedRectangle(cornerRadius: height * 0.42, style: .continuous)
        return ZStack(alignment: .topLeading) {
            rim.fill(Sticker.lilac)
            rim.strokeBorder(Sticker.ink, lineWidth: min(4, height * 0.06))
            ForEach(c.tiles.indices, id: \.self) { i in
                Ring(rect: c.tiles[i].insetBy(dx: c.edge == .bottom ? 0 : 1.8, dy: 0), active: c.hoveredIndex == i || c.pressedIndex == i)
            }
            if let r = c.addButton {
                Ring(rect: r, active: c.hoveredControl == .add || c.pressedControl == .add)
            }
            if let r = c.settingsButton {
                Ring(rect: r, active: c.hoveredControl == .settings || c.pressedControl == .settings)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}

private struct Ring: View {
    let rect: CGRect
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let span = min(rect.width, rect.height)
        let radius = span * 0.25
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Color.white.opacity(0.17))
            .overlay(Outline(phase: active ? 1 : 0, span: span, radius: radius))
            .animation(reduce ? nil : (active ? .linear(duration: Sticker.enter) : .easeOut(duration: Sticker.leave)), value: active)
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
    }
}

private struct Outline: View, Animatable {
    var phase: CGFloat
    let span: CGFloat
    let radius: CGFloat
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(Sticker.ink, lineWidth: min(2.75, max(2, span * 0.061)))
            .padding(Sticker.inset(phase, span: span))
            .opacity(Double(min(1, phase * 1.8)))
    }
}
