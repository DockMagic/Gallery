import DockMagicKit
import SwiftUI

extension Garden {
    func paint(_ g: inout GraphicsContext, context c: SkinContext) {
        let bounds = CGRect(origin: .zero, size: c.size)
        let r = min(14, width / 4)
        let frame = Path(roundedRect: bounds, cornerRadius: r)
        g.clip(to: frame)
        g.fill(frame, with: .linearGradient(
            Gradient(colors: [Color(rgb: 0x74CBB4), Color(rgb: 0xD6F7DA), Glass.ivory,
                              Color(rgb: 0xD9F4DA), Color(rgb: 0x77CAB4)]),
            startPoint: .zero, endPoint: side ? .init(x: width, y: 0) : .init(x: 0, y: width)))
        windows(&g)
        foliage(&g, tile: c.tiles.count == 1 ? c.tiles.first : nil)
        for (i, tile) in c.tiles.enumerated() {
            pane(&g, tile, active: c.hoveredIndex == i || c.pressedIndex == i,
                 pressed: c.pressedIndex == i)
        }
        for (rect, control) in [(c.addButton, SkinControl.add), (c.settingsButton, .settings), (c.pinButton, .pin)] {
            if let rect {
                pane(&g, rect, active: c.hoveredControl == control || c.pressedControl == control,
                     pressed: c.pressedControl == control, button: true)
            }
        }
        g.stroke(frame, with: .color(Glass.teal.opacity(0.65)), lineWidth: 2)
        for inset in [2.0, 4.9] {
            let rail = Path(roundedRect: bounds.insetBy(dx: inset, dy: inset), cornerRadius: r - inset)
            g.stroke(rail, with: .color(.white.opacity(inset == 2 ? 1 : 0.78)),
                     lineWidth: inset == 2 ? 2.1 : 1.1)
        }
    }

    // A continuous run of fanlights, including the narrow end with the controls.
    private func windows(_ g: inout GraphicsContext) {
        guard width > 0 else { return }
        let count = max(1, Int((length / (width * 1.4)).rounded()))
        let pitch = length / Double(count)
        var lines = Path()
        for i in 0..<count {
            let a = Double(i) * pitch
            let b = a + pitch
            let m = a + pitch * 0.5
            if side {
                lines.move(to: .init(x: 4, y: b))
                lines.addLine(to: .init(x: 4, y: m))
                lines.addCurve(to: .init(x: width - 4, y: m),
                               control1: .init(x: 4, y: a - pitch * 0.13),
                               control2: .init(x: width - 4, y: a - pitch * 0.13))
                lines.addLine(to: .init(x: width - 4, y: b))
                for x in [0.19, 0.5, 0.81] {
                    lines.move(to: .init(x: width / 2, y: m))
                    lines.addLine(to: .init(x: width * x, y: a + (x == 0.5 ? 4 : pitch * 0.16)))
                }
                lines.move(to: .init(x: 0, y: m))
                lines.addLine(to: .init(x: width, y: m))
            } else {
                let h = width * 0.72
                lines.move(to: .init(x: a, y: width))
                lines.addLine(to: .init(x: a, y: h))
                lines.addCurve(to: .init(x: b, y: h), control1: .init(x: a, y: -width * 0.17),
                               control2: .init(x: b, y: -width * 0.17))
                lines.addLine(to: .init(x: b, y: width))
                for x in [0.15, 0.5, 0.85] {
                    lines.move(to: .init(x: m, y: h))
                    lines.addLine(to: .init(x: a + pitch * x, y: x == 0.5 ? 4 : width * 0.25))
                }
                lines.move(to: .init(x: a, y: h))
                lines.addLine(to: .init(x: b, y: h))
            }
        }
        g.stroke(lines, with: .color(Glass.teal.opacity(0.14)), lineWidth: 4.2 * unit)
        g.stroke(lines, with: .color(.white.opacity(0.95)), lineWidth: 2.6 * unit)
    }

    private func pane(_ g: inout GraphicsContext, _ tile: CGRect, active: Bool,
                      pressed: Bool, button: Bool = false) {
        let radius = min(15 * unit, min(tile.width, tile.height) * (button ? 0.49 : 0.24))
        let shape = Path(roundedRect: tile, cornerRadius: radius)
        if !active {
            g.fill(shape, with: .color(Glass.ivory.opacity(button ? 0.57 : 0.14)))
            g.stroke(shape, with: .color(.white.opacity(0.84)), lineWidth: 1.4)
            return
        }
        // The active pane has a brass inner fillet and a lobed botanical border.
        let t = button ? 0.7 : min(1, unit + 0.18)
        g.fill(shape, with: .linearGradient(
            Gradient(colors: [Color(rgb: pressed ? 0xF9C162 : 0xFFDC80).opacity(0.85),
                              Glass.ivory.opacity(0.36), Color(rgb: 0xFFDF91).opacity(0.78)]), startPoint: tile.origin,
            endPoint: .init(x: tile.midX, y: tile.maxY)))
        g.stroke(shape, with: .color(.white), lineWidth: 6 * t)
        g.stroke(shape, with: .color(Glass.teal), lineWidth: 3.8 * t)
        let inside = tile.insetBy(dx: 3.3 * t, dy: 3.3 * t)
        g.stroke(Path(roundedRect: inside, cornerRadius: max(1, radius - 3 * t)),
                 with: .color(Color(rgb: 0xBF7730)), lineWidth: 1.35 * t)
        if !button {
            for sign in [-1.0, 1.0] {
                var edge = g
                edge.translateBy(x: tile.midX, y: sign < 0 ? tile.minY : tile.maxY)
                edge.scaleBy(x: unit, y: -sign * unit)
                for direction in [-1.0, 1.0] {
                    var bud = edge
                    bud.scaleBy(x: direction, y: 1)
                    leaf(&bud, x: 1, y: 0, angle: 0.12, size: 0.82, tint: Glass.teal)
                }
                edge.fill(Path(ellipseIn: CGRect(x: -3.2, y: -2, width: 6.4, height: 6.4)),
                          with: .color(Glass.teal))
                edge.fill(Path(ellipseIn: CGRect(x: -1.7, y: -0.5, width: 3.4, height: 3.4)),
                          with: .color(Glass.ivory))
            }
        }
    }

    private func leaf(_ parent: inout GraphicsContext, x: Double, y: Double,
                      angle: Double, size: Double, tint: Color) {
        var g = parent
        g.translateBy(x: x, y: y)
        g.rotate(by: .radians(angle))
        g.scaleBy(x: size, y: size)
        let tip = CGPoint(x: 16, y: 0)
        var blade = Path()
        blade.move(to: .zero)
        blade.addQuadCurve(to: tip, control: .init(x: 6, y: -8))
        g.fill(blade, with: .color(tint))
        blade.addQuadCurve(to: .zero, control: .init(x: 9, y: 8))
        g.fill(blade, with: .color(tint.opacity(0.68)))
        var vein = Path()
        vein.move(to: .zero)
        vein.addLine(to: .init(x: 12, y: 0))
        g.stroke(vein, with: .color(Glass.ivory.opacity(0.86)), lineWidth: 0.94)
    }

    private func foliage(_ g: inout GraphicsContext, tile: CGRect?) {
        // Stem bases follow the sill on the bottom Dock and climb upwards on both sides.
        guard unit > 0 else { return }
        let s = unit
        let count = tile == nil ? max(1, Int(length / (88 * s))) : 1
        for i in 0..<count {
            for far in [false, true] {
                let variant = (i + (far ? 2 : 0)) % 4
                let offset = [0.40, 0.59, 0.51, 0.46][variant]
                let a: Double = tile.map { Double(side ? $0.midY : $0.midX) } ?? ((Double(i) + offset) * length / Double(count))
                let cross = far ? width - 5.4 * s : 5.4 * s
                let direction = !side && variant >= 2 ? -1.0 : 1.0
                let limit: Double = tile.map { Double(side ? $0.height : $0.width) / 64 } ?? s
                let size: Double = min(s * [1.0, 0.76, 0.94, 0.82][variant], (min(a, length - a) - 6) / 31, limit)
                guard size >= 0.35 else { continue }
                let foot = side ? CGPoint(x: cross, y: a + 27*size)
                    : CGPoint(x: a - direction * 27*size, y: cross)
                let area = side
                    ? CGRect(x: far ? width - 24*s : 0, y: a - 31*size, width: 24*s, height: 62*size)
                    : CGRect(x: a - 31*size, y: far ? width - 24*s : 0, width: 62*size, height: 24*s)
                guard !obstacles.contains(where: { $0.intersects(area) }) else { continue }
                var sprig = g
                sprig.translateBy(x: foot.x, y: foot.y)
                if side { sprig.rotate(by: .degrees(-90)) }
                sprig.scaleBy(x: direction * size, y: far ? -size : size)
                var stem = Path()
                stem.move(to: .zero)
                stem.addQuadCurve(to: .init(x: 49, y: 7), control: .init(x: 24, y: 0))
                sprig.stroke(stem, with: .color(Glass.teal.opacity(0.82)), lineWidth: 1.6)
                if variant != 1 {
                    leaf(&sprig, x: 2, y: 0, angle: 0.53, size: 1.05, tint: Color(rgb: 0x378F70))
                }
                leaf(&sprig, x: 16, y: 1, angle: variant == 2 ? 0.99 : 0.74, size: 1.14, tint: Color(rgb: 0x559D58))
                leaf(&sprig, x: 28, y: 2.7, angle: 0.53, size: 1.03, tint: Glass.teal)
                leaf(&sprig, x: 40, y: 5, angle: -0.16, size: 1, tint: Color(rgb: 0x3D9B74))
            }
        }
    }
}
