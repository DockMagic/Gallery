import DockMagicKit
import SwiftUI

struct OrbitalRelaySkin: DockSkin {
    let id = "orbital-relay"
    let name = "Orbital Relay"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: glow.opacity(0.095), pressed: Color(red: 0.22, green: 0.65, blue: 1).opacity(0.17),
                   selected: glow.opacity(0.085), text: .white,
                   secondaryText: Color(red: 0.79, green: 0.89, blue: 1),
                   separator: glow.opacity(0.32))
    }

    func background(_ c: SkinContext) -> some View {
        let layout = RelayLayout(c)
        let field = StarField(layout)
        return ZStack {
            Canvas { ctx, _ in
                ctx.concatenate(layout.toScreen)
                layout.drawSky(&ctx)
            }
            DMAnimation(c, fps: 10) { t in
                Canvas { ctx, _ in
                    ctx.concatenate(layout.toScreen)
                    field.draw(&ctx, at: t)
                    layout.drawRelays(&ctx, at: t)
                }
            }
            TimelineView(.periodic(from: .now, by: 60)) { time in
                Canvas { ctx, _ in
                    ctx.concatenate(layout.toScreen)
                    layout.drawPlanet(&ctx, daylight: RelayMotion.light(at: time.date))
                    layout.drawPlates(&ctx)
                }
            }
        }
        .clipped()
    }
}

private let glow = Color(red: 0.35, green: 0.9, blue: 1)
private let ice = Color(red: 0.78, green: 0.96, blue: 1)
private let abyss = Color(red: 0.009, green: 0.019, blue: 0.06)
private let blue = Color(red: 0.07, green: 0.39, blue: 1)

private extension GraphicsContext {
    mutating func halo(_ center: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
        guard rx > 0, ry > 0 else { return }
        var local = self
        local.translateBy(x: center.x, y: center.y)
        local.scaleBy(x: rx, y: ry)
        let disk = Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2))
        local.fill(disk, with: .radialGradient(Gradient(colors: [color, color.opacity(0.36), color.opacity(0)]),
                                              center: .zero, startRadius: 0, endRadius: 1))
    }
}

private extension RelayLayout {
    func drawSky(_ ctx: inout GraphicsContext) {
        let space = Gradient(colors: [abyss, Color(red: 0.026, green: 0.062, blue: 0.145), abyss])
        ctx.fill(Path(bounds), with: .linearGradient(space, startPoint: .zero, endPoint: CGPoint(x: 0, y: depth)))
        ctx.halo(CGPoint(x: length * 0.19, y: depth * 0.15), length * 0.31, depth, blue.opacity(0.16))
        ctx.halo(CGPoint(x: length * 0.81, y: depth * 0.65), length * 0.26, depth, Color.indigo.opacity(0.22))
        for index in 0...1 {
            var path = Path()
            let y = track(0, index)
            path.move(to: CGPoint(x: 0, y: y))
            path.addQuadCurve(to: CGPoint(x: length, y: y),
                              control: CGPoint(x: length / 2, y: 2 * track(0.5, index) - y))
            ctx.stroke(path, with: .color(ice.opacity(index == 0 ? 0.28 : 0.18)), lineWidth: 0.58)
        }
    }

    func drawPlanet(_ ctx: inout GraphicsContext, daylight day: Double) {
        guard ocean > 0 else { return }
        let sun = RelayMotion.sunColor(day)
        let focus = CGPoint(x: length * 0.64, y: horizon(0.64))
        let start = CGPoint(x: 0, y: horizon(0))
        let end = CGPoint(x: length, y: horizon(1))
        var edge = Path()
        edge.move(to: start)
        edge.addQuadCurve(to: end, control: CGPoint(x: length / 2, y: 2 * horizon(0.5) - start.y))
        var planet = edge
        planet.addLine(to: CGPoint(x: length, y: depth))
        planet.addLine(to: CGPoint(x: 0, y: depth))
        planet.closeSubpath()

        // Broad blue scattering above a finer, brighter atmospheric line.
        for (width, alpha) in [(5.6,0.09), (3.6,0.13), (2.3,0.19), (1.35,0.32), (0.72,0.49)] {
            ctx.stroke(edge, with: .color(blue.opacity(alpha)), lineWidth: ocean * width)
        }
        ctx.halo(focus, length * 0.32, depth * 0.57, glow.opacity(0.22 + day * 0.31))
        ctx.halo(focus, length * 0.17, ocean * 2.9, sun.opacity(0.2 + day * 0.65))
        let water = Gradient(colors: [Color(red: 0.016, green: 0.11, blue: 0.34),
                                      Color(red: 0.036, green: 0.29, blue: 0.6),
                                      Color(red: 0.02, green: 0.07, blue: 0.23)])
        ctx.fill(planet, with: .linearGradient(water, startPoint: start, endPoint: end))
        var surface = ctx
        surface.clip(to: planet)
        surface.halo(focus, length * 0.31, ocean * 1.4, sun.opacity(0.14 + 0.56 * day))
        // Short wisps catching the light over the water.
        for i in 0..<42 {
            let u = RelayMotion.phase(Double(i) * 0.618)
            let y = horizon(u) + ocean * (0.24 + 0.16 * Double(i % 4))
            let x = u * length
            var cloud = Path()
            cloud.move(to: CGPoint(x: x, y: y))
            cloud.addLine(to: CGPoint(x: x + length * (0.009 + 0.006 * Double(i % 5)), y: y - 0.4))
            surface.stroke(cloud, with: .color(ice.opacity(0.14 + day * 0.15)), lineWidth: 0.52)
        }
        let rim = Gradient(stops: [
            .init(color: blue, location: 0), .init(color: glow, location: 0.31),
            .init(color: ice, location: 0.57), .init(color: sun, location: 0.64),
            .init(color: ice, location: 0.69), .init(color: blue, location: 1)])
        ctx.stroke(edge, with: .linearGradient(rim, startPoint: start, endPoint: end), lineWidth: min(1.2, ocean * 0.35))
        ctx.halo(focus, min(60, length * 0.1), 2.6, sun.opacity(0.45 + 0.48 * day))
    }

    func drawPlates(_ ctx: inout GraphicsContext) {
        for frame in plates {
            let radius = min(8, min(frame.width, frame.height) * 0.23)
            let plate = Path(roundedRect: frame, cornerRadius: radius)
            let shade = Gradient(colors: [Color(red: 0.032, green: 0.076, blue: 0.145).opacity(0.865),
                                           abyss.opacity(0.855), abyss.opacity(0.82)])
            ctx.fill(plate, with: .linearGradient(shade, startPoint: CGPoint(x: 0, y: frame.minY),
                                                endPoint: CGPoint(x: 0, y: frame.maxY)))
            ctx.stroke(plate, with: .color(ice.opacity(0.09)), lineWidth: 0.65)
        }
        guard let r = focus else { return }
        let receiver = CGPoint(x: r.midX, y: r.minY)
        // Suppress passing stars under the brightest part of the beam.
        var inside = ctx
        inside.clip(to: Path(r))
        inside.halo(receiver, min(r.width * 0.45, 37), 29, abyss.opacity(0.67))
        inside.halo(receiver, min(r.width * 0.52, 46), r.height * 0.55, glow.opacity(0.10))
        var cone = Path()
        cone.move(to: receiver)
        let spread = min(15, r.width * 0.23)
        let bottom = receiver.y + min(23, r.height * 0.42)
        cone.addLine(to: CGPoint(x: receiver.x + spread, y: bottom))
        cone.addLine(to: CGPoint(x: receiver.x - spread, y: bottom))
        cone.closeSubpath()
        let light = Gradient(colors: [glow.opacity(0.145), glow.opacity(0)])
        ctx.fill(cone, with: .linearGradient(light, startPoint: receiver, endPoint: CGPoint(x: receiver.x, y: bottom)))
        var corners = Path()
        let arm = min(11, min(r.width, r.height) * 0.22)
        for dx in [-1.0, 1.0] {
            for dy in [-1.0, 1.0] {
                let x = r.midX + dx * (r.width / 2 + 0.35)
                let y = r.midY + dy * (r.height / 2 + 0.35)
                corners.move(to: CGPoint(x: x - dx * arm, y: y))
                corners.addLine(to: CGPoint(x: x - dx * 3, y: y))
                corners.addQuadCurve(to: CGPoint(x: x, y: y - dy * 3), control: CGPoint(x: x, y: y))
                corners.addLine(to: CGPoint(x: x, y: y - dy * arm))
            }
        }
        ctx.stroke(corners, with: .color(glow.opacity(0.23)), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
        ctx.stroke(corners, with: .color(glow), style: StrokeStyle(lineWidth: 1.45, lineCap: .round))
    }
}

private extension StarField {
    func draw(_ ctx: inout GraphicsContext, at time: Double) {
        let drift = offsets(time)
        let tints = [ice.opacity(0.58), Color(red: 0.58, green: 0.79, blue: 1), .white]
        // Translate the same three paths and their wrapped copies each frame.
        for k in layers.indices {
            var layer = ctx
            layer.translateBy(x: drift[k] * span, y: 0)
            layer.fill(layers[k], with: .color(tints[k]))
            layer.translateBy(x: -span, y: 0)
            layer.fill(layers[k], with: .color(tints[k]))
        }
    }
}

private extension RelayLayout {
    func drawRelays(_ ctx: inout GraphicsContext, at time: Double) {
        guard sky > 0 else { return }
        let a = satellite(0, at: time)
        let b = satellite(1, at: time)
        if let tile = focus {
            let source = nearest(a, b, to: tile)
            let target = CGPoint(x: tile.midX, y: tile.minY)
            var beam = Path()
            beam.move(to: source)
            beam.addLine(to: target)
            ctx.stroke(beam, with: .color(glow.opacity(0.21)), lineWidth: 3.5)
            ctx.stroke(beam, with: .color(glow.opacity(0.92)), lineWidth: 1.24)
            ctx.halo(target, 15, 5, glow.opacity(0.8))
            ctx.fill(Path(ellipseIn: CGRect(x: target.x - 1.75, y: target.y - 1.75, width: 3.5, height: 3.5)),
                     with: .color(ice))
            ctx.halo(source, 16, 6, glow.opacity(0.5))
        }
        for p in [a, b] {
            var local = ctx
            local.translateBy(x: p.x, y: p.y)
            let scale = min(1.28, 0.85 + sky / 14, length / 58)
            local.scaleBy(x: scale, y: min(scale, sky / 4.45))
            let wing = Color(red: 0.25, green: 0.56, blue: 1)
            local.fill(Path(CGRect(x: -6, y: -0.42, width: 12, height: 0.84)), with: .color(ice))
            for x in [-9.0, 3.0] {
                let panel = Path(CGRect(x: x, y: -1.28, width: 6, height: 2.56))
                local.fill(panel, with: .color(wing))
                local.stroke(panel, with: .color(ice), lineWidth: 0.46)
                local.fill(Path(CGRect(x: x + 2.7, y: -1.2, width: 0.6, height: 2.4)), with: .color(abyss))
            }
            local.fill(Path(roundedRect: CGRect(x: -1.85, y: -2, width: 3.7, height: 4), cornerRadius: 0.7),
                       with: .color(.white))
            local.fill(Path(CGRect(x: -1.7, y: -2, width: 3.4, height: 1.25)),
                       with: .color(Color(red: 1, green: 0.67, blue: 0.23)))
        }
    }
}
