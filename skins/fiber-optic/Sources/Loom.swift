import SwiftUI
import DockMagicKit

extension Color {
    init(rgb n: Int) {
        self.init(red: Double((n >> 16) & 255) / 255,
                  green: Double((n >> 8) & 255) / 255,
                  blue: Double(n & 255) / 255)
    }
}

func noise(_ n: Int) -> CGFloat {
    let x = sin(Double(n) * 73.557 + 3.2) * 43758.54
    return x - floor(x)
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

extension GraphicsContext {
    mutating func line(_ p: Path, _ width: CGFloat, _ color: Color) {
        stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    mutating func flare(_ pos: CGPoint, _ r: CGFloat, _ hue: Color, _ strength: Double) {
        let area = CGRect(x: pos.x - r, y: pos.y - r, width: r * 2, height: r * 2)
        let ramp = Gradient(stops: [
            .init(color: hue.opacity(strength), location: 0),
            .init(color: hue.opacity(strength * 0.37), location: 0.38),
            .init(color: hue.opacity(0), location: 1)
        ])
        fill(Path(area), with: .radialGradient(ramp, center: pos, startRadius: 0, endRadius: r))
    }
}

// Work in points along and across the cable. Only the canvas changes orientation.
struct Loom: Equatable {
    let side: Bool
    let length, span: CGFloat
    let tiles, buttons: [CGRect]
}

extension Loom {
    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        side = vertical
        length = vertical ? c.size.height : c.size.width
        span = vertical ? c.size.width : c.size.height
        func orient(_ r: CGRect) -> CGRect {
            vertical ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
        }
        tiles = c.tiles.map(orient)
        buttons = [c.addButton, c.settingsButton, c.pinButton].compactMap { $0.map(orient) }
    }

    func orient(_ g: inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
    }

    var scale: CGFloat { min(1.6, max(0.74, span / 70)) }
    var shoulder: CGFloat { min(span * 0.16, max(6.5, span * (side ? 0.152 : 0.15))) }
    var bed: CGRect { CGRect(x: 0, y: 0, width: length, height: span) }
    var violet: Color { Color(rgb: 0x932bff) }
    var lime: Color { Color(rgb: 0xaaff10) }

    func lens(_ r: CGRect) -> CGRect {
        let inset = r.width > r.height * 1.4 ? 0 : min(2, r.width * 0.036)
        let across = min(shoulder, r.minY + (side ? 6.9 : 4.25))
        return CGRect(x: r.minX + inset, y: across, width: max(1, r.width - 2 * inset), height: span - 2 * across)
    }

    func radius(_ r: CGRect) -> CGFloat {
        min(r.width * 0.46, r.height * 0.46, span * (r.width > span * 1.3 ? 0.22 : 0.30))
    }

    func draw(in g: inout GraphicsContext) {
        orient(&g)
        let base = Path(roundedRect: bed.insetBy(dx: 1.5, dy: 0.45), cornerRadius: min(12, span * 0.18))
        g.fill(base, with: .linearGradient(Gradient(colors: [Color(rgb: 0x151238), Color(rgb: 0x030418), Color(rgb: 0x07051b), Color(rgb: 0x17103b)]), startPoint: .zero, endPoint: pt(0, span)))
        for lower in [false, true] {
            strands(&g, lower)
        }
        for tile in tiles {
            glass(&g, lens(tile), button: false, hot: false, down: false)
        }
        for button in buttons {
            glass(&g, seat(button), button: true, hot: false, down: false)
        }
    }

    func seat(_ button: CGRect) -> CGRect {
        let cut = min(1, button.height * 0.035)
        return button.insetBy(dx: cut, dy: cut)
    }

    func highlight(_ g: inout GraphicsContext, _ target: Target) {
        orient(&g)
        if target.pressed, let i = target.active, tiles.indices.contains(i) {
            glass(&g, lens(tiles[i]), button: false, hot: true, down: target.pressed)
        }
        if let b = target.button {
            glass(&g, seat(b), button: true, hot: true, down: target.pressed)
        }
    }

    func glass(_ g: inout GraphicsContext, _ r: CGRect, button: Bool, hot: Bool, down: Bool) {
        let rad = button ? min(r.width, r.height) * 0.47 : radius(r)
        func rim(_ amount: CGFloat) -> Path {
            Path(roundedRect: r.insetBy(dx: amount, dy: amount), cornerRadius: max(1, rad - amount), style: .circular)
        }
        let p = rim(0)
        let margin = min(r.minX, r.minY, length - r.maxX, span - r.maxY)
        let s = min(button ? 0.65 : scale, max(0.25, margin / 5.3))
        g.line(p, 5.4 * s, .black.opacity(0.45))
        g.line(p, 3.4 * s, .black.opacity(0.92))
        let face: [Color] = (down ? [0x08091a, 0x111327, 0x050814, 0x141731] : [0x56587a, 0x191d3a, 0x0a0d20, 0x080b1b, 0x11162b, 0x30304a]).map{ Color(rgb: $0) }
        let values: [CGFloat] = down ? [0, 0.1, 0.86, 1] : [0, 0.085, 0.28, 0.78, 0.94, 1]
        let gradient = Gradient(stops: zip(face, values).map{.init(color: $0, location: $1)})
        g.fill(p, with: .linearGradient(gradient, startPoint: pt(0, r.minY), endPoint: pt(0, r.maxY)))
        let silver = [0xe9ffff, 0x51578e, 0x171933, 0x48257f, 0x191b33, 0x5589ce, 0xffffff].map{ Color(rgb: $0) }
        g.stroke(p, with: .linearGradient(Gradient(colors: silver), startPoint: pt(r.minX, r.minY), endPoint: pt(r.maxX, r.maxY)), lineWidth: 1.3 * s)
        g.stroke(rim(1.15 * s), with: .linearGradient(Gradient(colors: [.white.opacity(0.38), .clear, .black.opacity(0.65)]), startPoint: pt(0, r.minY), endPoint: pt(0, r.maxY)), lineWidth: 1.05 * s)
        if hot {
            let ink = Gradient(colors: down ? [lime, .white, lime] : [violet, violet, Color(rgb: 0xd888ff), lime, lime])
            let paint = GraphicsContext.Shading.linearGradient(ink, startPoint: pt(r.minX, r.minY), endPoint: pt(r.maxX, r.maxY))
            var light = g
            for (w, a) in [(8.4, 0.22), (6.0, 0.42), (3.7, 0.97)] {
                light.opacity = a
                light.stroke(rim(-1.05 * s), with: paint, lineWidth: w * s)
            }
            light.line(rim(-0.25 * s), 1.25 * s, .white.opacity(0.91))
        }
    }
}
