import DockMagicKit
import SwiftUI

struct HexShieldSkin: DockSkin {
    let id = "hex-shield"
    let name = "Hex Shield"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: Ice.tint.opacity(0.115),
                   pressed: Ice.tint.opacity(0.21), selected: Ice.tint.opacity(0.145),
                   text: .white, secondaryText: Ice.tint, separator: Ice.tint.opacity(0.48))
    }

    func background(_ c: SkinContext) -> some View { ShieldView(c: c) }
}

enum Ice {
    static let tint = Color(red: 0.64, green: 0.87, blue: 1)
    static let blue = Color(red: 0.21, green: 0.69, blue: 1)
    static let core = Color(red: 0.85, green: 0.97, blue: 1)
    static let plate = Color(red: 0.012, green: 0.031, blue: 0.066)
    static let field = Color(red: 0.025, green: 0.069, blue: 0.125)
    static let end = Color(red: 0.034, green: 0.145, blue: 0.235)
}

// A softly bevelled cut at each corner, including on the small control plates.
func shieldPath(_ rect: CGRect, cut: CGFloat) -> Path {
    let d = min(cut, min(rect.width, rect.height) * 0.28)
    let x = rect.minX, y = rect.minY, r = rect.maxX, b = rect.maxY
    let points = [CGPoint(x: x+d, y: y), CGPoint(x: r-d, y: y),
                  CGPoint(x: r, y: y+d), CGPoint(x: r, y: b-d),
                  CGPoint(x: r-d, y: b), CGPoint(x: x+d, y: b),
                  CGPoint(x: x, y: b-d), CGPoint(x: x, y: y+d)]
    func towards(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        let amount = min(1.6, 0.32*d) / max(1, hypot(b.x-a.x, b.y-a.y))
        return CGPoint(x: a.x + amount*(b.x-a.x), y: a.y + amount*(b.y-a.y))
    }
    var path = Path()
    for i in points.indices {
        let point = points[i]
        let before = towards(point, points[(i+7)%8])
        if i == 0 { path.move(to: before) } else { path.addLine(to: before) }
        path.addQuadCurve(to: towards(point, points[(i+1)%8]), control: point)
    }
    path.closeSubpath()
    return path
}

struct ShieldGrid {
    struct Cell {
        let center: CGPoint
        let outline: Path
        let intensity: Int
        let facet: Bool
    }

    let side: Bool
    let length: CGFloat
    let depth: CGFloat
    let cells: [Cell]

    init(size: CGSize, side: Bool, plates: [CGRect]) {
        self.side = side
        let w = side ? size.height : size.width
        let h = side ? size.width : size.height
        length = w
        depth = h
        // Fit a row just inside each rim. Keep the hexagons regular at every size.
        let margin = min(3, h * 0.06)
        let rows = max(1, Int(((h - 2*margin) / 5.4).rounded()))
        let pitch = (h - 2*margin) / CGFloat(rows)
        let a = pitch / 1.5
        let stride = max(1, sqrt(3) * a)
        let columns = Int(ceil(w / (2*stride))) + 1
        let interiors = plates.map { $0.insetBy(dx: a+4, dy: a+4) }.filter { !$0.isEmpty }
        let xOffsets: [CGFloat] = [0, stride/2, stride/2, 0, -stride/2, -stride/2]
        let yOffsets: [CGFloat] = [-a, -a/2, a/2, a, a/2, -a/2]
        var result = [Cell]()
        for row in -1...(rows+1) {
            let v = margin + CGFloat(row)*pitch
            let strips = interiors.filter { rect in
                side ? (rect.minX...rect.maxX).contains(v) : (rect.minY...rect.maxY).contains(v)
            }
            for column in -columns...columns {
                let u = w/2 + stride * (CGFloat(column) + (row.isMultiple(of: 2) ? 0 : 0.5))
                guard u >= -a && u <= w+a else { continue }
                let p = side ? CGPoint(x: v, y: u) : CGPoint(x: u, y: v)
                // Don't retain geometry entirely hidden by a solid plate.
                if strips.contains(where: { $0.contains(p) }) { continue }
                var hex = Path()
                for i in 0..<6 {
                    let x = u + xOffsets[i]
                    let y = v + yOffsets[i]
                    let point = side ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
                    if i == 0 { hex.move(to: point) } else { hex.addLine(to: point) }
                }
                hex.closeSubpath()
                let seed = abs(column*37 + row*73 + row*column*11) % 29
                let strength = Self.endLight(u, length: w)
                let bin = Int((strength * 5).rounded()) + (seed < 5 ? 2 : 0)
                result.append(Cell(center: p, outline: hex, intensity: bin, facet: seed < 4))
            }
        }
        cells = result
    }

    static func endLight(_ x: CGFloat, length: CGFloat) -> CGFloat {
        let fraction = min(1, abs(2*x/max(1, length) - 1))
        return fraction*fraction*fraction
    }

    func axis(_ p: CGPoint) -> CGFloat { side ? p.y : p.x }
    var endPoint: CGPoint { side ? CGPoint(x: 0, y: length) : CGPoint(x: length, y: 0) }

    func draw(in ctx: inout GraphicsContext, path: Path) {
        ctx.fill(path, with: .linearGradient(Gradient(colors: [Ice.end, Ice.field, Ice.field, Ice.field, Ice.end]),
                                             startPoint: .zero, endPoint: endPoint))
        ctx.clip(to: path)
        var lines = Array(repeating: Path(), count: 8)
        var facets = Path()
        for cell in cells {
            lines[cell.intensity].addPath(cell.outline)
            if cell.facet { facets.addPath(cell.outline) }
        }
        ctx.fill(facets, with: .color(Ice.blue.opacity(0.095)))
        for i in lines.indices {
            ctx.stroke(lines[i], with: .color(Ice.tint.opacity(0.11 + 0.046*Double(i))), lineWidth: 0.55)
        }
    }
}

enum ShieldMotion {
    static let lifetime = 0.94
    static let interval = 14.0
    static let sweepTime = 3.8

    static func band(_ offset: Double) -> Double {
        let falloff = max(0, 1 - offset*offset)
        return falloff*falloff
    }

    static func sweepWidth(_ length: CGFloat) -> CGFloat { max(14, length * 0.145) }

    static func shimmer(_ seconds: Double, length: CGFloat, depth: CGFloat) -> CGFloat? {
        let phase = seconds.truncatingRemainder(dividingBy: interval) / sweepTime
        guard phase >= 0 && phase < 1 else { return nil }
        let margin = sweepWidth(length) + depth * 0.18
        return phase * (length + 2*margin) - margin
    }

    static func range(depth: CGFloat, tile: CGRect?) -> CGFloat {
        max(95, depth * 2.1) + (tile.map { max($0.width, $0.height) * 0.5 } ?? 0)
    }

    static func ripple(age: Double, distance: CGFloat, reach: CGFloat) -> Double {
        guard age >= 0 && age < lifetime else { return 0 }
        let progress = age / lifetime
        let delay = 0.71 * distance / max(1, reach)
        let front = band((progress - delay) / 0.145)
        let echo = band((progress - delay - 0.22) / 0.12)
        return (front + 0.55*echo) * min(1, (1-progress)*2.4)
    }
}

struct ShieldView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var touch: CGRect?
    @State private var start = Date.distantPast

    private var hovered: CGRect? {
        guard let i = c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }

    var body: some View {
        let grid = ShieldGrid(size: c.size, side: c.edge != .bottom, plates: c.occupied)
        let bounds = CGRect(origin: .zero, size: c.size)
        let cut = min(10, grid.depth * 0.18)
        let shell = shieldPath(bounds.insetBy(dx: 0.6, dy: 0.6), cut: cut)
        ZStack {
            Canvas { ctx, _ in grid.draw(in: &ctx, path: shell) }
            if !reduced {
                DMAnimation(c, fps: touch == nil ? 12 : 24) { seconds in
                    let sweep = ShieldMotion.shimmer(seconds, length: grid.length, depth: grid.depth)
                    let age = Date().timeIntervalSince(start)
                    if sweep != nil || (touch != nil && age < ShieldMotion.lifetime) {
                        Canvas { ctx, _ in
                            ctx.clip(to: shell)
                            drawLight(in: &ctx, grid: grid, sweep: sweep, age: age)
                        }
                    }
                }
            }
            Canvas { ctx, _ in
                ctx.clip(to: shell)
                for (i, frame) in c.tiles.enumerated() {
                    plate(in: &ctx, frame: frame, hot: c.hoveredIndex == i,
                          down: c.pressedIndex == i, small: false)
                }
                if let f = c.pinButton {
                    plate(in: &ctx, frame: f, hot: c.hoveredControl == .pin, down: c.pressedControl == .pin, small: true)
                }
                if let f = c.settingsButton {
                    plate(in: &ctx, frame: f, hot: c.hoveredControl == .settings, down: c.pressedControl == .settings, small: true)
                }
                if let f = c.addButton {
                    plate(in: &ctx, frame: f, hot: c.hoveredControl == .add, down: c.pressedControl == .add, small: true)
                }
                ctx.stroke(shell, with: .color(Ice.blue.opacity(0.09)), lineWidth: 8)
                ctx.stroke(shell, with: .color(Ice.blue.opacity(0.18)), lineWidth: 4)
            }
            Canvas { ctx, _ in
                let glow = Gradient(colors: [Ice.core, Ice.blue.opacity(0.78), Ice.tint, Ice.blue.opacity(0.78), Ice.core])
                ctx.stroke(shell, with: .linearGradient(glow, startPoint: .zero, endPoint: grid.endPoint), lineWidth: 1)
            }
        }
        .onChange(of: c.hoveredIndex) { _, _ in
            if let hovered, !reduced {
                start = Date()
                touch = hovered
            }
        }
        .task(id: start) {
            guard touch != nil else { return }
            try? await Task.sleep(for: .seconds(ShieldMotion.lifetime))
            if !Task.isCancelled { touch = nil }
        }
    }

    private func drawLight(in ctx: inout GraphicsContext, grid: ShieldGrid, sweep: CGFloat?, age: Double) {
        let width = ShieldMotion.sweepWidth(grid.length)
        let reach = ShieldMotion.range(depth: grid.depth, tile: touch)
        var bands = Array(repeating: Path(), count: 16)
        for cell in grid.cells {
            let p = cell.center
            var power = 0.0
            if let sweep {
                let skew = (grid.side ? p.x : p.y) - grid.depth/2
                power = 0.34 * ShieldMotion.band((grid.axis(p) + skew*0.36 - sweep)/width)
            }
            if let touch {
                let distance = hypot(p.x-touch.midX, p.y-touch.midY)
                power = max(power, ShieldMotion.ripple(age: age, distance: distance, reach: reach))
            }
            let level = Int((power * 15).rounded())
            if level > 0 { bands[level].addPath(cell.outline) }
        }
        for i in 1..<bands.count where !bands[i].isEmpty {
            let light = Double(i)/15
            ctx.fill(bands[i], with: .color(Ice.blue.opacity(0.46*light)))
            ctx.stroke(bands[i], with: .color(Ice.core.opacity(0.88*light)), lineWidth: 0.95)
        }
    }

    private func plate(in ctx: inout GraphicsContext, frame: CGRect, hot: Bool, down: Bool, small: Bool) {
        let inset = small ? 0.1 : 0.85
        let path = shieldPath(frame.insetBy(dx: inset, dy: inset), cut: small ? 3 : 6)
        if hot || down {
            ctx.stroke(path, with: .color(Ice.blue.opacity(0.22)), lineWidth: 4)
        }
        ctx.fill(path, with: .color(Ice.plate))
        if hot || down {
            let light = Gradient(colors: [Ice.core, Ice.blue, Ice.tint, Ice.blue, Ice.core])
            ctx.stroke(path, with: .linearGradient(light, startPoint: frame.origin,
                       endPoint: CGPoint(x: frame.maxX, y: frame.maxY)), lineWidth: down ? 1.75 : 1.05)
        } else {
            ctx.stroke(path, with: .color(Ice.tint.opacity(small ? 0.35 : 0.20)), lineWidth: 0.65)
        }
    }
}
