import DockMagicKit
import SwiftUI

struct HairlineSkin: DockSkin {
    let id = "hairline"
    let name = "Hairline"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14, shadow: false) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .clear, text: .white,
                   secondaryText: .white.opacity(0.95), separator: .white.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View { HairlineBackground(c: c) }
}

enum HairlineGeometry {
    static let fill = 0.22
    static let scrim = 0.56

    static func progress(_ time: Double, perimeter: CGFloat) -> Double? {
        let phase = time.truncatingRemainder(dividingBy: 30)
        let duration = min(14, max(5, perimeter / 190))
        return phase < duration ? phase / duration : nil
    }

    static func underline(_ size: CGSize, side: Bool) -> Path {
        let x = size.width * (side ? 0.045 : 0.09)
        let y = size.height + 1
        var p = Path()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: size.width - x, y: y))
        return p
    }
}

struct HairlineBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let rect = CGRect(origin: .zero, size: c.size).insetBy(dx: 1.75, dy: 1.75)
        let radius = min(12.25, rect.height / 2, rect.width / 2)
        let rim = Path(roundedRect: rect, cornerRadius: radius, style: .circular)
        let length = 2 * (rect.width + rect.height) - (8 - 2 * CGFloat.pi) * radius
        ZStack(alignment: .topLeading) {
            // The host supplies tile bounds only. Feather a single fill across
            // the short axis so there are no seams between neighboring labels.
            rim.fill(LinearGradient(stops: [
                .init(color: .black.opacity(HairlineGeometry.fill), location: 0),
                .init(color: .black.opacity(HairlineGeometry.scrim), location: 0.19),
                .init(color: .black.opacity(HairlineGeometry.scrim), location: 0.81),
                .init(color: .black.opacity(HairlineGeometry.fill), location: 1)
            ], startPoint: c.edge == .bottom ? .top : .leading,
               endPoint: c.edge == .bottom ? .bottom : .trailing))
            rim.stroke(.white.opacity(0.68), lineWidth: 0.65)
            DMAnimation(c, fps: 24) { time in
                if let t = HairlineGeometry.progress(time, perimeter: length) {
                    let span = 26 / length
                    let head = t * (1 + span)
                    let fade = min(1, min(t, 1 - t) * 30)
                    Canvas { ctx, _ in
                        for (fraction, width, opacity) in [(1.0, 2.0, 0.42), (0.53, 2.0, 1.0), (0.19, 3.5, 0.95)] {
                            let end = head - span * (1 - fraction) * 0.25
                            let start = max(0, end - span * fraction)
                            if end > start && start < 1 {
                                ctx.stroke(rim.trimmedPath(from: start, to: min(1, end)),
                                           with: .color(.white.opacity(opacity * fade)),
                                           style: StrokeStyle(lineWidth: width, lineCap: .round))
                            }
                        }
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let tile = c.tiles[i]
                let active = c.hoveredIndex == i || c.pressedIndex == i
                HairlineGeometry.underline(tile.size, side: c.edge != .bottom)
                    .trim(from: active ? 0 : 0.5, to: active ? 1 : 0.5)
                    .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .shadow(color: .black.opacity(0.8), radius: 1)
                    .animation(reduced ? nil : .easeOut(duration: 0.19), value: active)
                    .frame(width: tile.width, height: tile.height)
                    .offset(x: tile.minX, y: tile.minY)
            }
        }
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }
}
