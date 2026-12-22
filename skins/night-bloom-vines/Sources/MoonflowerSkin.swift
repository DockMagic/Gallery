import DockMagicKit
import SwiftUI

struct MoonflowerSkin: DockSkin {
    let id = "moonflower"
    let name = "Moonflower"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: ink(0x88f3e2,0.12),
                   text: .white, secondaryText: .white, separator: ink(0x96ecd1,0.58))
    }

    func background(_ c: SkinContext) -> some View {
        MoonflowerGarden(c: c, garden: Garden(c))
    }
}

func ink(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: alpha)
}

struct MoonflowerGarden: View {
    let c: SkinContext
    let garden: Garden
    @Environment(\.accessibilityReduceMotion) var reducedMotion
    @State private var change: Date?
    @State private var starts: [Int: Double] = [:]
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }

    static func ease(_ seconds: Double) -> Double {
        let u = max(0,min(1,seconds / 0.9))
        return u * u * (3 - 2 * u)
    }

    var body: some View {
        ZStack {
            Canvas { g, _ in
                garden.paintNight(&g)
                for (i, tile) in garden.tiles.enumerated() {
                    garden.plate(&g, tile, active == i, c.pressedIndex == i)
                }
                if let active, let flower = garden.flowers.first(where: { $0.tile == active }) {
                    garden.lightLeaves(&g, flower)
                }
                for (button, hovered, pressed) in [
                    (c.addButton, c.hoveredControl == .add, c.pressedControl == .add),
                    (c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings),
                    (c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin)
                ] {
                    if let button { garden.plate(&g, button, hovered || pressed, pressed, small: true) }
                }
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in
                    let mix = reducedMotion ? 1 : Self.ease(change.map { -$0.timeIntervalSinceNow } ?? 1)
                    for flower in garden.flowers {
                        let chosen = active != nil && flower.tile == active
                        let initial = flower.tile.flatMap { starts[$0] } ?? 0
                        let focus = initial * (1-mix) + (chosen ? mix : 0)
                        flower.paint(&g, time, focus, chosen)
                    }
                    for moth in garden.flights { moth.paint(&g, time) }
                }
            }
        }
        .onChange(of: active) { old, _ in
            // Preserve partial opening if the pointer crosses several tiles quickly.
            let progress = Self.ease(change.map { -$0.timeIntervalSinceNow } ?? 1)
            var next = starts.mapValues { $0 * (1-progress) }.filter { $0.value > 0.01 }
            if let old { next[old, default: 0] += progress }
            starts = next
            change = Date()
        }
    }
}
