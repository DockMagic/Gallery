import SwiftUI

struct LightDoor: View, Animatable {
    var open: CGFloat
    let pressed: Bool
    var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    var body: some View {
        Canvas { g, size in
            guard open > 0 else { return }
            g.opacity = open
            let w = size.width, h = size.height
            let r = CGRect(x: 2.3, y: 1, width: w - 4.6, height: h - 4)
            let rise = min(w * 0.34, h * (w > h * 1.4 ? 0.19 : 0.26))
            let portal = arch(r, rise: rise)
            let light = ink(pressed ? 0xFFF8D5 : 0xFFD89C)
            let base = r.maxY
            g.fill(portal, with: wash([0x372051, 0x542D58, pressed ? 0x6A3550 : 0x5C304F], 0, base))
            // The leaf swings in from the left jamb. Its free edge recedes into the light.
            let edge = r.minX + r.width * (0.50 - 0.33 * open)
            let inset = min(h * 0.11, w * 0.10) * open
            let leaf = polygon([Point(x: r.minX, y: 1 + rise), Point(x: edge, y: 1 + rise + inset),
                                Point(x: edge, y: base - inset), Point(x: r.minX, y: base)])
            g.fill(leaf, with: .color(ink(0x2B163D)))
            g.stroke(leaf, with: .color(light.opacity(0.26)), lineWidth: 1.2)
            let glow = polygon([Point(x: edge, y: base - inset), Point(x: r.maxX, y: base),
                                Point(x: w, y: h), Point(x: 0, y: h)])
            g.fill(glow, with: .linearGradient(Gradient(stops: [
                .init(color: light.opacity(0), location: 0),
                .init(color: light.opacity(0.14), location: 0.54),
                .init(color: light, location: 1)
            ]),
                                               startPoint: Point(x: 0, y: base-inset), endPoint: Point(x: 0, y: h)))
            g.stroke(portal, with: .color(ink(0xFFAC89).opacity(0.08)), lineWidth: 9)
            g.stroke(portal, with: .color(ink(0xFFAC89).opacity(0.19)), lineWidth: 5)
            g.stroke(portal, with: wash([0xFFF3BE, 0xED966F, 0xFFEFB7], 0, h), lineWidth: pressed ? 2.8 : 1.9)
            g.fill(Path(CGRect(x: r.minX, y: base + 1, width: r.width, height: 1.6)), with: .color(light))
        }
    }
}
