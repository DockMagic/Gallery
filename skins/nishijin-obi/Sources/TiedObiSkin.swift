import DockMagicKit
import SwiftUI

struct TiedObiSkin: DockSkin {
    let id = "tied-obi"
    let name = "Tied Obi"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .white.opacity(0.045),
                   pressed: .black.opacity(0.16), selected: silk(0xF2BB56, 0.07),
                   text: silk(0xFFF4D9), secondaryText: silk(0xEEDCB8),
                   separator: silk(0xFFDD91))
    }

    func background(_ c: SkinContext) -> some View { Sash(c: c) }
}

// Draw along the length of the cloth, with the knot facing the desktop.
struct Loom {
    let length, depth: CGFloat
    let turn: Int

    init(size: CGSize, turn: Int) {
        self.turn = turn
        length = turn == 0 ? size.width : size.height
        depth = turn == 0 ? size.height : size.width
    }

    func aligned(_ r: CGRect) -> CGRect {
        if turn == 0 { return r }
        return CGRect(x: turn > 0 ? r.minY : length - r.maxY,
                      y: turn > 0 ? depth - r.maxX : r.minX,
                      width: r.height, height: r.width)
    }

    var unit: CGFloat { max(0.55, depth / 77) }
    var border: CGFloat { (turn == 0 ? 12.9 : 13.1) * unit }
    var weave: Weave { Weave(depth: depth, steps: turn == 0 ? 8 : 7) }
}

private struct Sash: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let loom = Loom(size: c.size, turn: c.edge == .bottom ? 0 : c.edge == .left ? 1 : -1)
        let controls = [c.addButton, c.settingsButton, c.pinButton, c.separator].compactMap { $0 }.map(loom.aligned)
        let tiles = c.tiles.map(loom.aligned)
        let items = tiles + controls
        let start = items.map(\.minX).min() ?? loom.depth
        let end = loom.length - (items.map(\.maxX).max() ?? 0)
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                loom.cloth(&g)
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    loom.glimmer(&g, t)
                }
            }
            Canvas { g, _ in
                loom.finish(&g, start: start, end: end, controls: controls)
            }
            ForEach(tiles.indices, id: \.self) { index in
                let r = tiles[index]
                let pressed = c.pressedIndex == index
                let tied = c.hoveredIndex == index || pressed
                Panel(loom: loom, tile: r, tie: tied ? 1 : 0, pressed: pressed)
                    .frame(width: r.width + 4, height: loom.depth)
                    .position(x: r.midX, y: loom.depth / 2)
                    .animation(reduced || !c.dockVisible ? nil : .easeInOut(duration: tied ? 0.68 : 0.38), value: tied)
            }
        }
        .frame(width: loom.length, height: loom.depth)
        .clipped()
        .rotationEffect(.degrees(Double(loom.turn) * 90))
        .frame(width: c.size.width, height: c.size.height)
    }
}

func silk(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: alpha)
}

func line(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) -> Path {
    Path { p in
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: a, y: b))
    }
}

func shape(_ coords: [(CGFloat, CGFloat)]) -> Path {
    Path { p in
        for (i, pair) in coords.enumerated() {
            let pt = CGPoint(x: pair.0, y: pair.1)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
    }
}

func dye(_ colors: [Int], _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, options: GraphicsContext.GradientOptions = []) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map { silk($0) }), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: a, y: b), options: options)
}

struct Weave {
    let depth: CGFloat
    let steps: Int
    var radius: CGFloat { max(1, depth) / (CGFloat(steps) * 1.5 + 2.5) }
    var pitch: CGFloat { sqrt(3) * radius }
    var first: CGFloat { 1.25 * radius }

    // Each strand draws three sides. Its neighbours complete the other three.
    func lattice(from left: CGFloat, to right: CGFloat, inner: Bool = false) -> Path {
        let w = pitch
        let r = radius
        var p = Path()
        for row in -1...(steps + 1) {
            let y = first + CGFloat(row) * r * 1.5
            let offset = row.isMultiple(of: 2) ? 0 : 0.5
            for col in (Int(floor(left / w)) - 1)...(Int(ceil(right / w)) + 1) {
                let x = (CGFloat(col) + offset) * w
                let a = inner ? 0.31 * w : w * 0.5
                let b = inner ? 0.62 * r : r
                p.move(to: CGPoint(x: x - a, y: y - b / 2))
                p.addLine(to: CGPoint(x: x, y: y - b))
                p.addLine(to: CGPoint(x: x + a, y: y - b / 2))
                p.addLine(to: CGPoint(x: x + a, y: y + b / 2))
                if inner {
                    p.addLine(to: CGPoint(x: x, y: y + b))
                    p.addLine(to: CGPoint(x: x - a, y: y + b / 2))
                    p.closeSubpath()
                }
            }
        }
        return p
    }
}

extension Loom {
    func cloth(_ g: inout GraphicsContext) {
        let field = Path(CGRect(x: 0, y: 0, width: length, height: depth))
        g.fill(field, with: dye([0x040D25, 0x1A3665, 0x112854, 0x08162E, 0x183666, 0x040D25], 0, 0, 0, depth))
        let pattern = weave.lattice(from: 0, to: length)
        let u = weave.pitch / 10
        g.stroke(pattern.offsetBy(dx: 0, dy: 0.7 * u), with: .color(silk(0x02091B)), lineWidth: 2.1 * u)
        g.stroke(pattern, with: dye([0xC78D3C, 0xFFE49B, 0xC08A37, 0xFBD17B, 0xAF7426, 0xFFF0A3, 0xD49D4C], 0, 0, depth * 1.7, depth, options: .mirror), lineWidth: 1.58 * u)
        g.stroke(weave.lattice(from: 0, to: length, inner: true), with: .color(silk(0xEDBE5F, 0.72)), lineWidth: 0.78 * u)

        var ribs = Path()
        for i in 0...Int(depth / 1.35) {
            let y = CGFloat(i) * 1.35
            ribs.addPath(line(0, y, length, y))
        }
        g.stroke(ribs, with: .color(silk(0x030C23, 0.34)), lineWidth: 0.42)
        var warp = Path()
        for i in 0...Int(length / 2 + depth) {
            let x = CGFloat(i) * 2
            warp.addPath(line(x, 0, x - depth * 0.36, depth))
        }
        g.stroke(warp, with: .color(silk(0xFFE9B9, 0.11)), lineWidth: 0.48)
    }

    func shinePosition(_ t: Double) -> CGFloat {
        let range = max(1, length + 4 * depth)
        let speed = max(24, range / 34)
        return (t * speed).truncatingRemainder(dividingBy: range) - 2 * depth
    }

    func glimmer(_ g: inout GraphicsContext, _ t: Double) {
        let x = shinePosition(t)
        let d = depth
        let span = CGRect(x: x - 1.6 * d, y: 0, width: 3.2 * d, height: d)
        guard span.minX < length, span.maxX > 0 else { return }
        let beam = Gradient(colors: [Color.clear, silk(0xFFE895, 0.21), silk(0xFFF7C8, 0.94), silk(0xFFE49B, 0.25), Color.clear])
        let light = GraphicsContext.Shading.linearGradient(beam,
                        startPoint: CGPoint(x: x - d, y: 0), endPoint: CGPoint(x: x + d, y: d))
        g.blendMode = .plusLighter
        g.stroke(weave.lattice(from: span.minX, to: span.maxX), with: light, lineWidth: weave.pitch * 0.15)
        g.opacity = 0.13
        g.fill(Path(span), with: light)
    }

    func finish(_ g: inout GraphicsContext, start: CGFloat, end: CGFloat, controls: [CGRect]) {
        let u = unit
        for frame in controls {
            // Keep the motif visible at reduced contrast beneath the controls.
            for i in 0..<4 {
                let pad = frame.insetBy(dx: -CGFloat(i) * u, dy: -CGFloat(i) * u)
                g.fill(Path(roundedRect: pad, cornerRadius: CGFloat(i + 2) * u),
                       with: .color(silk(0x061229, 0.32)))
            }
        }
        for far in [false, true] {
            var f = g
            if far {
                f.translateBy(x: length, y: depth)
                f.scaleBy(x: -1, y: -1)
            }
            f.fill(Path(CGRect(x: 0, y: 0, width: length, height: 1.9 * u)), with: dye([0x030D26, 0xE1BC70, 0x071434], 0, 0, 0, 1.9 * u))
            let w = min(11 * u, max(0, (far ? end : start) - 1))
            guard w > 0 else { continue }
            let flap = Path(CGRect(x: 0, y: 0, width: w, height: depth))
            f.fill(flap, with: dye([0x030B1C, 0x446089, 0x1D365E, 0x0B1835, 0x050F21], 0, 0, w, 0))
            f.fill(shape([(0, 0), (w, w), (w, depth - w), (0, depth)]), with: .color(silk(0x7294BC, 0.18)))
            f.stroke(line(0, 0, w, w), with: .color(silk(0xFFD17A, 0.6)), lineWidth: u)
            f.stroke(line(0, depth, w, depth - w), with: .color(silk(0x010719)), lineWidth: u)
            f.stroke(line(w * 0.72, 0, w * 0.72, depth), with: .color(silk(0xE8BC69)), lineWidth: min(1.25 * u, w * 0.24))
        }
    }
}
