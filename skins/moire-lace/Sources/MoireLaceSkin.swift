import DockMagicKit
import SwiftUI

struct MoireLaceSkin: DockSkin {
    let id = "moire-lace"
    let name = "Moire Lace"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14) }
    var colors: SkinColors {
        SkinColors(hover: .white.opacity(0.045), pressed: .white.opacity(0.09),
                   selected: .white.opacity(0.06), text: .white,
                   secondaryText: .white.opacity(0.9), separator: .white.opacity(0.42))
    }
    func background(_ c: SkinContext) -> some View { LaceBar(c: c) }
}

enum Lace {
    static let silver = Color(red: 0.83, green: 0.89, blue: 0.96)
    static let pitch = 3.6
    static func angle(_ time: Double) -> Double {
        0.036 + 0.014 * sin(time * .pi / 52)
    }
    static func drift(_ time: Double) -> Double {
        time.truncatingRemainder(dividingBy: 18) * pitch / 18
    }
    static func ring(_ tile: CGRect, index: Int) -> CGRect {
        let inset = -2.0 + Double(index) * min(3.8, tile.size.minSide / 10)
        return tile.insetBy(dx: inset, dy: inset)
    }

    // Emphasize the beat between the two gratings even at small display scales.
    static func arc(_ x: Double, span: Double, amplitude: Double) -> Double {
        let i = floor(x / span)
        let u = x / span - i
        return (Int(i).isMultiple(of: 2) ? 1 : -1) * 3 * amplitude * u * (1 - u)
    }
    static func beat(_ x: Double, time: Double) -> Double {
        let delta = arc(x, span: 113, amplitude: 13) - arc(x, span: 120, amplitude: 16)
        let offset = delta + x * tan(angle(time)) + drift(time)
        return 0.056 * (1 - cos(2 * .pi * offset / pitch))
    }

    // Parallel cubic arcs. Extra rows cover both crests and the tilted ends.
    static func threads(length: Double, depth: Double, moving: Bool) -> Path {
        let amplitude = moving ? 13.0 : 16.0
        let span = moving ? 113.0 : 120.0
        let rows = Int(ceil((depth / 2 + 24 + length * 0.026) / pitch))
        let runs = Int(ceil((length / 2 + depth * 0.04 + 12) / span))
        var path = Path()
        for row in -rows...rows {
            let y = Double(row) * pitch
            path.move(to: CGPoint(x: -Double(runs) * span, y: y))
            for i in -runs..<runs {
                let x = Double(i) * span
                let peak = y + (i.isMultiple(of: 2) ? amplitude : -amplitude)
                path.addCurve(to: CGPoint(x: x + span, y: y),
                              control1: CGPoint(x: x + span / 3, y: peak),
                              control2: CGPoint(x: x + 2 * span / 3, y: peak))
            }
        }
        return path
    }
}

private extension CGSize {
    var minSide: CGFloat { min(width, height) }
}

struct LaceBar: View {
    let c: SkinContext
    let rim = RoundedRectangle(cornerRadius: 14, style: .continuous)

    var body: some View {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let depth = side ? c.size.width : c.size.height
        let still = Lace.threads(length: length, depth: depth, moving: false)
        let moving = Lace.threads(length: length, depth: depth, moving: true)
        ZStack {
            LinearGradient(colors: [Color(red: 0.18, green: 0.225, blue: 0.27),
                                    Color(red: 0.075, green: 0.105, blue: 0.15)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { g, size in
                g.translateBy(x: size.width / 2, y: size.height / 2)
                if side { g.rotate(by: .degrees(90)) }
                g.stroke(still, with: .color(Lace.silver.opacity(0.23)), lineWidth: 0.83)
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g, size in
                    g.translateBy(x: size.width / 2, y: size.height / 2)
                    if side { g.rotate(by: .degrees(90)) }
                    let count = max(2, Int(ceil(length / 5)))
                    let stops = (0...count).map { i -> Gradient.Stop in
                        let u = Double(i) / Double(count)
                        let glow = Lace.beat((u - 0.5) * length, time: t)
                        return Gradient.Stop(color: Lace.silver.opacity(glow), location: u)
                    }
                    let bar = CGRect(x: -length / 2, y: -depth / 2, width: length, height: depth)
                    g.fill(Path(bar), with: .linearGradient(Gradient(stops: stops),
                           startPoint: CGPoint(x: bar.minX, y: 0), endPoint: CGPoint(x: bar.maxX, y: 0)))
                    g.rotate(by: .radians(Lace.angle(t)))
                    g.translateBy(x: 0, y: Lace.drift(t))
                    g.stroke(moving, with: .color(Lace.silver.opacity(0.24)), lineWidth: 0.83)
                }
            }
            Canvas { g, _ in
                for (i, tile) in c.tiles.enumerated() {
                    let plate = Path(roundedRect: tile, cornerRadius: min(11, tile.size.minSide * 0.22))
                    g.fill(plate, with: .color(Color(red: 0.043, green: 0.065, blue: 0.10).opacity(0.61)))
                    if i == (c.pressedIndex ?? c.hoveredIndex) {
                        for (j, alpha) in [0.74, 0.44, 0.28, 0.19, 0.13].enumerated() {
                            let ellipse = Path(ellipseIn: Lace.ring(tile, index: j))
                            let bright = Lace.silver.opacity(alpha)
                            let soft = Lace.silver.opacity(alpha * 0.32)
                            let ink = GraphicsContext.Shading.linearGradient(
                                Gradient(colors: [bright, bright, soft, soft, soft, bright, bright]),
                                startPoint: CGPoint(x: tile.midX, y: tile.minY),
                                endPoint: CGPoint(x: tile.midX, y: tile.maxY))
                            g.stroke(ellipse, with: tile.width > tile.height * 1.6 ? ink : .color(bright),
                                     lineWidth: j == 0 ? 1.5 : 1)
                        }
                    }
                }
                for button in [c.addButton, c.settingsButton, c.pinButton].compactMap({ $0 }) {
                    g.fill(Path(ellipseIn: button), with: .color(.black.opacity(0.24)))
                }
            }
            rim.strokeBorder(Lace.silver.opacity(0.65), lineWidth: 0.65)
        }
        .clipShape(rim)
    }
}
