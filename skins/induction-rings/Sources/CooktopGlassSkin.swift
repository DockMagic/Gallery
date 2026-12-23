import DockMagicKit
import SwiftUI

struct CooktopGlassSkin: DockSkin {
    let id = "cooktop-glass"
    let name = "Cooktop Glass"

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white.opacity(0.86), separator: .white.opacity(0.53))
    }

    func background(_ c: SkinContext) -> some View { CooktopBar(c: c) }
}

extension Color {
    static func steel(_ light: Double, _ alpha: Double = 1) -> Color {
        Color(red: light * 0.94, green: light * 0.975, blue: light, opacity: alpha)
    }
}

struct CooktopBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let side = c.edge != .bottom
        let plate = Ceramic(size: c.size, side: side)
        let occupied = c.occupied + [c.separator].compactMap { $0 }
        let zones = c.tiles.indices.map { i in
            Zone(tile: c.tiles[i], side: side, limits: plate.limits(for: i, in: c.tiles, occupied: occupied))
        }
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                plate.draw(&g, zones)
                if let r = c.addButton {
                    plate.seat(&g, r, c.hoveredControl == .add, c.pressedControl == .add)
                }
                if let r = c.settingsButton {
                    plate.seat(&g, r, c.hoveredControl == .settings, c.pressedControl == .settings)
                }
                if let r = c.pinButton {
                    plate.seat(&g, r, c.hoveredControl == .pin, c.pressedControl == .pin)
                }
            }
            if c.dockVisible || c.isPreview {
                ForEach(zones.indices, id: \.self) { i in
                    Burner(zone: zones[i], active: c.hoveredIndex == i || c.pressedIndex == i,
                           pressed: c.pressedIndex == i, preview: c.isPreview, still: reduceMotion)
                }
            }
        }.frame(width: c.size.width, height: c.size.height)
    }
}

struct Ceramic {
    let size: CGSize
    let side: Bool
    var bounds: CGRect { CGRect(origin: .zero, size: size) }
    var width: CGFloat { side ? size.width : size.height }
    var rim: CGFloat { min(side ? 3.05 : 2.64, width * 0.059) }
    var radius: CGFloat { min(16, width * 0.21) }

    // Reserve the steel rim and share the glass between neighbouring tiles.
    func limits(for i: Int, in tiles: [CGRect], occupied: [CGRect]) -> CGRect {
        let r = tiles[i]
        var area = bounds.insetBy(dx: rim + 0.54, dy: rim + 0.54)
        for other in occupied where other != r {
            if side {
                // Lend the shallow row part of the gap next to a taller row.
                let extra: CGFloat = (r.height < 60 ? 2.6 : 0) - (other.height < 60 ? 2.6 : 0)
                if other.maxY <= r.minY {
                    let lo = (other.maxY + r.minY) / 2 - extra
                    area = area.intersection(CGRect(x: 0, y: lo, width: size.width, height: size.height))
                } else if other.minY >= r.maxY {
                    area.size.height = min(area.height, (r.maxY + other.minY) / 2 + extra - area.minY)
                }
            } else {
                if other.maxX <= r.minX {
                    let lo = (other.maxX + r.minX) / 2
                    area = area.intersection(CGRect(x: lo, y: 0, width: size.width, height: size.height))
                } else if other.minX >= r.maxX {
                    area.size.width = min(area.width, (r.maxX + other.minX) / 2 - area.minX)
                }
            }
        }
        return area
    }

    func draw(_ g: inout GraphicsContext, _ zones: [Zone]) {
        func shell(_ d: CGFloat) -> Path {
            Path(roundedRect: bounds.insetBy(dx: d, dy: d), cornerRadius: max(0, radius - d))
        }
        let end = CGPoint(x: size.width, y: size.height)
        let across = CGPoint(x: side ? size.width : 0, y: side ? 0 : size.height)
        let silver: [Double] = [0.25, 0.92, 0.54, 0.33, 0.79, 0.98, 0.56, 0.27, 0.54, 0.82, 0.43, 0.26, 0.68, 0.95, 0.38]
        let stops: [CGFloat] = [0, 0.022, 0.061, 0.13, 0.205, 0.228, 0.285, 0.45, 0.49, 0.58, 0.67, 0.815, 0.92, 0.98, 1]
        let steel = Gradient(stops: zip(silver, stops).map { .init(color: .steel($0), location: $1) })
        g.fill(shell(0), with: .color(.steel(0.12)))
        g.fill(shell(0.42), with: .linearGradient(steel, startPoint: .zero, endPoint: end))
        g.fill(shell(0.45), with: .linearGradient(Gradient(colors: [.white.opacity(0.46), .clear, .black.opacity(0.49)]), startPoint: .zero, endPoint: across))
        // The brush follows the rolled edge around both ends.
        for k in 0..<Int(rim * 3) {
            let d = 0.64 + CGFloat(k) * 0.31
            g.stroke(shell(d), with: .color(k % 2 == 0 ? .white.opacity(0.32) : .black.opacity(0.44)), lineWidth: 0.33)
        }
        g.stroke(shell(rim - 0.9), with: .color(.white.opacity(0.57)), lineWidth: 0.6)
        g.stroke(shell(rim - 0.29), with: .color(.black.opacity(0.89)), lineWidth: 0.85)
        g.fill(shell(rim), with: .linearGradient(Gradient(colors: [.steel(0.095), .steel(0.028), .steel(0.012), .steel(0.032)]), startPoint: .zero, endPoint: across))
        // Registration cuts meet the inner lip. The same reflection then
        // crosses both the ceramic and the screen-printed enamel.
        var glass = g
        glass.clip(to: shell(rim))
        for zone in zones {
            zone.registration(&glass, inset: rim, bar: bounds)
            zone.draw(&glass)
        }
        var openings = Path()
        for z in zones { openings.addPath(z.face) }
        glass.clip(to: openings, options: .inverse)
        let normal = CGPoint(x: side ? 0.62 : 1, y: side ? 1 : 0.62)
        let span = (end.x * normal.x + end.y * normal.y) / (normal.x * normal.x + normal.y * normal.y)
        let ref = CGPoint(x: span * normal.x, y: span * normal.y)
        let light: [(CGFloat, Double)] = [(0, 0.02), (0.09, 0.14), (0.092, 0.035), (0.12, 0.08), (0.142, 0), (0.31, 0), (0.39, 0.125), (0.391, 0.015), (0.407, 0.058), (0.419, 0), (0.68, 0.01), (0.74, 0.09), (0.785, 0.14), (0.786, 0.02), (0.9, 0), (1, 0.12)]
        let reflection = Gradient(stops: light.map { .init(color: .steel(0.94, $1 * 1.42), location: $0) })
        glass.fill(shell(rim), with: .linearGradient(reflection, startPoint: .zero, endPoint: ref))
        glass.stroke(shell(rim + 0.65), with: .linearGradient(Gradient(colors: [.white.opacity(0.37), .clear, .white.opacity(0.16)]), startPoint: .zero, endPoint: across), lineWidth: 1.1)
    }

    func seat(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ press: Bool) {
        let d = min(r.width, r.height, 2 * (min(r.midX, size.width - r.midX, r.midY, size.height - r.midY) - rim - 0.6))
        guard d > 4 else { return }
        let box = CGRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d)
        let a = CGPoint(x: r.midX, y: box.minY), b = CGPoint(x: r.midX, y: box.maxY)
        let lip = Gradient(colors: [Color.black, .steel(0.29), .steel(0.62)])
        g.fill(Path(ellipseIn: box), with: .linearGradient(lip, startPoint: a, endPoint: b))
        let inset = Path(ellipseIn: box.insetBy(dx: 1.35, dy: 1.35))
        g.fill(inset, with: .linearGradient(Gradient(colors: [.steel(0.24), .steel(0.07), .black]), startPoint: a, endPoint: b))
        if hover || press {
            g.stroke(inset, with: .color(.red.opacity(0.32)), lineWidth: 3.6)
            g.stroke(inset, with: .color(Color(red: 1, green: press ? 0.35: 0.08, blue: 0.06)), lineWidth: press ? 2.2: 1.3)
        }
    }
}
