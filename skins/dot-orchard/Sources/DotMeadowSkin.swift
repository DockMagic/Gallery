import DockMagicKit
import SwiftUI

struct DotMeadowSkin: DockSkin {
    let id = "dot-meadow"
    let name = "Dot Meadow"

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 17) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.orange.opacity(0.14), text: Pigment.ink.color,
                   secondaryText: Pigment.muted.color, separator: Pigment.muted.color.opacity(0.52))
    }

    func background(_ c: SkinContext) -> some View { DotMeadowSkinBackground(c: c) }
}

struct DotMeadowSkinBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func wash(_ frame: CGRect, focus: Bool, down: Bool) -> some View {
        let bar = min(frame.width, frame.height)
        let corner = bar * 0.216
        return ZStack {
            RoundedRectangle(cornerRadius: corner + 1)
                .fill(Pigment.linen.color.opacity(Pigment.baseOpacity))
                .padding(-1.1)
            RoundedRectangle(cornerRadius: corner)
                .fill(Pigment.wash.color.opacity(Pigment.washOpacity))
            SunFocus(amount: focus || down ? 1 : 0, pressed: down)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.34), value: focus || down)
        }
        .frame(width: frame.width, height: frame.height)
        .position(x: frame.midX, y: frame.midY)
    }

    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            TimelineView(.periodic(from: .now, by: 60)) { clock in
                StillMeadow(side: side, palette: Daylight.local(clock.date)).equatable()
            }
            DMAnimation(c, fps: 6) { t in
                SunFlecks(time: t, side: side)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                wash(c.tiles[i], focus: c.hoveredIndex == i, down: c.pressedIndex == i)
            }
            if let add = c.addButton {
                wash(add, focus: c.hoveredControl == .add, down: c.pressedControl == .add)
            }
            if let settings = c.settingsButton {
                wash(settings, focus: c.hoveredControl == .settings, down: c.pressedControl == .settings)
            }
            if let pin = c.pinButton {
                wash(pin, focus: c.hoveredControl == .pin, down: c.pressedControl == .pin)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
    }
}
