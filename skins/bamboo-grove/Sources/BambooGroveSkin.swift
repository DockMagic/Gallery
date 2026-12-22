import DockMagicKit
import SwiftUI

struct BambooGroveSkin: DockSkin {
    let id = "bamboo-grove"
    let name = "Bamboo Grove"

    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: Grove.jade.opacity(0.08), text: .white,
                   secondaryText: .white, separator: Color.white.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View { GroveView(c: c) }
}

struct Grove {
    static let jade = Color(red: 0.60, green: 1.0, blue: 0.79)
    static let pine = Color(red: 0.012, green: 0.106, blue: 0.083)
    static let wash = 0.69
    static let litWash = 0.68

    let size: CGSize
    let side: Bool
    var unit: CGFloat { max(1, side ? size.width : size.height) }
    var bounds: CGRect { CGRect(origin: .zero, size: size) }

    func radius(_ rect: CGRect) -> CGFloat {
        min(unit * 0.17, min(rect.width, rect.height) * 0.27)
    }

    // Keep the entire rim within the tile, even for a full-width side tile.
    func rim(_ rect: CGRect) -> Path {
        Path(roundedRect: rect.insetBy(dx: 0.6, dy: 0.6),
             cornerRadius: max(0, radius(rect) - 0.6), style: .continuous)
    }

    func panels(_ g: inout GraphicsContext, frames: [CGRect], focus: CGRect?, down: Bool) {
        for rect in frames {
            let lit = rect == focus
            let plate = Path(roundedRect: rect, cornerRadius: radius(rect), style: .continuous)
            g.fill(plate, with: .color(Self.pine.opacity(lit && !down ? Self.litWash : Self.wash)))
            let top = CGPoint(x: rect.midX, y: rect.minY)
            let foot = CGPoint(x: rect.midX, y: rect.maxY)
            if lit {
                g.fill(plate, with: .linearGradient(Gradient(colors: [
                    Self.jade.opacity(down ? 0.045 : 0.07), Color.clear, Self.jade.opacity(0.055)
                ]), startPoint: top, endPoint: foot))
                g.stroke(rim(rect), with: .color(down ? .white : Self.jade), lineWidth: 1.2)
            } else {
                g.stroke(rim(rect), with: .linearGradient(Gradient(colors: [
                    Color.white.opacity(0.21), Color.white.opacity(0.035), Self.pine.opacity(0.42)
                ]), startPoint: top, endPoint: foot), lineWidth: 0.8)
            }
        }
    }
}

private struct GroveView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var previous: CGRect?
    @State private var changed = Date.distantPast

    private var focus: CGRect? {
        if let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) {
            return c.tiles[index]
        }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        let grove = Grove(size: c.size, side: c.edge != .bottom)
        let target = focus
        let stems = grove.stems(tiles: c.tiles)
        ZStack {
            Canvas { g, _ in
                grove.distance(&g, focus: target)
            }
            DMAnimation(c, fps: 7) { time in
                let blend = reduceMotion ? 1.0 : Grove.ease(Date().timeIntervalSince(changed) / 0.48)
                Canvas { g, _ in
                    grove.wind(&g, stems: stems, time: time, focus: target, old: previous, blend: blend)
                }
            }
            Canvas { g, _ in
                grove.panels(&g, frames: c.occupied, focus: target,
                             down: c.pressedIndex != nil || c.pressedControl != nil)
            }
        }
        .onChange(of: target) { old, _ in
            previous = old
            changed = Date()
        }
    }
}
