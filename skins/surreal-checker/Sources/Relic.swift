import SwiftUI

struct DreamLight {
    let direction: CGFloat
    let length: CGFloat

    init(date: Date) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        self.init(hour: Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60)
    }

    init(hour: Double) {
        let phase = hour * .pi / 12
        direction = sin(phase)
        length = 0.72 + 0.28 * abs(direction)
    }
}

func arch(_ r: CGRect, rise: CGFloat) -> Path {
    let base = r.minY + rise
    return Path { p in
        p.move(to: Point(x: r.minX, y: r.maxY))
        p.addLine(to: Point(x: r.minX, y: base))
        p.addCurve(to: Point(x: r.midX, y: r.minY),
                   control1: Point(x: r.minX, y: base - rise * 0.56),
                   control2: Point(x: r.midX - r.width * 0.28, y: r.minY))
        p.addCurve(to: Point(x: r.maxX, y: base),
                   control1: Point(x: r.midX + r.width * 0.28, y: r.minY),
                   control2: Point(x: r.maxX, y: base - rise * 0.56))
        p.addLine(to: Point(x: r.maxX, y: r.maxY))
    }
}

struct Relic {
    enum Kind { case orb, arch, gate }
    let kind: Kind
    let gap: CGRect
    let width, height, x, foot: CGFloat

    init?(_ kind: Kind, _ gap: CGRect, depth: CGFloat) {
        let ratio: CGFloat = kind == .orb ? 1.48 : (kind == .gate ? 1.50 : 1.22)
        let baseline = gap.minY + gap.height * depth
        let limit: CGFloat = kind == .orb ? 19 : 22
        let span = min(limit, gap.width - 4, (baseline - gap.minY - 1.5) / ratio)
        guard span >= (kind == .orb ? 8 : 9) else { return nil }
        self.gap = gap
        self.kind = kind
        width = span
        height = span * ratio
        x = gap.midX
        foot = baseline
    }

    func reach(_ sun: DreamLight) -> Point {
        let dx = (gap.width - width * 0.56) / 2
        // In the shallow side openings, sweep the shadow across the floor.
        // In narrow bottom openings, project it towards the viewer.
        let slope = gap.width > gap.height ? 0.78 + 0.22 * sun.direction : sun.direction
        return Point(x: min(dx, height * 1.65) * slope,
                     y: min(height * 1.55, gap.maxY - foot) * sun.length)
    }

    func shadow(_ g: inout GraphicsContext, _ sun: DreamLight) {
        let v = reach(sun)
        // Several translucent penumbras avoid a blur pass over the whole bar.
        for step in 0...5 {
            let t = CGFloat(step) / 5
            let a = width * (0.29 + t * 0.21)
            let b = width * (0.08 + t * 0.18)
            let end = Point(x: x + v.x, y: foot + v.y * (0.74 + 0.26 * t))
            let path = Path { p in
                p.move(to: Point(x: x-a, y: foot))
                p.addQuadCurve(to: Point(x: x+a, y: foot),
                               control: Point(x: x, y: foot - a * 0.45))
                p.addLine(to: Point(x: end.x+b, y: end.y - v.y * 0.08))
                p.addQuadCurve(to: Point(x: end.x-b, y: end.y - v.y * 0.08),
                               control: Point(x: end.x, y: end.y + v.y * 0.08))
                p.closeSubpath()
            }
            let shade = ink(0x0C0522)
            g.fill(path, with: .linearGradient(Gradient(colors: [shade.opacity(0.31), shade.opacity(0.14)]),
                                               startPoint: Point(x: x, y: foot), endPoint: end))
        }
    }

    func bob(_ time: Double) -> CGFloat {
        let phase = Double(x) * 0.21 + Double(foot) * 0.07
        return 0.24 + 0.21 * sin(time * 2 * .pi / 13 + phase)
    }

    func sphere(_ g: inout GraphicsContext, time: Double) {
        let y = width * bob(time)
        let ball = Path(ellipseIn: CGRect(x: 0, y: y, width: width, height: width))
        let tones = [0xFFF5DA, 0xFFB496, 0xD95886, 0x612858, 0xBD80CF]
        g.fill(ball, with: .radialGradient(Gradient(colors: tones.map(ink)),
                                           center: Point(x: width * 0.29, y: y + width * 0.23),
                                           startRadius: 0, endRadius: width * 0.83))
    }

    func stone(_ g: inout GraphicsContext) {
        let r = CGRect(x: x - width / 2, y: foot - height, width: width, height: height)
        let rise = kind == .arch ? width * 0.52 : 0
        func opening(_ box: CGRect, _ offset: CGFloat) -> Path {
            arch(box, rise: max(0, rise - offset))
        }
        let thickness = width * 0.20
        var hollow = r.insetBy(dx: thickness, dy: thickness)
        hollow.size.height += thickness
        let inner = opening(hollow, thickness)
        var frame = opening(r, 0)
        frame.closeSubpath()
        frame.addPath(inner)
        g.fill(frame, with: wash([0xFFDFBD, 0xDBABB4, 0x98698C], r.minY, foot),
               style: FillStyle(eoFill: true))
        var recess = hollow
        recess.origin.x += width * 0.13
        recess.origin.y += width * 0.12
        recess.size.width -= width * 0.13
        recess.size.height -= width * 0.12
        g.fill(inner, with: .color(ink(0x4A2859)))
        let door = opening(recess, thickness + width * 0.10)
        g.fill(door, with: wash(kind == .gate ? [0xFA947E, 0xFFF0B0] : [0x472562, 0x9C6193],
                                recess.minY, foot))
        g.fill(Path(CGRect(x: r.minX, y: r.minY + rise, width: thickness * 0.64,
                           height: height - rise)), with: .color(ink(0xFFDFBF).opacity(0.74)))
    }
}
