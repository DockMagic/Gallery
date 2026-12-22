import DockMagicKit
import SwiftUI

struct InkWashSkin: DockSkin {
    let id = "ink-wash"
    let name = "Ink Wash"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.black.opacity(0.055),
                   text: .black, secondaryText: .black, separator: .black.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Painting(c: c) }
}

enum Pigment {
    static let glaze = 0.69
    static let veil = Color(red:0.97,green:0.98,blue:0.98)
    static let paper = Color(red: 1, green: 0.976, blue: 0.907)
    static let soot = Color(red: 0.078, green: 0.092, blue: 0.092)
    static let stone = Color(red: 0.19, green: 0.23, blue: 0.25)
    static let cinnabar = Color(red: 0.78, green: 0.15, blue: 0.08)
}

struct Brush {
    var seed: UInt64
    mutating func random() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
    mutating func jitter() -> CGFloat { random() * 2 - 1 }
}

private struct Painting: View {
    let c: SkinContext
    @State private var mounted = false
    var side: Bool { c.edge != .bottom }
    var controls: [CGRect] { [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 } }

    var body: some View {
        ZStack {
            Backdrop(side: side)
            DMAnimation(c, fps: 6) { time in
                Canvas { g, s in Landscape.mist(&g, s, side, time) }
            }
            Canvas { g, s in
                // Carry the paper tint through narrow gaps to avoid isolating dark strips of rock.
                g.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Pigment.paper.opacity(0.36)))
                for rect in c.tiles + controls {
                    let radius = min(rect.width,rect.height) * 0.17
                    let path = Path(roundedRect: rect, cornerRadius: radius)
                    g.fill(path, with: .color(Pigment.paper.opacity(0.10)))
                }
                if let line = c.separator {
                    g.fill(Path(line.insetBy(dx: -0.5, dy: -0.5)), with: .color(Pigment.paper.opacity(0.5)))
                }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                Bloom(rect: c.tiles[i], dock: c.size, side: side, tileBand: InkDrop.band(for:c.tiles, side:side),
                      pressed: c.pressedIndex != nil, small: false, initial: !mounted)
                    .id(i)
            }
            Canvas { g, s in
                let plan = Details(size: s, side: side, tiles: c.tiles, divider: c.separator,
                                   pin: c.pinButton, buttons: [c.addButton,c.settingsButton].compactMap { $0 })
                plan.paint(&g)
            }
            if let rect = activeControl {
                Bloom(rect: rect, dock: c.size, side: side, pressed: c.pressedControl != nil, small: true, initial: !mounted)
                    .id(rect.origin.x + rect.origin.y)
            }
        }
        .onAppear { mounted = true }
    }
    private var activeControl: CGRect? {
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
}


// Keep the textured landscape independent of pointer and clock updates.
private struct Backdrop: View {
    let side: Bool
    var body: some View {
        Canvas { g, s in Landscape.paint(&g, s, side) }
    }
}
