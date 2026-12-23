import SwiftUI

struct Cartouche {
    let center: CGPoint
    let side: Bool
    let lobes: CGFloat
    let width, height, band, radius, seed: CGFloat

    init(_ frame: CGRect, side: Bool, index: Int) {
        self.side = side
        lobes = CGFloat([6, 5, 7][index % 3])
        center = CGPoint(x: frame.midX, y: frame.midY)
        let cross = side ? frame.width : frame.height
        width = side ? frame.height : frame.width
        let compact = !side && width < cross * 1.45
        height = cross * (side ? 0.87 : compact ? 0.936 : 0.904)
        seed = sin(CGFloat(index + 1) * 2.41)
        let depth = height * (side ? 0.11 : compact ? 0.083 : 0.106)
        band = min(side ? 8.8 : 6.6, max(4, depth), width * 0.145)
        radius = min(height * (side ? 0.125 : 0.128) + 0.22 * seed, width * 0.15)
    }

    // A rotating rosette stays inside the same circular envelope at every phase.
    var roseCenter: CGPoint {
        CGPoint(x: radius + 0.1, y: max(radius - 3, band * 0.44))
    }

    var faceInset: CGFloat { 1.18 }

    static func phase(_ time: Double, preview: Bool) -> Double {
        preview ? 0.5 : time / 3.6
    }

    func angle(_ phase: Double) -> Double {
        seed + phase * .pi * 0.52
    }

    // A concave quarter-round at each shoulder, with a narrow return at the ends.
    func outline(_ x: CGFloat, _ y: CGFloat) -> Path {
        let w = width - x, h = height - y
        let r = max(0, radius * 1.28 - y * 0.6)
        var path = Path()
        path.move(to: CGPoint(x: x+r, y: y))
        path.addLine(to: CGPoint(x: w-r, y: y))
        path.addQuadCurve(to: CGPoint(x: w, y: y+r), control: CGPoint(x: w-r*0.85, y: y+r*0.85))
        path.addLine(to: CGPoint(x: w, y: h-r))
        path.addQuadCurve(to: CGPoint(x: w-r, y: h), control: CGPoint(x: w-r*0.85, y: h-r*0.85))
        path.addLine(to: CGPoint(x: x+r, y: h))
        path.addQuadCurve(to: CGPoint(x: x, y: h-r), control: CGPoint(x: x+r*0.85, y: h-r*0.85))
        path.addLine(to: CGPoint(x: x, y: y+r))
        path.addQuadCurve(to: CGPoint(x: x+r, y: y), control: CGPoint(x: x+r*0.85, y: y+r*0.85))
        path.closeSubpath()
        return path
    }

    func draw(_ context: inout GraphicsContext, phase: Double, hover: Bool, press: Bool) {
        guard width > 0, height > 0 else { return }
        var g = context
        g.translateBy(x: center.x, y: center.y)
        if side { g.rotate(by: .degrees(90)) }
        g.translateBy(x: -width / 2, y: -height / 2)
        let ink = hover ? Ink.text : Ink.teal
        let plate = outline(0, 0)
        let face = outline(faceInset, band)
        var relief = g
        if side { relief.translateBy(x: 1.25, y: -0.4) }
        else { relief.translateBy(x: 0.4, y: 1.25) }
        relief.fill(plate, with: .color(Ink.dark.opacity(press ? 0.2 : 0.56)))
        relief.stroke(plate, with: .color(Ink.dark.opacity(0.22)), lineWidth: 1.6)
        g.fill(plate, with: .color(hover ? Ink.text : Ink.cream))
        g.stroke(plate, with: .color(Ink.light), lineWidth: 1.6)
        g.stroke(plate, with: .color(ink), lineWidth: hover ? 1.35 : 0.86)
        g.fill(face, with: .color(press ? Color(red: 0.80, green: 0.91, blue: 0.81) : Ink.cream))
        g.stroke(face, with: .color(ink), lineWidth: hover ? 1.2 : 0.62)
        if press {
            g.stroke(face, with: .color(Ink.dark.opacity(0.45)), lineWidth: 2)
        } else {
            g.stroke(outline(2.1, band+0.85), with: .color(Ink.light), lineWidth: 0.85)
        }
        for reverse in [false, true] {
            var rail = g
            if reverse {
                rail.translateBy(x: width, y: height)
                rail.rotate(by: .degrees(180))
            }
            braid(&rail, phase: phase, hover: hover)
            rail.translateBy(x: roseCenter.x, y: roseCenter.y)
            rosette(&rail, phase: phase, hover: hover)
        }
    }

    var run: CGFloat { width - radius * 2.28 }
    var cycles: CGFloat { max(1, (run / (band * (3.25 + seed * 0.32))).rounded()) }

    func braid(_ g: inout GraphicsContext, phase: Double, hover: Bool) {
        let run = self.run
        let cycles = self.cycles
        let amplitude = band * 0.355
        let samples = Int(cycles) * 32
        let travel = (phase + seed * 0.16) * 2 * .pi
        for i in 0..<3 {
            let offset = strand(i, travel: travel)
            var wave = Path()
            for j in 0...samples {
                let t = CGFloat(j) / CGFloat(samples)
                let a = t * cycles * 2 * .pi
                let taper = min(1, (1-t) * run / band)
                let y = band / 2 + amplitude * sin(a + offset) * taper
                let p = CGPoint(x: radius + run * t, y: y)
                if j == 0 { wave.move(to: p) } else { wave.addLine(to: p) }
            }
            let normal = i == 0 ? Ink.dark : Ink.teal
            let color = hover ? (i == 2 ? Ink.jade : Ink.cream) : normal
            let weight = i == 0 ? 0.85 : 0.63
            g.stroke(wave, with: .color(color), lineWidth: weight)
        }
    }

    // Two strands travel along the rail while the third passes back through them.
    func strand(_ i: Int, travel: Double) -> Double {
        switch i {
        case 0: return -travel
        case 1: return -travel + .pi + 0.54 * sin(travel)
        default: return 0.65 * travel + .pi / 2
        }
    }

    func rosette(_ g: inout GraphicsContext, phase: Double, hover: Bool) {
        let r = radius
        let ink = hover ? Ink.text : Ink.dark
        g.rotate(by: .radians(angle(phase)))
        var rim = Path()
        var petals = Path()
        for j in 0..<144 {
            let a = CGFloat(j) * .pi / 72
            let ripple = cos(lobes * a)
            let distance = r * (0.925 + 0.075 * ripple)
            let edge = CGPoint(x: distance*cos(a), y: distance*sin(a))
            let theta = a + 0.044 * sin(lobes * a) + 0.24 * ripple
            let d = r * (0.55 + 0.294 * ripple)
            let p = CGPoint(x: d*cos(theta), y: d*sin(theta))
            if j == 0 {
                rim.move(to: edge)
                petals.move(to: p)
            } else {
                rim.addLine(to: edge)
                petals.addLine(to: p)
            }
        }
        rim.closeSubpath()
        petals.closeSubpath()
        g.fill(rim, with: .color(hover ? Ink.text : Ink.cream))
        g.stroke(rim, with: .color(Ink.light), lineWidth: 1.85)
        g.stroke(rim, with: .color(ink), lineWidth: 0.9)
        g.fill(petals, with: .color(hover ? Ink.dark : Ink.jade.opacity(0.44)))
        g.stroke(petals, with: .color(hover ? Ink.cream : Ink.dark), lineWidth: 0.87)
        let core = r * 0.155
        g.fill(Path(ellipseIn: CGRect(x: -core, y: -core, width: 2*core, height: 2*core)),
               with: .color(hover ? Ink.cream : ink))
    }
}
