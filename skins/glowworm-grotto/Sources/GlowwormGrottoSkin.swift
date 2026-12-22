import DockMagicKit
import SwiftUI

struct GlowwormGrottoSkin: DockSkin {
    let id = "glowworm-grotto"
    let name = "Glowworm Grotto"
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: Color.mint.opacity(0.18), pressed: Color.mint.opacity(0.24),
                   selected: Color.teal.opacity(0.18), text: Color(red: 0.83, green: 1, blue: 0.94),
                   secondaryText: Color(red: 0.63, green: 0.86, blue: 0.82), separator: Color.mint.opacity(0.34))
    }
    func background(_ c: SkinContext) -> some View {
        GrottoView(context: c, scene: Cavern(c))
    }
}

private struct GrottoView: View {
    let context: SkinContext
    let scene: Cavern
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var falling: (drop: Drop, entered: Date, size: CGSize)?

    var body: some View {
        ZStack {
            Canvas { g, _ in scene.paint(&g) }
            DMAnimation(context, fps: 8) { t in
                let event = reduceMotion ? nil : falling
                Canvas { g, _ in
                    scene.illuminate(&g, at: t)
                    if let event, event.size == context.size {
                        scene.ripple(&g, event.drop, age: Date().timeIntervalSince(event.entered))
                    }
                }
            }
        }
        .onChange(of: context.hoveredIndex, initial: true) { _, tile in
            // A brief visit still makes a ripple. A new tile replaces the previous drop.
            if tile != nil, let drop = scene.drop, !reduceMotion {
                falling = (drop, Date(), context.size)
            }
        }
    }
}
