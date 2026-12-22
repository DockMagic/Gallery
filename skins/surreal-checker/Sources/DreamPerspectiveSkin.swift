import DockMagicKit
import SwiftUI

struct DreamPerspectiveSkin: DockSkin {
    let id = "dream-perspective"
    let name = "Dream Perspective"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: ink(0xB89CEB).opacity(0.10), text: .white,
                   secondaryText: ink(0xE1D6F5), separator: ink(0xB6A0CD))
    }

    func background(_ c: SkinContext) -> some View { DreamBar(c: c) }
}

func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
          blue: Double(hex & 255) / 255)
}

struct DreamBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let controls = [c.pinButton, c.addButton, c.settingsButton, c.separator].compactMap { $0 }
        let plan = Landscape(size: c.size, side: c.edge != .bottom, tiles: c.tiles, controls: controls)
        let active = c.pressedIndex ?? c.hoveredIndex
        let button = c.pressedControl ?? c.hoveredControl
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                plan.paintGround(&g)
                for r in [c.pinButton, c.addButton, c.settingsButton].compactMap({ $0 }) {
                    let lit = (button == .add && r == c.addButton) ||
                              (button == .settings && r == c.settingsButton) ||
                              (button == .pin && r == c.pinButton)
                    let shape = Path(roundedRect: r, cornerRadius: min(6, r.width * 0.27))
                    g.fill(shape, with: .color(ink(lit ? 0x644065 : 0x24183D)))
                    if lit {
                        g.stroke(shape, with: .color(ink(0xFFCF9C)), lineWidth: c.pressedControl == nil ? 1.4 : 2)
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let tile = plan.plates[i]
                LightDoor(open: active == i ? 1 : 0, pressed: c.pressedIndex == i)
                    .frame(width: tile.width + 4, height: tile.height + (plan.side ? 2 : 12))
                    .position(x: tile.midX, y: tile.midY)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.26), value: active == i)
            }
            TimelineView(.periodic(from: .now, by: 60)) { clock in
                let sun = DreamLight(date: clock.date)
                Canvas { g, _ in
                    for object in plan.objects {
                        object.shadow(&g, sun)
                        if object.kind != .orb { object.stone(&g) }
                    }
                }
            }
            ForEach(plan.objects.indices, id: \.self) { i in
                let obj = plan.objects[i]
                if obj.kind == .orb {
                    DMAnimation(c, fps: 6) { time in
                        Canvas { g, _ in obj.sphere(&g, time: time) }
                            .frame(width: obj.width, height: obj.height)
                    }
                    .frame(width: obj.width, height: obj.height)
                    .position(x: obj.x, y: obj.foot - obj.height / 2)
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}
