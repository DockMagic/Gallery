import SwiftUI

extension Loom {
    // Each wave turns through a quarter circle and meets its opposite
    // halfway along the long edge. Keep the same curvature as the glass.
    func quadrant(_ r: CGRect, trailing: Bool, lower: Bool) -> Path {
        let outward = 1.15 * scale
        let curve = radius(r) + outward
        let sign: CGFloat = trailing ? -1 : 1
        let vertical: CGFloat = lower ? -1 : 1
        let x = trailing ? r.maxX + outward : r.minX - outward
        let y = lower ? r.maxY + outward : r.minY - outward
        var p = Path()
        p.move(to: pt(x, r.midY))
        p.addLine(to: pt(x, y + vertical * curve))
        p.addCurve(to: pt(x + sign * curve, y), control1: pt(x, y + vertical * curve * 0.4477),
                   control2: pt(x + sign * curve * 0.4477, y))
        p.addLine(to: pt(r.midX, y))
        return p
    }

    // Start with a pair already in flight. The first arrivals charge the
    // rim, then successive waves pass over the light stored in the lens.
    func phase(_ time: Double, pressed: Bool, lower: Bool) -> (flight: Double, charge: Double, sweep: Double) {
        let cycle = time / (pressed ? 1.25 : 1.9) + (lower ? 0.51 : 0.42)
        let arrival = max(0, cycle - 0.57)
        return (cycle - floor(cycle), min(1, arrival / 0.37), (arrival - floor(arrival)) / 0.70)
    }

    func light(in g: inout GraphicsContext, target: Target, time: Double) {
        orient(&g)
        // Only the light moves. Keep even its soft fringes off button faces.
        var mask = Path(bed)
        for b in buttons {
            mask.addRoundedRect(in: b, cornerSize: CGSize(width: b.width * 0.45, height: b.height * 0.45))
        }
        for tile in tiles {
            let r = lens(tile)
            let face = r.insetBy(dx: 1.3, dy: 1.3)
            let rad = max(0, radius(r) - 1.3)
            mask.addRoundedRect(in: face, cornerSize: CGSize(width: rad, height: rad), style: .circular)
        }
        g.clip(to: mask, style: FillStyle(eoFill: true))
        guard let i = target.active, tiles.indices.contains(i) else {
            let period = max(7, length / 49)
            let cycle = time / period
            let phase = cycle - floor(cycle)
            if phase < 0.76 {
                let rail = strand(0.38, 42, Int(cycle)%2 == 0)
                let t = 0.002 + 0.99 * (phase / 0.76)
                let dot = rail.path.trimmedPath(from: t - 0.001, to: t)
                if let pos = dot.currentPoint {
                    g.blendMode = .plusLighter
                    g.flare(pos, halo(at: pos, size: 4.2 * scale), Color.cyan, 0.72)
                    g.flare(pos, halo(at: pos, size: 2 * scale), .white, 0.97)
                }
            }
            return
        }

        let r = lens(tiles[i])
        let pressed = target.pressed

        for lower in [false, true] {
            let rail = pulseRail(lower).path
            let (t, charge, progress) = phase(time, pressed: pressed, lower: lower)
            for trailing in [false, true] {
                let ink = (trailing != pressed) ? lime : violet
                let sign: CGFloat = trailing ? -1 : 1
                let x = trailing ? r.maxX : r.minX
                let range = min(span * 1.85, trailing ? length - x : x)
                let head = x + sign * ((range + radius(r)) * min(1, t / 0.66) - range)
                let width = min(56, max(16, range * 0.56))
                let tail = head - sign * width
                let ramp = Gradient(stops: [
                    .init(color: ink.opacity(0), location: 0), .init(color: ink, location: 0.55),
                    .init(color: ink, location: 0.83), .init(color: .white, location: 0.9),
                    .init(color: ink.opacity(0), location: 1)])
                let paint = GraphicsContext.Shading.linearGradient(ramp, startPoint: pt(tail, 0), endPoint: pt(head + sign * 6, 0))
                if t < 0.77 {
                    var pulse = g
                    let strength = min(1, t * 10, (0.77 - t) * 9)
                    pulse.clip(to: Path(CGRect(x: min(tail, head) - 7, y: 0, width: width + 14, height: span)))
                    for (w, a) in [(7.2, 0.38), (4.5, 0.65), (2.3, 1.0)] {
                        pulse.opacity = a * strength
                        pulse.stroke(rail, with: paint, lineWidth: w * scale)
                    }
                }

                let q = quadrant(r, trailing: trailing, lower: lower)
                if !pressed && charge > 0 {
                    let lit = q.trimmedPath(from: 0, to: charge)
                    g.line(lit, 8 * scale, ink.opacity(0.23))
                    g.line(lit, 5.6 * scale, ink.opacity(0.44))
                    g.line(lit, 3.4 * scale, ink.opacity(0.94))
                    g.line(lit, 1.1 * scale, .white.opacity(0.85))
                }
                guard progress > 0, progress < 1.29 else { continue }
                let front = min(charge, progress)
                let back = max(0, progress - 0.42)
                let path = q.trimmedPath(from: back, to: front)
                var wave = g
                wave.opacity = min(1, progress * 8, (1.29 - progress) * 3.4)
                wave.line(path, 6.6 * scale, ink.opacity(0.38))
                wave.line(path, 3.7 * scale, ink)
                wave.blendMode = .plusLighter
                wave.line(q.trimmedPath(from: max(0, front - 0.18), to: front), 1.8 * scale, .white.opacity(0.81))
                if let pos = path.currentPoint {
                    wave.flare(pos, halo(at: pos, size: 5.6 * scale), ink, 0.83)
                    wave.flare(pos, 2.5 * scale, .white, 1)
                }
            }
        }
    }
}
