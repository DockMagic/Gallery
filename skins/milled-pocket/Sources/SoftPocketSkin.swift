import DockMagicKit
import SwiftUI

struct SoftPocketSkin: DockSkin {
    let id = "soft-pocket"
    let name = "Soft Pocket"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0, shadow: true) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(white: 0.16), secondaryText: Color(white: 0.29),
                   separator: Color(white: 0.34).opacity(0.52))
    }

    func background(_ c: SkinContext) -> some View { Block(c: c) }
}

struct Block: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let bottom = c.edge == .bottom
        let light = CGSize(width: bottom ? -0.52 : (c.edge == .left ? 0.86 : -0.86),
                           height: bottom ? -0.86 : -0.52)
        let thickness = bottom ? c.size.height : c.size.width
        let radius = min(thickness * 0.36, 38)
        let bar = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack(alignment: .topLeading) {
            Relief(level: 0.78, light: light, slab: true)
                .frame(width: c.size.width, height: c.size.height)
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let pressed = c.pressedIndex == i
                let level: CGFloat = pressed ? -1.28 : (c.hoveredIndex == i ? 1 : -1)
                Relief(level: level, light: light, slab: false)
                    .animation(reduced || !c.dockVisible ? nil :
                        .easeInOut(duration: pressed ? 0.16 : 0.54), value: level)
                    .frame(width: r.width, height: r.height)
                    .position(x: r.midX, y: r.midY)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(bar)
        .id(c.dockVisible && !reduced)
    }
}

struct Relief: View, Animatable {
    var level: CGFloat
    let light: CGSize
    let slab: Bool
    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }

    static func depth(_ short: CGFloat) -> CGFloat {
        min(short * 0.155, 17)
    }

    var body: some View {
        Canvas { context, size in
            let size = CGSize(width: size.width - 8, height: size.height - 8)
            context.translateBy(x: 4, y: 4)
            let short = min(size.width, size.height)
            let d = Self.depth(short)
            let proud = max(0, level)
            let margin = slab ? 0 : d * (0.36 - 0.09 * proud)
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: margin, dy: margin)
            let radius = slab ? min(short * 0.36, 38) : min(short * 0.275, 32)
            func shape(_ inset: CGFloat, _ shift: CGFloat = 0) -> Path {
                let box = rect.insetBy(dx: inset, dy: inset)
                    .offsetBy(dx: light.width * shift, dy: light.height * shift)
                return RoundedRectangle(cornerRadius: max(0, radius - inset), style: .continuous).path(in: box)
            }
            let steps = 16
            if proud > 0 && !slab {
                for j in 0..<steps {
                    let t = (CGFloat(j) + 0.5) / CGFloat(steps)
                    context.fill(shape(d * (0.18 - t * 0.51), -d * 0.34 * proud),
                                 with: .color(.black.opacity(0.023 * proud * (1 - t * t))))
                }
            }
            let value = slab ? 0.846 : 0.846 + level * 0.047
            let wash = slab ? 0.027 : 0.009 * level
            func clay(_ v: CGFloat) -> Color {
                Color(red: v + 0.012, green: v, blue: v - 0.024)
            }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let span = short * 0.62
            let dx = light.width * span
            let dy = light.height * span
            context.fill(shape(0), with: .linearGradient(Gradient(colors: [clay(value + wash), clay(value - wash)]),
                startPoint: CGPoint(x: center.x + dx, y: center.y + dy),
                endPoint: CGPoint(x: center.x - dx, y: center.y - dy)))
            // Integrate offset crescents across the shoulder for a diffuse, rounded transition.
            let strength = Double(abs(level))
            for j in 0..<steps {
                let t = (CGFloat(j) + 0.5) / CGFloat(steps)
                let inset = d * (slab ? 0.42 : 0.48) * t * t
                let reach = d * (0.10 + (1 - t) * 1.04)
                let rim = shape(inset)
                for sign: CGFloat in [-1, 1] {
                    let bright = sign * level > 0
                    let ink: Color = bright ? .white : .black
                    let opacity = (bright ? 1.68 : 0.39) * strength / Double(steps)
                    var layer = context
                    layer.clip(to: rim)
                    layer.clip(to: shape(inset, -sign * reach), style: FillStyle(), options: .inverse)
                    layer.fill(rim, with: .color(ink.opacity(opacity)))
                }
            }
        }
        .padding(-4)
    }
}
