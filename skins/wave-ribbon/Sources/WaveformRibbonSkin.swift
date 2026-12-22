import DockMagicKit
import SwiftUI

struct WaveformRibbonSkin: DockSkin {
    let id = "waveform-ribbon"
    let name = "Waveform Ribbon"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 16, shadow: false) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .white.opacity(0.06),
                   selected: .white.opacity(0.05), text: .white,
                   secondaryText: .white.opacity(0.93), separator: .white.opacity(0.28))
    }
    func background(_ c: SkinContext) -> some View { Ribbon(c: c) }
}

enum Signal {
    static let pitch = 5.0
    static let speed = 2.5
    static let hoverOpacity = 0.51
    static func position(_ index: Int, _ time: Double) -> Double {
        Double(index) * pitch - time * Signal.speed
    }

    static func height(_ index: Int, active: Bool) -> Double {
        let i = Double(index)
        let pulse = abs(sin(i * 0.193) * 0.72 + sin(i * 0.089 + 1.4) * 0.28)
        let detail = abs(sin(i * 1.14 + 0.4))
        let level = pulse * (0.48 + detail * 0.52)
        return active ? 0.52 + level * 0.41 : 0.11 + level * 0.52
    }

    static func tint(_ fraction: Double) -> Color {
        Color(red: 1 - 0.39 * fraction, green: 0.42 - 0.04 * fraction,
              blue: 0.39 + 0.61 * fraction)
    }
}

private struct Ribbon: View {
    let c: SkinContext
    let navy = Color(red: 0.035, green: 0.068, blue: 0.155)

    var body: some View {
        ZStack {
            navy
            DMAnimation(c, fps: 8) { time in
                Canvas { ctx, size in
                    let side = c.edge != .bottom
                    let length = side ? size.height : size.width
                    let depth = side ? size.width : size.height
                    let active = (c.pressedIndex ?? c.hoveredIndex).flatMap {
                        c.tiles.indices.contains($0) ? c.tiles[$0] : nil
                    }
                    let start = Int(floor(time * Signal.speed / Signal.pitch))
                    for i in start...(start + Int(ceil(length / Signal.pitch)) + 1) {
                        let x = Signal.position(i, time)
                        let margin = min(x, length - x)
                        guard margin >= 2 else { continue }
                        let hot = active.map { rect in
                            side ? (rect.minY...rect.maxY).contains(x) : (rect.minX...rect.maxX).contains(x)
                        } ?? false
                        let radius = min(16, depth / 2)
                        let offset = max(0, radius - margin + 1.25)
                        let limit = depth - 2 * (radius - sqrt(radius * radius - offset * offset))
                        let h = min(limit, depth * Signal.height(i, active: hot))
                        let y = (depth - h) / 2
                        let rect = side
                            ? CGRect(x: y, y: x - 1.25, width: h, height: 2.5)
                            : CGRect(x: x - 1.25, y: y, width: 2.5, height: h)
                        let alpha = min(1, (margin - 2) / 9)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 1.25),
                                 with: .color(Signal.tint(x / length).opacity(alpha)))
                    }
                    for tile in c.tiles {
                        let hot = tile == active
                        ctx.fill(Path(roundedRect: tile, cornerRadius: min(10, depth * 0.19)),
                                 with: .color(navy.opacity(hot ? 1 - Signal.hoverOpacity : 0.84)))
                    }
                    let controls: [(CGRect?, Bool)] = [
                        (c.addButton, c.hoveredControl == .add),
                        (c.settingsButton, c.hoveredControl == .settings),
                        (c.pinButton, c.hoveredControl == .pin)
                    ]
                    for (frame, hovered) in controls {
                        guard let button = frame else { continue }
                        let plate = Path(roundedRect: button, cornerRadius: 6)
                        ctx.fill(plate, with: .color(navy.opacity(0.75)))
                        if hovered { ctx.fill(plate, with: .color(.white.opacity(0.14))) }
                    }
                    if let line = c.separator {
                        ctx.fill(Path(line.insetBy(dx: -1, dy: -1)), with: .color(navy))
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.12), lineWidth: 0.75))
    }
}
