import DockMagicKit
import SwiftUI

struct ChromeBubbleSkin: DockSkin {
    let id = "chrome-bubble"
    let name = "Chrome Bubble"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0x5267ce, 0.10),
                   text: ink(Bubble.primary), secondaryText: ink(Bubble.secondary),
                   separator: ink(0x415189, 0.72))
    }
    func background(_ c: SkinContext) -> some View { BubbleBar(c: c) }
}

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

enum Bubble {
    static let primary = 0x0c1939
    static let secondary = 0x1b3054

    static func pulse(_ t: Double, _ index: Int, _ count: Int) -> Double {
        let phase = (t / 2.9 + 0.4).truncatingRemainder(dividingBy: Double(max(1, count)))
        guard Int(phase) == index else { return 0 }
        let amplitude = sin(.pi * (phase - floor(phase)))
        return amplitude * amplitude
    }

    static func sweep(_ t: Double, length: CGFloat) -> CGFloat {
        let cycle = max(13, length / 34)
        return (t / cycle + 0.27).truncatingRemainder(dividingBy: 1) * length
    }

    static func plate(_ r: CGRect, _ puff: CGFloat, side: Bool, button: Bool) -> CGRect {
        let gap = button ? 0.5 - puff * 0.5 : 0.7 - puff * (side ? 1.2 : 1.9)
        let edge = button ? gap : (side ? 2.05 : 2.0) - puff * (side ? 2.95 : 3.3)
        return r.insetBy(dx: side ? edge : gap, dy: side ? gap : edge)
    }
}

struct BubbleBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let side = c.edge != .bottom
        let chrome = Silver(c.size, side: side)
        let stars = Glint.positions(size: c.size, side: side, tiles: c.tiles,
                                    controls: [c.addButton, c.settingsButton, c.pinButton, c.separator].compactMap { $0 })
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in chrome.paint(&g) }
            ForEach(c.tiles.indices, id: \.self) { i in
                jelly(c.tiles[i], c.hoveredIndex == i, c.pressedIndex == i, side, false)
            }
            if let r = c.pinButton { jelly(r, c.hoveredControl == .pin, c.pressedControl == .pin, side, true) }
            if let r = c.addButton { jelly(r, c.hoveredControl == .add, c.pressedControl == .add, side, true) }
            if let r = c.settingsButton { jelly(r, c.hoveredControl == .settings, c.pressedControl == .settings, side, true) }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    chrome.shine(&g, t)
                    for (index, star) in stars.enumerated() {
                        star.draw(&g, pulse: Bubble.pulse(t, index, stars.count))
                    }
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }

    func jelly(_ rect: CGRect, _ hot: Bool, _ down: Bool, _ side: Bool, _ button: Bool) -> some View {
        let puff: CGFloat = down ? 0.65 : hot ? 1 : 0
        return Jelly(puff: puff, down: down, side: side, button: button)
            .frame(width: rect.width + 6, height: rect.height + 6)
            .position(x: rect.midX, y: rect.midY)
            .animation(reduceMotion || c.isPreview ? nil : .easeOut(duration: 0.19), value: puff)
    }
}
