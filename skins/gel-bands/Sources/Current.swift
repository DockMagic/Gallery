import SwiftUI

struct Current: View, Animatable {
    let lane: Lane
    var phase: CGFloat
    var pressure: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(phase, pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, s in
            let x = s.width / 2
            let power = 1 - pow(1 - phase, 3)
            let width = lane.width
            let charge = Color(0x1FFF8B)
            for i in 0..<lane.count {
                let b = lane.trace(i, phase: phase, pressure: pressure)
                let center = CGPoint(x: x, y: b.y + 3)
                let strength = min(1, pow(b.intensity, 0.82) * (1 + power * 0.43 + pressure * 0.17))
                let tail = min(center.y, 0.29 * lane.height + 0.72 * b.travel)
                // Limit vertical bloom as the moving bands collect at the far end.
                let haze = min(center.y, s.height - center.y, b.spacing * 1.32)
                let trailStrength = strength * min(1, b.spacing / 7)
                let reach = width + 2 * lane.spill
                let glow = strength * (0.77 + 0.19 * power)
                // A broad, barely visible stain and a narrower trailing plume.
                let stain = CGPoint(x: x, y: center.y - tail/2)
                g.light(stain, width * 0.99, tail, charge.opacity(0.30 * trailStrength))
                g.light(stain, width * 0.59, tail, Color(0x99FF58).opacity(0.16 * trailStrength))
                g.light(center, reach, min(2*haze, 4.5*b.thickness + 4), charge.opacity(glow * 0.62))
                g.light(center, width + lane.spill, min(1.32*haze, 2.6*b.thickness + 2),
                        Color(0x14FF55).opacity(glow * 0.76))
                let penumbra = min(haze * 2, 1.65 * b.thickness + 0.9)
                g.light(center, min(reach, b.length * 1.4), penumbra,
                        Color(0x67FF62).opacity(0.59 * strength))
                var dye = g
                dye.translateBy(x: center.x, y: center.y)
                dye.rotate(by: .radians(b.tilt))
                dye.opacity = strength
                dye.scaleBy(x: b.length, y: b.thickness)
                // A diffuse tail, bowed leading edge and concentrated fluorescent core.
                var band = Path()
                band.move(to: CGPoint(x: -0.48, y: -0.45))
                band.addQuadCurve(to: CGPoint(x: 0.48, y: -0.49), control: CGPoint(x: 0, y: -0.27))
                band.addQuadCurve(to: CGPoint(x: 0.44, y: 0.34), control: CGPoint(x: 0.52, y: 0))
                band.addQuadCurve(to: CGPoint(x: -0.45, y: 0.36), control: CGPoint(x: 0, y: 0.7))
                band.addQuadCurve(to: CGPoint(x: -0.48, y: -0.45), control: CGPoint(x: -0.52, y: 0))
                band.closeSubpath()
                dye.fill(band, with: .linearGradient(Gradient(colors: [
                    Color(0x1EFF72).opacity(0.03), Color(0x54FF56).opacity(0.68),
                    Color(0xBFFF89), Color(0x8FFF66), Color(0x11FF74).opacity(0.06)
                ]), startPoint: CGPoint(x: 0, y: -0.46), endPoint: CGPoint(x: 0, y: 0.53)))
                dye.light(.zero, 1, 0.9, Color(0xCEFF88).opacity(0.26 + 0.6 * power))
            }
        }
    }
}

struct Bubble {
    let center: CGPoint
    let diameter: CGFloat

    // Small satellites share a nucleation site with a larger bubble.
    private typealias Site = (position: CGFloat, diameter: CGFloat, delay: CGFloat, rise: CGFloat)
    private static let clusters: [Site] = [
        (0.06,1.5,0.21,0), (0.115,3.8,0,0), (0.167,1.9,0.08,3.2),
        (0.35,1.25,0.32,0), (0.39,2.4,0.16,0), (0.65,3.1,0.07,0),
        (0.70,1.3,0.43,0), (0.81,2.6,0.02,3.7), (0.875,4,0.12,0),
        (0.93,1.4,0.28,0)
    ]
    private static let compact: [Site] = [
        (0.13,3.4,0,0), (0.23,1.5,0.05,2.8), (0.50,1.3,0.38,0),
        (0.72,2.1,0.10,3.1), (0.84,3.7,0.19,0)
    ]

    static func form(in s: CGSize, charge: CGFloat, pressure: CGFloat) -> [Bubble] {
        let wire = s.height - 2.15
        return (s.width >= 68 ? clusters : compact).map { site in
            let progress = max(0, min(1, (charge - site.delay) / (1 - site.delay)))
            let growth = min(1, progress * 1.5)
            let d = min(4, site.diameter + 0.25 * pressure) * growth
            let lift = min(site.rise, wire - d/2 - 0.2) * max(0, (progress - 0.40)/0.60)
            let y = wire - (site.rise > 0 ? lift : d * 0.23)
            return Bubble(center: CGPoint(x: s.width * site.position, y: y), diameter: d)
        }
    }
}

struct Electrode: View, Animatable {
    var charge: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(charge, pressure) }
        set { charge = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, s in
            guard charge > 0 else { return }
            let lit = Color(0x8EFFCF)
            let wire = s.height - 2.15
            g.opacity = charge
            g.ramp(CGRect(x: 0, y: wire - 0.55, width: s.width, height: 1.1),
                   [.clear, lit.opacity(0.8), Color(0x39D9BD), lit.opacity(0.75), .clear], across: true)
            for b in Bubble.form(in: s, charge: charge, pressure: pressure) {
                let d = b.diameter
                guard d > 0 else { continue }
                let x = b.center.x, y = b.center.y
                let bubble = CGRect(x: x - d/2, y: y - d/2, width: d, height: d)
                g.ramp(bubble, [Color(0xE1FFFA), Color(0x4CECC4), Color(0x124276), lit], radius: d/2)
                if d > 2 {
                    g.stroke(Path(ellipseIn: bubble.insetBy(dx: 0.26, dy: 0.26)),
                             with: .color(lit.opacity(0.95)), lineWidth: 0.5)
                }
                g.light(CGPoint(x: x - 0.15*d, y: y - 0.18*d), 0.6*d, 0.55*d, Color(0xEAFFFF))
            }
        }
    }
}

// Light from the two energized lanes meets at the electrode along the lower gel edge.
struct Refraction: View, Animatable {
    var power: CGFloat
    var animatableData: CGFloat {
        get { power }
        set { power = newValue }
    }
    var body: some View {
        Canvas { g, s in
            guard power > 0 else { return }
            let w = s.width * (0.12 + 0.52 * power)
            for x in [w/2, s.width - w/2] {
                g.light(CGPoint(x: x, y: s.height/2), w, s.height,
                        Color(0x24FCAA).opacity(power * 0.83))
            }
        }
    }
}
