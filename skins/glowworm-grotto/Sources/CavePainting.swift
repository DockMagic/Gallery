import SwiftUI

private let aqua = Color(red: 0.22, green: 0.98, blue: 0.91)
private let blue = Color(red: 0.07, green: 0.57, blue: 0.82)
private let ice = Color(red: 0.84, green: 1, blue: 0.98)
private let ink = Color(red: 0.008, green: 0.024, blue: 0.044)

private extension GraphicsContext {
    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)), with: .color(color))
    }

    func glow(_ x: Double, _ y: Double, _ radius: Double, _ color: Color, _ alpha: Double) {
        let center = CGPoint(x: x, y: y)
        let field = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
        fill(Path(field), with: .radialGradient(Gradient(colors: [
            color.opacity(alpha), color.opacity(alpha * 0.26), color.opacity(0)
        ]), center: center, startRadius: 0, endRadius: radius))
    }

    func line(_ x: Double, _ y: Double, _ dx: Double, _ dy: Double, _ width: Double, _ color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: x + dx, y: y + dy))
        stroke(p, with: .color(color), lineWidth: width)
    }
}

extension Cavern {
    // The stone, silk, light spill and still water only change with the layout or hover.
    func paint(_ g: inout GraphicsContext) {
        let bar = CGRect(x: 0, y: 0, width: w, height: h)
        g.fill(Path(bar), with: .linearGradient(Gradient(colors: [
            Color(red: 0.025, green: 0.105, blue: 0.15), ink,
            Color(red: 0.009, green: 0.044, blue: 0.078),
            Color(red: 0.014, green: 0.14, blue: 0.18)
        ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        if side {
            wall(g, from: 0, direction: 1, seed: 941)
            wall(g, from: w, direction: -1, seed: 167)
        }
        for (i, y) in shelves.enumerated() {
            ceiling(&g, y, i)
        }
        if let tile = hover {
            let outline = Path(roundedRect: tile.insetBy(dx: 0.5, dy: 0.5), cornerRadius: min(10, tile.height * 0.22))
            g.stroke(outline, with: .color(aqua.opacity(0.59)), lineWidth: 0.85)
        }
        for s in silk {
            let energy = (s.exposed ? 0.68 : 0.29) + s.near * 0.29
            g.glow(s.x, s.tip, s.radius * 6.6, s.color, energy * 0.48)
            g.line(s.x, s.root, 0, s.tip - s.root, 0.52 * scale, s.color.opacity(energy * 0.76))
            if s.tip - s.root > 8 * scale {
                for f in [0.35, 0.78] {
                    g.oval(s.x, s.root + (s.tip - s.root) * f, 0.41 * scale, 0.53 * scale, ice.opacity(energy * 0.74))
                }
            }
        }
        // Keep the texture and wet highlights quiet underneath every occupied frame.
        for r in occupied {
            g.fill(Path(roundedRect: r, cornerRadius: 6), with: .color(ink.opacity(0.46)))
        }
        pool(&g)
    }

    private func wall(_ g: GraphicsContext, from edge: Double, direction: Double, seed: UInt64) {
        var rng = RockSeed(value: seed)
        var y = 0.0
        while y < water {
            let length = (18 + rng.next() * 34) * scale
            let width = direction * (3 + rng.next() * 7) * scale
            let p = CGPoint(x: edge + width, y: y + length * rng.next() * 0.6)
            let q = CGPoint(x: edge + width * 0.37, y: y + length * 0.74)
            var slab = Path()
            slab.move(to: CGPoint(x: edge, y: y))
            slab.addLine(to: p)
            slab.addLine(to: q)
            slab.addLine(to: CGPoint(x: edge, y: min(water, y + length)))
            slab.closeSubpath()
            g.fill(slab, with: .linearGradient(Gradient(colors: [ink, blue.opacity(0.22)]),
                                                  startPoint: CGPoint(x: edge, y: p.y), endPoint: p))
            g.line(q.x, q.y, (p.x - q.x) * 0.6, (p.y - q.y) * 0.6, 0.56, aqua.opacity(0.22))
            y += length * 0.67
        }
    }

    private func ceiling(_ g: inout GraphicsContext, _ y: Double, _ index: Int) {
        var seed = RockSeed(value: UInt64(118 + index * 169))
        for layer in 0...1 {
            var x = -8 * scale
            while x < w {
                let span = (6 + 18 * seed.next()) * scale
                let t = x + span * (0.21 + 0.57 * seed.next())
                let length = 4 + 5 * seed.next() + pow(seed.next(), 3) * 15
                let d = length * scale * (layer == 0 ? 1 : 0.67)
                let a = CGPoint(x: x, y: y)
                let b = CGPoint(x: x + span, y: y)
                let tip = CGPoint(x: t, y: y + d)
                let shoulder = CGPoint(x: t - 0.12 * span, y: y + d * 0.44)
                var rock = Path()
                rock.move(to: a)
                rock.addLine(to: CGPoint(x: x + span * 0.12, y: y + d * 0.26))
                rock.addLine(to: shoulder)
                rock.addLine(to: tip)
                rock.addLine(to: CGPoint(x: t + 0.08 * span, y: y + 0.58 * d))
                rock.addLine(to: CGPoint(x: t + 0.22 * span, y: y + 0.32 * d))
                rock.addLine(to: b)
                rock.closeSubpath()
                let face = layer == 0 ? Color(red: 0.10, green: 0.29, blue: 0.35) : ink
                g.fill(rock, with: .linearGradient(Gradient(colors: [.black, face]), startPoint: a, endPoint: tip))
                var ridge = Path()
                ridge.move(to: shoulder)
                ridge.addLine(to: CGPoint(x: t - span * 0.04, y: y + 0.29 * d))
                ridge.addLine(to: tip)
                g.fill(ridge, with: .color(blue.opacity(0.15 + 0.38 * seed.next())))
                g.line(t, y + d, 0.08 * span, -0.42 * d, 0.7, blue.opacity(0.3))
                g.line(t, y + d, -0.035 * span, -0.24 * d, 0.52, aqua.opacity(0.16 + 0.41 * seed.next()))
                x += 0.74 * span
            }
        }
    }

    private func pool(_ g: inout GraphicsContext) {
        let unit = (h - water) / 3.5
        let bed = CGRect(x: 0, y: water, width: w, height: h - water)
        g.fill(Path(bed), with: .linearGradient(Gradient(colors: [
            Color(red: 0.025, green: 0.26, blue: 0.31), ink
        ]), startPoint: CGPoint(x: 0, y: water), endPoint: CGPoint(x: 0, y: h)))
        g.line(0, water, w, 0, 0.56, aqua.opacity(0.51))
        var seed = RockSeed(value: 971)
        for s in silk where reflects(s) {
            let x = s.x
            let k = side ? 0.54 : 0.65 + s.near * 0.35
            g.oval(x, water + 0.8 * unit, 6 * scale, 1.35 * unit, s.color.opacity(0.16 * k))
            for n in 0..<3 {
                let offset = (seed.next() - 0.5) * 1.7
                let width = (0.46 + seed.next() * 3.4) * scale
                let depth = (0.42 + 1.15 * Double(n)) * unit
                g.oval(x + offset, water + depth, width, 0.38 * unit, s.color.opacity(k * (0.22 + seed.next() * 0.50)))
            }
        }
    }

    func illuminate(_ g: inout GraphicsContext, at t: Double) {
        for s in silk {
            let light = s.light(t)
            let gain = light * (s.exposed ? 1 : 0.26 + 0.09 * s.near)
            let r = s.radius * (0.73 + 0.5 * light)
            g.oval(s.x, s.tip, r, r * 1.16, s.color.opacity(gain))
            if s.exposed || s.near > 0 {
                g.oval(s.x, s.tip, r * 0.62, r * 0.7, ice.opacity(gain))
                g.glow(s.x, s.tip, r * 3.3, s.color, gain * 0.39)
            }
            if reflects(s) {
                g.oval(s.x, water + (h - water) * 0.3, 1.56 * r, 0.49 * scale, ice.opacity(light * (side ? 0.39 : 0.67)))
            }
        }
    }

    func ripple(_ g: inout GraphicsContext, _ drop: Drop, age: Double) {
        guard let stage = drop.stage(age) else { return }
        let x = drop.start.x
        switch stage {
        case .fall(let y):
            g.glow(x, y, 5 * scale, aqua, 0.66)
            g.oval(x, y, 1.16 * scale, 1.9 * scale, aqua)
            g.oval(x, y + 0.4 * scale, 0.75 * scale, 1.05 * scale, ice)
        case .ring(let u):
            let radius = min(w * 0.45, (1 + 11 * (1 - (1 - u) * (1 - u))) * scale)
            let ry = min(radius * 0.19, (h - water) * 0.51)
            let y = water + (h - water) * 0.4
            // A ripple at the wall spreads into the open water.
            let center = min(w - radius - 0.5, max(radius + 0.5, x))
            let ring = CGRect(x: center - radius, y: y - ry, width: radius * 2, height: ry * 2)
            g.oval(center, y, radius, ry, ink.opacity(0.68 * (1 - u)))
            g.stroke(Path(ellipseIn: ring), with: .color(ice.opacity(1 - u)), lineWidth: 1.05 * scale)
        }
    }
}
