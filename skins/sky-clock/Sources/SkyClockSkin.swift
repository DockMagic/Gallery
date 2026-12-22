import DockMagicKit
import SwiftUI

struct SkyClockSkin: DockSkin {
    let id = "sky-clock"
    let name = "Sky Clock"

    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.045), text: .white,
                   secondaryText: SkyTint(0xf0f6ff).color, separator: .white.opacity(0.88))
    }

    func background(_ c: SkinContext) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            SkyScene(c: c, sky: Daylight(hour: Daylight.hour(tick.date)))
        }
    }
}

private struct SkyScene: View {
    let c: SkinContext
    let sky: Daylight
    let ink = SkyTint(0x060e2b).color

    var body: some View {
        Canvas { g, size in
            let field = SkyField(size: size, side: c.edge != .bottom, right: c.edge == .right, tiles: c.tiles)
            guard field.breadth > 0 else { return }
            let bounds = CGRect(origin: .zero, size: size)
            let palette = sky.colors.map(\.color)
            let horizon = field.side ? max(field.breadth, field.end - field.hills * 0.6) : size.height * 0.78
            g.fill(Path(bounds), with: .linearGradient(Gradient(colors: Array(palette.prefix(3))),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))

            let night = NightSky(field, tiles: c.tiles, controls: controls)
            let transit = sky.transit(moon: true)
            let moon = transit.opacity > 0 ? night.moon(transit.progress) : nil
            if sky.stars > 0 {
                for (i, star) in night.stars(near: moon).enumerated() {
                    let shimmer = 0.82 + 0.15 * cos(sky.hour * 6 * .pi + Double(i) * 2.4)
                    spark(&g, star.center, star.radius, SkyTint(0xffefc3).color, sky.stars * shimmer)
                }
            }
            if field.hills > 0 { drawHills(&g, field, palette) }
            if let moon {
                var layer = g
                protectControls(&layer)
                layer.opacity = transit.opacity * night.visibility(of: moon)
                drawOrb(&layer, moon.center, moon.radius, true)
            }
            // Keep the spill below other tiles and away from the resize handle.
            if let divider = c.separator {
                g.fill(Path(roundedRect: divider.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 2),
                       with: .color(ink.opacity(0.48)))
            }
            if let target = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(target) {
                aura(&g, c.tiles[target])
            }
            for (i, tile) in c.tiles.enumerated() {
                plate(&g, tile, c.hoveredIndex == i, c.pressedIndex == i, false)
            }
            let sun = sky.transit(moon: false)
            if field.radius >= 3.8, sun.opacity > 0 {
                var layer = g
                protectControls(&layer)
                layer.opacity = sun.opacity
                drawOrb(&layer, field.position(sun.progress), field.radius, false)
            }

            if let pin = c.pinButton {
                plate(&g, pin, c.hoveredControl == .pin, c.pressedControl == .pin, true)
            }
            if let add = c.addButton {
                plate(&g, add, c.hoveredControl == .add, c.pressedControl == .add, true)
            }
            if let gear = c.settingsButton {
                plate(&g, gear, c.hoveredControl == .settings, c.pressedControl == .settings, true)
            }
        }
    }

    func pool(_ g: inout GraphicsContext, _ center: CGPoint, _ width: CGFloat,
              _ height: CGFloat, _ color: Color, _ strength: Double) {
        var layer = g
        layer.translateBy(x: center.x, y: center.y)
        layer.scaleBy(x: width, y: height)
        layer.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                   with: .radialGradient(Gradient(colors: [color.opacity(strength),
                       color.opacity(strength * 0.42), color.opacity(0)]),
                       center: .zero, startRadius: 0, endRadius: 1))
    }

    var controls: [CGRect] {
        [c.pinButton, c.addButton, c.settingsButton, c.separator].compactMap { $0 }
    }

    func protectControls(_ layer: inout GraphicsContext, except target: CGRect? = nil) {
        for frame in controls {
            if frame != target {
                layer.clip(to: Path(frame), options: .inverse)
            }
        }
    }

    func aura(_ context: inout GraphicsContext, _ rect: CGRect) {
        var g = context
        protectControls(&g, except: rect)
        for tile in c.tiles where tile != rect {
            g.clip(to: Path(tile), options: .inverse)
        }
        let center = CGPoint(x: rect.midX, y: rect.midY + 0.13 * rect.height)
        pool(&g, center, rect.width * 0.86, rect.height * 0.96, SkyTint(0xffaf51).color, 0.78)
        pool(&g, CGPoint(x: rect.midX, y: rect.maxY), rect.width * 0.58,
             rect.height * 0.33, SkyTint(0xffedb5).color, 0.91)
    }

    func plate(_ g: inout GraphicsContext, _ rect: CGRect, _ hover: Bool, _ press: Bool, _ control: Bool) {
        let unit = min(rect.width, rect.height)
        let shape = Path(roundedRect: rect, cornerRadius: unit * (control ? 0.33 : 0.21),
                         style: .continuous)
        let amber = SkyTint(0xffb963).color
        let pearl = SkyTint(0xffefbc).color
        let active = hover || press
        if active && control { aura(&g, rect) }
        let shade = max(control ? 0.61 : 0, sky.shade, active ? 0.61 : 0)
        g.fill(shape, with: .color(ink.opacity(shade)))
        if active {
            var light = g
            light.clip(to: shape)
            let foot = CGPoint(x: rect.midX, y: rect.maxY)
            pool(&light, foot, rect.width * 0.68, rect.height, amber, press ? 0.28 : 0.21)
            pool(&light, foot, rect.width * 0.48, min(10, unit * 0.26), pearl, press ? 0.83 : 0.65)
            g.stroke(shape, with: .linearGradient(Gradient(colors: [pearl.opacity(0.5), amber, pearl]),
                    startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: foot),
                    lineWidth: control ? 1 : 1.5)
        } else {
            g.stroke(shape, with: .color(.white.opacity(0.16)), lineWidth: 0.7)
        }
    }

    func drawHills(_ g: inout GraphicsContext, _ f: SkyField, _ colors: [Color]) {
        let w = f.size.width, h = f.size.height, b = f.breadth
        let depth = f.hills
        let period = f.side ? b * 1.65 : b * 4.3
        for i in 0..<3 {
            let level = CGFloat(i)
            let base = (f.side ? f.end : h) - depth * (0.82 - level * 0.28)
            let phase = [0.45, 3.4, 5.2][i]
            func ridge(_ x: CGFloat) -> CGFloat {
                let a = x * 2 * .pi / period
                let waves = sin(a * (1 + level * 0.16) + phase) * 0.15
                    + cos(a * 0.52 - phase) * 0.09 + sin(a * 1.9 + phase) * 0.04
                return base + depth * waves * (1 - level * 0.17) * (f.side ? 0.55 : 1)
            }
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: ridge(0)))
            let count = max(16, Int(ceil(36 * w / period)))
            for step in 1...count {
                let x = w * CGFloat(step) / CGFloat(count)
                hill.addLine(to: CGPoint(x: x, y: ridge(x)))
            }
            hill.addLine(to: CGPoint(x: w, y: h + 2))
            hill.addLine(to: CGPoint(x: 0, y: h + 2))
            hill.closeSubpath()
            g.stroke(hill, with: .color(colors[2].opacity(0.48)), lineWidth: 1.5)
            g.fill(hill, with: .linearGradient(Gradient(colors: [colors[i+3], colors[min(5,i+4)]]),
                       startPoint: CGPoint(x: 0, y: base - depth * 0.12),
                       endPoint: CGPoint(x: 0, y: base + depth * 0.62)))
        }
    }

    func drawOrb(_ g: inout GraphicsContext, _ point: CGPoint, _ r: CGFloat, _ moon: Bool) {
        let light = SkyTint(moon ? 0xfff4ce : 0xffcb4f).color
        pool(&g, point, 4*r, 3*r, light, moon ? 0.22 : 0.16)
        pool(&g, point, 1.85*r, 1.85*r, moon ? light : ink, moon ? 0.38 : 0.67)
        g.translateBy(x: point.x, y: point.y)
        g.scaleBy(x: r, y: r)
        let d = moon ? 1.0 : 0.76
        let disc = CGRect(x: -d, y: -d, width: 2*d, height: 2*d)
        var body = Path(ellipseIn: disc)
        if moon {
            g.clip(to: body)
            body.addEllipse(in: disc.insetBy(dx: 0.11, dy: 0.11).offsetBy(dx: 0.44, dy: -0.38))
        } else {
            var rays = Path()
            let count = r < 6 ? 6 : 10
            for i in 0..<count {
                let a = CGFloat(i) * 2 * .pi / CGFloat(count)
                rays.move(to: CGPoint(x: 0.96 * cos(a), y: 0.96 * sin(a)))
                rays.addLine(to: CGPoint(x: 1.17 * cos(a), y: 1.17 * sin(a)))
            }
            g.stroke(rays, with: .color(light.opacity(0.46)), style: StrokeStyle(lineWidth: 0.15, lineCap: .round))
        }
        let top = SkyTint(moon ? 0xfff5ca : 0xa66e09).color
        let bottom = SkyTint(moon ? 0xf7fbff : 0x9b4507).color
        g.fill(body, with: .linearGradient(Gradient(colors: [top, bottom]),
                     startPoint: CGPoint(x: 0, y: -1), endPoint: CGPoint(x: 0, y: 1)),
               style: FillStyle(eoFill: true))
    }

    func spark(_ g: inout GraphicsContext, _ center: CGPoint, _ r: CGFloat, _ tint: Color, _ alpha: Double) {
        var star = Path()
        for j in 0..<8 {
            let a = CGFloat(j) * .pi / 4
            let d = j.isMultiple(of: 2) ? r : r * 0.34
            let p = CGPoint(x: center.x + d * cos(a) * 0.81, y: center.y + d * sin(a))
            if j == 0 { star.move(to: p) } else { star.addLine(to: p) }
        }
        star.closeSubpath()
        g.fill(star, with: .color(tint.opacity(sky.stars * alpha)))
    }
}
