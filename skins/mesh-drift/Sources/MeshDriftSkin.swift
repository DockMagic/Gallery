import DockMagicKit
import SwiftUI

struct MeshDriftSkin: DockSkin {
    let id = "mesh-drift"
    let name = "Mesh Drift"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.045), text: .white,
                   secondaryText: Color(red: 0.97, green: 0.98, blue: 1),
                   separator: .white.opacity(0.38))
    }
    func background(_ c: SkinContext) -> some View { DriftField(c: c) }
}

struct DriftField: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    // Centres in long-axis and cross-axis units. Each moves on its own clock.
    static func centre(_ i: Int, _ time: Double) -> CGPoint {
        let base = [0.06, 0.48, 0.84, 1.08][i]
        let phase = Double(i) * 2.3
        let t = time * (0.029 + 0.005 * Double(i))
        return CGPoint(x: base + 0.082 * sin(t + phase),
                       y: 0.5 + 0.52 * cos(t * 1.37 + phase))
    }

    static let inks = [Color(red: 0.45, green: 0.16, blue: 0.77),
                       Color(red: 0, green: 0.45, blue: 0.49),
                       Color(red: 0.76, green: 0.27, blue: 0.08),
                       Color(red: 0.38, green: 0.11, blue: 0.58)]

    // One stationary monochrome texture, shared by every frame.
    static let grain: Image = {
        var bytes = [UInt8]()
        for _ in 0..<(512 * 512) {
            bytes.append(UInt8.random(in: 0...255))
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        let image = CGImage(width: 512, height: 512, bitsPerComponent: 8,
                            bitsPerPixel: 8, bytesPerRow: 512, space: CGColorSpaceCreateDeviceGray(),
                            bitmapInfo: [], provider: provider, decode: nil,
                            shouldInterpolate: false, intent: .defaultIntent)!
        return Image(decorative: image, scale: 2)
    }()

    static let glow = Color(red: 0.35, green: 0.436, blue: 0.74)
    static let hoverStrength = 0.80
    static let pressStrength = 0.58

    static func poolSize(_ rect: CGRect) -> CGSize {
        CGSize(width: rect.width * 1.55, height: rect.height * 1.55)
    }

    var target: CGRect? {
        if let control = c.pressedControl ?? c.hoveredControl {
            switch control {
            case .pin: return c.pinButton
            case .add: return c.addButton
            case .settings: return c.settingsButton
            }
        }
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }

    var body: some View {
        let side = c.edge != .bottom
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let pressed = c.pressedIndex != nil || c.pressedControl != nil
        ZStack(alignment: .topLeading) {
            Color(red: 0.095, green: 0.046, blue: 0.19)
            DMAnimation(c, fps: 2) { t in
                Canvas { ctx, size in
                    for i in Self.inks.indices {
                        let p = Self.centre(i, t)
                        let color = Self.inks[i]
                        let radius = [0.56, 0.39, 0.34, 0.28][i]
                        var layer = ctx
                        layer.translateBy(x: size.width * (side ? p.y : p.x),
                                          y: size.height * (side ? p.x : p.y))
                        layer.scaleBy(x: size.width * (side ? 1.48 : radius),
                                      y: size.height * (side ? radius : 1.48))
                        let gradient = Gradient(colors: [color.opacity(0.91), color.opacity(0.72),
                                                         color.opacity(0.29), color.opacity(0)])
                        layer.fill(Path(CGRect(x: -1, y: -1, width: 2, height: 2)),
                                   with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: 1))
                    }
                }
            }
            Canvas { ctx, size in
                for rect in c.tiles {
                    ctx.fill(Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * 0.19),
                             with: .color(.black.opacity(0.15)))
                }
            }
            if let r = target {
                Circle()
                    .fill(RadialGradient(stops: [
                        .init(color: Self.glow, location: 0),
                        .init(color: Self.glow.opacity(0.96), location: 0.42),
                        .init(color: Self.glow.opacity(0.72), location: 0.62),
                        .init(color: Self.glow.opacity(0.18), location: 0.83),
                        .init(color: Self.glow.opacity(0), location: 1)
                    ], center: .center, startRadius: 0, endRadius: 50))
                    .frame(width: 100, height: 100)
                    .scaleEffect(x: Self.poolSize(r).width / 100, y: Self.poolSize(r).height / 100)
                    .opacity(pressed ? Self.pressStrength : Self.hoverStrength)
                    .position(x: r.midX, y: r.midY)
                    .transition(.opacity)
            }
            Rectangle().fill(ImagePaint(image: Self.grain)).opacity(0.034)
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.84), .white.opacity(0.24),
                                                       .white.opacity(0.58)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.85)
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(shape)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.28), value: target)
    }
}
