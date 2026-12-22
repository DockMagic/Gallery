import SwiftUI
import DockMagicKit

enum Current {
    static let warmup = 0.5
    static let cooldown = 1.65
    static func duration(heating: Bool) -> Double { heating ? warmup : cooldown }

    // Low frequencies and independent phases keep neighbouring filaments out of step.
    static func shimmer(_ time: Double, _ index: Int) -> Double {
        let phase = Double(index) * 2.39
        return 0.061 + 0.026 * sin(2.2 * time + phase)
            + 0.012 * sin(5.7 * time - phase) + 0.006 * sin(8.1 * time + 2 * phase)
    }
}

struct GlowTubesSkin: DockSkin {
    let id = "glow-tubes"
    let name = "Glow Tubes"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: ink(0xff9835, 0.055), text: ink(0xfff2d5),
                   secondaryText: ink(0xffc37a), separator: ink(0xf3be72, 0.75))
    }

    func background(_ c: SkinContext) -> some View { Rack(c: c) }
}

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

struct Rack: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let fixtures = [c.addButton, c.settingsButton, c.pinButton]
        let stops = (fixtures + [c.separator]).compactMap { $0 }
        let tubes = c.tiles.map { Tube(tile: $0, side: side, size: c.size, obstacles: stops) }
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                walnut(&g, size, side)
                for tube in tubes { tube.draw(&g) }
                for (i, frame) in fixtures.enumerated() {
                    guard let frame else { continue }
                    let active = [c.hoveredControl, c.pressedControl].contains { state in
                        switch state {
                        case .add: return i == 0
                        case .settings: return i == 1
                        case .pin: return i == 2
                        default: return false
                        }
                    }
                    bezel(&g, frame, active)
                }
            }
            ForEach(tubes.indices, id: \.self) { i in
                let tube = tubes[i]
                let on = c.hoveredIndex == i || c.pressedIndex == i
                // Only composite the heated glass during transitions. Its shape stays fixed.
                Canvas { g, _ in
                    g.translateBy(x: -tube.box.minX, y: -tube.box.minY)
                    tube.heat(&g)
                }
                .frame(width: tube.box.width, height: tube.box.height)
                .opacity(on ? 1 : 0)
                .animation(reduced ? nil : .easeOut(duration: Current.duration(heating: on)), value: on)
                .position(x: tube.box.midX, y: tube.box.midY)
            }
            DMAnimation(c, fps: 6) { time in
                Canvas { g, _ in
                    for (i, tube) in tubes.enumerated() {
                        g.opacity = Current.shimmer(time, i)
                        g.stroke(tube.mesh, with: .color(ink(0xff7516)), lineWidth: 1.2)
                        g.stroke(tube.coil, with: .color(ink(0xff9824)), lineWidth: 3)
                    }
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}
