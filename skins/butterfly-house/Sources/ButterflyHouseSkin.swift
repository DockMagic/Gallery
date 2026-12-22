import DockMagicKit
import SwiftUI

struct ButterflyHouseSkin: DockSkin {
    let id = "butterfly-house"
    let name = "Butterfly House"

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14) }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear,
                   selected: Glass.teal.opacity(0.13), text: Glass.ink,
                   secondaryText: Glass.secondary, separator: Glass.teal.opacity(0.78))
    }

    func background(_ c: SkinContext) -> some View { Conservatory(c: c) }
}

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
}

enum Glass {
    static let ink = Color(rgb: 0x073E40)
    static let secondary = Color(rgb: 0x124948)
    static let teal = Color(rgb: 0x157467)
    static let ivory = Color(rgb: 0xFFFBE5)
}

struct Conservatory: View {
    let c: SkinContext
    @State private var launches: [Int: Date] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let garden = Garden(c)
        ZStack {
            Canvas { g, _ in
                garden.paint(&g, context: c)
            }
            DMAnimation(c, fps: 10) { time in
                Canvas { g, _ in
                    let now = Date()
                    for spot in garden.spots {
                        let elapsed = launches[spot.index].map { now.timeIntervalSince($0) }
                        let pose = spot.pose(time: time, elapsed: reduced ? nil : elapsed)
                        Wings.draw(&g, pose: pose, index: spot.index)
                    }
                }
            }
            // Glaze the text area, including any wing tip seen through the glass.
            Canvas { g, _ in
                for (i, tile) in c.tiles.enumerated() {
                    let inset = min(c.tiles.count == 1 ? 7 : 5, min(tile.width, tile.height) * 0.11)
                    let core = tile.insetBy(dx: inset, dy: inset)
                    let active = i == c.hoveredIndex || i == c.pressedIndex
                    let wash = active ? Color(rgb: 0xFFF0BC) : Glass.ivory
                    g.fill(Path(roundedRect: core, cornerRadius: (c.tiles.count == 1 ? 14 : 11) * garden.unit),
                           with: .color(wash.opacity(c.tiles.count == 1 ? 0.68 : 0.56)))
                }
            }
        }
        .onAppear { launch(garden, c.hoveredIndex) }
        .onChange(of: c.hoveredIndex) { _, tile in launch(garden, tile) }
    }

    // A flight finishes even if the pointer moves on. Holding still doesn't retrigger it.
    private func launch(_ garden: Garden, _ tile: Int?) {
        guard let tile, !reduced, c.dockVisible else { return }
        let now = Date()
        var flights = launches.filter { now.timeIntervalSince($0.value) < Perch.duration }
        for spot in garden.spots where spot.near(tile) && flights[spot.index] == nil {
            flights[spot.index] = now
        }
        launches = flights
    }
}
