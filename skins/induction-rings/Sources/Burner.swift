import SwiftUI

struct Burner: View {
    let zone: Zone
    let active: Bool
    let pressed: Bool
    let preview: Bool
    let still: Bool
    @State private var wave = 0.0
    @State private var travel = 0.0
    @State private var power = 0.0
    @State private var cycle = 0

    var body: some View {
        if preview || still {
            HeatLayer(zone: zone, heat: active ? (preview ? 0.59 : 1) : 0,
                      pulse: 0, held: pressed)
        } else {
            HeatLayer(zone: zone, heat: travel, pulse: wave, held: pressed)
                .opacity(power)
                .onChange(of: active, initial: true) { _, on in
                    cycle += 1
                    let id = cycle
                    if on {
                        withAnimation(.linear(duration: 1)) { travel = 1 }
                        withAnimation(.easeOut(duration: 0.12)) { power = 1 }
                    } else if power > 0 {
                        // Let the glass retain the last heat without reversing the front.
                        withAnimation(.easeInOut(duration: 1.6)) {
                            power = 0
                        } completion: {
                            if cycle == id { travel = 0 }
                        }
                    }
                }
                .onChange(of: pressed) { _, down in
                    if down {
                        withAnimation(.linear(duration: 0.6)) { wave += 1 }
                    }
                }
        }
    }
}

struct HeatLayer: View, Animatable {
    let zone: Zone
    var heat: Double
    var pulse: Double
    let held: Bool
    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(heat, pulse) }
        set { heat = newValue.first; pulse = newValue.second }
    }

    static func travel(_ t: Double, outer: Bool) -> CGFloat {
        min(1, max(0, (t - (outer ? 0.3 : 0)) / 0.7))
    }

    var body: some View {
        let beat = pulse - floor(pulse)
        Canvas { g, _ in
            if heat > 0 || beat > 0 || held {
                g.translateBy(x: -zone.limits.minX, y: -zone.limits.minY)
                paint(&g, beat)
            }
        }
        .frame(width: zone.limits.width, height: zone.limits.height)
        .offset(x: zone.limits.minX, y: zone.limits.minY)
    }

    func paint(_ g: inout GraphicsContext, _ beat: Double) {
        let s = zone.scale
        let halo = zone.compact ? 0.5 : 1.0
        var mask = Path(zone.limits)
        mask.addPath(zone.protected.outline)
        g.clip(to: mask, style: FillStyle(eoFill: true))
        let red = Color(red: 1, green: 0.015, blue: 0.025)
        let hot = Color(red: 1, green: 0.32, blue: 0.08)
        func stroke(_ p: Path, _ color: Color, _ width: CGFloat) {
            g.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        var arcs = Path()
        var tips = Path()
        var pulses = Path()
        for (idx, track) in [zone.inner, zone.outer].enumerated() {
            let extent = Self.travel(heat, outer: idx == 1)
            for p in track.halves(vertical: zone.vertical) {
                if extent > 0 {
                    let lit = p.trimmedPath(from: 0, to: extent)
                    arcs.addPath(lit)
                    if extent < 1 {
                        let start = max(0, extent - 14 / track.distance)
                        tips.addPath(p.trimmedPath(from: start, to: extent))
                    }
                }
                if beat > 0 {
                    let f = CGFloat(beat) * 1.32
                    pulses.addPath(p.trimmedPath(from: max(0, f - 0.32), to: min(1, f)))
                }
            }
        }
        let line = zone.compact ? 1.43 : 1.89 * s
        if !arcs.isEmpty {
            let glow = [(8.5, 0.06), (6.9, 0.10), (5.2, 0.16), (3.95, 0.25), (2.85, 0.68)]
            for (width, alpha) in glow {
                stroke(arcs, red.opacity(alpha), width * s * halo)
            }
            stroke(arcs, red, line)
            stroke(arcs, held ? hot : Color(red: 1, green: 0.18, blue: 0.1), line * 0.57)
        }
        if !tips.isEmpty {
            stroke(tips, red.opacity(0.45), line * 1.85)
            stroke(tips, hot, line * 1.16)
        }
        if !pulses.isEmpty {
            stroke(pulses, red.opacity(0.48), 6 * s * halo)
            stroke(pulses, hot, line * 1.48)
            stroke(pulses, Color(red: 1, green: 0.55, blue: 0.2), line * 0.82)
        }
    }
}
