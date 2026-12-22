import DockMagicKit
import SwiftUI

enum Ink {
    static let paper = Color(red: 0.18, green: 0.086, blue: 0.065)
    static let shade = Color(red: 0.105, green: 0.042, blue: 0.032)
    static let cream = Color(red: 1, green: 0.96, blue: 0.83)
    static let biscuit = Color(red: 1, green: 0.88, blue: 0.68)
    static let bands = [
        Color(red: 0.55, green: 0.263, blue: 0.135),
        Color(red: 0.82, green: 0.263, blue: 0.093),
        Color(red: 1, green: 0.506, blue: 0.109),
        Color(red: 1, green: 0.774, blue: 0.245)
    ]
}

struct RainbowSwoopSkin: DockSkin {
    let id = "rainbow-swoop"
    let name = "Rainbow Swoop"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 19) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: Ink.bands[1].opacity(0.12), text: Ink.cream,
                   secondaryText: Ink.biscuit, separator: Ink.cream.opacity(0.78))
    }

    func background(_ c: SkinContext) -> some View {
        SwoopArt(c: c)
    }
}

struct SwoopArt: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        ZStack {
            Ink.paper
            DMAnimation(c, fps: 8) { time in
                Canvas { g, size in
                    let side = c.edge != .bottom
                    let sweep = Sweep(length: side ? size.height : size.width,
                                      depth: side ? size.width : size.height, time: time)
                    // Map the ribbon across the bottom or in from either screen edge.
                    func point(_ along: CGFloat, _ inset: CGFloat) -> CGPoint {
                        if !side { return CGPoint(x: along, y: size.height - inset) }
                        return CGPoint(x: c.edge == .left ? inset : size.width - inset, y: along)
                    }
                    for i in 0...4 {
                        let d = sweep.depth * (0.47 - CGFloat(i) * 0.105)
                        let high = d + sweep.depth * 0.46
                        var p = Path()
                        p.move(to: point(0, d))
                        p.addLine(to: point(sweep.start, d))
                        p.addCurve(to: point(sweep.end, high),
                                   control1: point(sweep.center, d),
                                   control2: point(sweep.center, high))
                        p.addLine(to: point(sweep.length, high))
                        p.addLine(to: point(sweep.length, 0))
                        p.addLine(to: point(0, 0))
                        p.closeSubpath()
                        g.fill(p, with: .color(i == 4 ? Ink.paper : Ink.bands[i]))
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let tile = c.tiles[i]
                let active = c.hoveredIndex == i || c.pressedIndex == i
                if active {
                    Sunrise(pressed: c.pressedIndex == i)
                        .frame(width: tile.width, height: tile.height + 2)
                        .transition(.scale(scale: 0.72, anchor: .bottom).combined(with: .opacity))
                        .position(x: tile.midX, y: tile.midY - 1)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.24), value: c.hoveredIndex)
            Canvas { g, size in
                for (i, tile) in c.tiles.enumerated() {
                    let active = c.hoveredIndex == i || c.pressedIndex == i
                    let radius = min(tile.width, tile.height) * 0.21
                    let face = active ? tile.insetBy(dx: 2, dy: 2) : tile
                    let plate = Path(roundedRect: face, cornerRadius: active ? radius * 0.65 : radius)
                    g.fill(plate, with: .color(Ink.shade.opacity(active ? 0.61 : 0.68)))
                }
                func button(_ frame: CGRect?, _ active: Bool) {
                    guard let frame else { return }
                    let shape = Path(roundedRect: frame, cornerRadius: min(frame.width, frame.height) * 0.36)
                    g.fill(shape, with: .color(Ink.shade.opacity(0.8)))
                    if active { g.stroke(shape, with: .color(Ink.bands[3]), lineWidth: 2) }
                }
                let control = c.pressedControl ?? c.hoveredControl
                button(c.addButton, control == .add)
                button(c.settingsButton, control == .settings)
                button(c.pinButton, control == .pin)
                if let line = c.separator {
                    g.fill(Path(line.insetBy(dx: -1, dy: -1)), with: .color(Ink.paper))
                }
                g.fill(Self.grain(in: size), with: .color(Ink.cream.opacity(0.082)))
            }
        }
    }

    static func grain(in size: CGSize) -> Path {
        var seed: UInt32 = 73
        func fraction() -> CGFloat {
            seed = 1664525 &* seed &+ 1013904223
            return CGFloat(seed >> 16) / 65536
        }
        var path = Path()
        for _ in 0..<Int(size.width * size.height / 11) {
            path.addRect(CGRect(x: fraction()*size.width, y: fraction()*size.height,
                                width: 0.5 + fraction(), height: 0.7))
        }
        return path
    }
}

struct Sweep {
    let length, depth, center, start, end: CGFloat
    init(length: CGFloat, depth: CGFloat, time: Double) {
        self.length = length
        self.depth = depth
        let span = min(length * 0.42, depth * 2.25)
        let travel = min(length * 0.075, depth * 0.83)
        center = length - span/2 - min(length * 0.23, depth * 2.8) + travel * sin(time * .pi / 14)
        start = center - span/2
        end = center + span/2
    }
}

struct Sunrise: View {
    let pressed: Bool
    var body: some View {
        Canvas { g, size in
            sunrise(&g, in: CGRect(origin: .zero, size: size))
        }
    }

    func sunrise(_ g: inout GraphicsContext, in r: CGRect) {
        for i in 0...4 {
            let w = r.width * (0.5 - CGFloat(i) * 0.083)
            let h = r.height * (0.97 - CGFloat(i) * 0.155)
            var p = Path()
            p.move(to: CGPoint(x: r.midX - w, y: r.maxY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.maxY - h),
                       control1: CGPoint(x: r.midX - w, y: r.maxY - 0.65*h),
                       control2: CGPoint(x: r.midX - 0.62*w, y: r.maxY - h))
            p.addCurve(to: CGPoint(x: r.midX + w, y: r.maxY),
                       control1: CGPoint(x: r.midX + 0.62*w, y: r.maxY - h),
                       control2: CGPoint(x: r.midX + w, y: r.maxY - 0.65*h))
            let rim = p
            p.closeSubpath()
            g.fill(p, with: .color(i == 4 ? Ink.paper : Ink.bands[3-i]))
            if i == 0 {
                g.stroke(rim, with: .color(pressed ? Ink.cream : Ink.bands[3]), lineWidth: 3)
            }
        }
    }

}
