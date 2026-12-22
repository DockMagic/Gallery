import DockMagicKit
import SwiftUI

struct PastelAuraSkin: DockSkin {
    let id = "pastel-aura"
    let name = "Pastel Aura"
    var shell: SkinShell { SkinShell(material: true, cornerRadius: 21) }
    static let ink = Color(red: 0.20, green: 0.14, blue: 0.23)
    static let muted = Color(red: 0.29, green: 0.21, blue: 0.32)
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Self.ink.opacity(0.08),
                   text: Self.ink, secondaryText: Self.muted, separator: Self.ink.opacity(0.28))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack {
            LinearGradient(colors: [.white.opacity(0.98), Color(red: 0.98, green: 0.96, blue: 1).opacity(0.92)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            DMAnimation(c, fps: 6) { t in
                Canvas { context, size in
                    let side = c.edge != .bottom
                    let length = side ? size.height : size.width
                    let depth = side ? size.width : size.height
                    let count = Aura.count(length, depth)
                    for i in 0..<count {
                        let patch = Aura.patch(i, time: t, length: length, depth: depth, count: count)
                        let tint = Aura.tints[i % 3]
                        Aura.light(context, rect: side ? patch.transposed : patch,
                                   colors: [tint, tint.opacity(0.84), tint.opacity(0.46), tint.opacity(0.12), tint.opacity(0)])
                    }
                }
            }
            Canvas { context, _ in
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    Aura.glow(context, c.tiles[i], pressed: c.pressedIndex != nil)
                }
                let control = c.pressedControl ?? c.hoveredControl
                if let control {
                    let frame = control == .add ? c.addButton : control == .pin ? c.pinButton : c.settingsButton
                    if let frame { Aura.glow(context, frame, pressed: c.pressedControl != nil) }
                }
            }
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.92), lineWidth: 1)
                .padding(1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
    }
}

private extension CGRect {
    var transposed: CGRect { CGRect(x: minY, y: minX, width: height, height: width) }
}

enum Aura {
    static let tints = [Color(red: 1, green: 0.73, blue: 0.60),
                        Color(red: 0.54, green: 0.92, blue: 0.80),
                        Color(red: 0.76, green: 0.65, blue: 1)]

    static func count(_ length: CGFloat, _ depth: CGFloat) -> Int {
        max(3, Int((length / max(1, depth * 2.65)).rounded()))
    }

    static func patch(_ i: Int, time: Double, length: CGFloat, depth: CGFloat, count: Int) -> CGRect {
        let step = length / CGFloat(count)
        let wave = sin(time * 2 * .pi / (18 + Double(i % 3) * 2) + Double(i) * 2.1)
        let x = step * (Double(i) + 0.5)
        let y = depth * (i.isMultiple(of: 2) ? 0.28 : 0.73)
        let rx = step * (1.02 + 0.15 * wave)
        let ry = depth * (1.02 + 0.21 * wave)
        return CGRect(x: x-rx, y: y-ry, width: rx*2, height: ry*2)
    }

    // A unit radial gradient stretches independently along each axis without a blur pass.
    static func light(_ context: GraphicsContext, rect: CGRect, colors: [Color]) {
        guard rect.width > 0, rect.height > 0 else { return }
        var g = context
        g.translateBy(x: rect.midX, y: rect.midY)
        g.scaleBy(x: rect.width/2, y: rect.height/2)
        g.fill(Path(CGRect(x: -1, y: -1, width: 2, height: 2)),
               with: .radialGradient(Gradient(colors: colors), center: .zero, startRadius: 0, endRadius: 1))
    }

    static func glow(_ context: GraphicsContext, _ frame: CGRect, pressed: Bool) {
        let amber = Color(red: 1, green: pressed ? 0.59 : 0.70, blue: 0.51)
        let cream = Color(red: 1, green: 0.97, blue: 0.78)
        light(context, rect: frame.insetBy(dx: -frame.width*0.10, dy: -frame.height*0.10),
              colors: [cream, cream, Color(red: 1, green: 0.87, blue: 0.67),
                       amber.opacity(0.78), amber.opacity(0.48), amber.opacity(0)])
    }
}
