import DockMagicKit
import SwiftUI

struct CountrysideTrainSkin: DockSkin {
    let id = "countryside-train"
    let name = "Countryside Train"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: ink(0x421b11, 0.14), text: ink(0xfff4d9),
                   secondaryText: ink(0xf8e6c9), separator: ink(0xffdb86))
    }

    func background(_ c: SkinContext) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            Carriage(c: c, plan: Cabin(c), light: Daylight(date: clock.date))
        }
    }
}

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

struct Pane {
    let rect: CGRect
    let hot: Bool
    let down: Bool
    var radius: CGFloat { min(17, min(rect.width, rect.height) * 0.24) }
    var path: Path { Path(roundedRect: rect, cornerRadius: radius) }
    var scale: CGFloat { min(1.35, rect.height / 65, rect.width / 74) }

    init(_ r: CGRect, hot: Bool = false, down: Bool = false) {
        rect = r
        self.hot = hot || down
        self.down = down
    }
}

struct Cabin {
    let side: Bool
    let panes: [Pane]
    var buttons: [Pane] = []
    var ends: [Pane] = []
    var routes: [Route] = []

    init(_ c: SkinContext) {
        side = c.edge != .bottom
        panes = c.tiles.enumerated().compactMap { i, r in
            guard r.width > 0, r.height > 0 else { return nil }
            return Pane(r, hot: c.hoveredIndex == i, down: c.pressedIndex == i)
        }
        if let r = c.addButton {
            buttons.append(Pane(r, hot: c.hoveredControl == .add, down: c.pressedControl == .add))
        }
        if let r = c.settingsButton {
            buttons.append(Pane(r, hot: c.hoveredControl == .settings, down: c.pressedControl == .settings))
        }
        if let r = c.pinButton {
            buttons.append(Pane(r, hot: c.hoveredControl == .pin, down: c.pressedControl == .pin))
        }
        let bar = CGRect(origin: .zero, size: c.size)
        let inset = min(6, (side ? bar.width : bar.height) * 0.07)
        let edge = side ? (c.separator?.maxY ?? c.tiles.last?.maxY ?? 0)
                        : (c.separator?.maxX ?? c.tiles.last?.maxX ?? 0)
        let start = edge + inset
        let span = (side ? bar.height : bar.width) - start - inset
        if span > 8 {
            let end = side
                ? CGRect(x: inset, y: start, width: bar.width - 2 * inset, height: span)
                : CGRect(x: start, y: inset, width: span, height: bar.height - 2 * inset)
            ends.append(Pane(end))
        }

        // Windows at the same height share a single continuous view across the carriage.
        if !side, let first = panes.first, panes.allSatisfy({ $0.rect.minY == first.rect.minY && $0.rect.height == first.rect.height }) {
            routes.append(Route(panes, phase: 0))
        } else {
            for (i, pane) in panes.enumerated() {
                routes.append(Route([pane], phase: CGFloat(i) * 131))
            }
        }
        for end in ends { routes.append(Route([end], phase: 74)) }
    }
}

struct Carriage: View {
    let c: SkinContext
    let plan: Cabin
    let light: Daylight

    func glass(_ g: inout GraphicsContext, _ p: Pane) {
        let dim = ink(0x071124, light.centerOpacity)
        let clear = ink(0x071124, light.tint - 0.115)
        g.fill(p.path, with: vertical([clear, dim, dim, dim, clear],p.rect))
    }

    var body: some View {
        ZStack {
            Canvas { g, size in
                wood(&g, size, side: plan.side)
                for route in plan.routes {
                    var sky = route.bounds
                    sky.size.height = route.level + 40 * route.scale
                    g.fill(route.mask, with: vertical(light.sky, sky))
                }
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in
                    for route in plan.routes {
                        route.draw(g, light, time)
                    }
                    for p in plan.panes where p.hot {
                        glass(&g, p)
                        drapes(g, p, swing: Journey.swing(time))
                    }
                }
            }
            Canvas { g, _ in
                for p in plan.panes {
                    if !p.hot { glass(&g, p) }
                    rim(&g, p)
                }
                for p in plan.ends {
                    g.fill(p.path, with: .color(ink(0x071124, light.tint * 0.58)))
                    rim(&g, p)
                }
                for p in plan.panes {
                    if !p.hot { drapes(g, p, swing: 0) }
                    lamp(g, p)
                }
                for button in plan.buttons {
                    let r = button.rect
                    let plate = Path(roundedRect: r, cornerRadius: min(r.height, r.width) * 0.38)
                    g.fill(plate, with: .color(ink(button.hot ? 0x783411 : 0x10151f, button.hot ? 0.86 : 0.52)))
                    g.stroke(plate, with: .color(ink(0xffd889, button.hot ? 1 : 0.65)), lineWidth: button.hot ? 2 : 1)
                }
            }
        }
    }
}
