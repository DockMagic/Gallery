import SwiftUI

struct ShellFrame {
    // On wide plates the inner edge ends two points into the tile.
    // The rest of the shell extends into the available outside margin.
    let rim: CGRect
    let face: CGRect
    let cut: CGFloat
    let innerCut: CGFloat
    let pitch: CGFloat

    init(tile: CGRect, side: Bool, endRoom: CGFloat) {
        let span = side ? tile.width : tile.height
        let wide = !side && tile.width > 1.38 * tile.height
        let reach = wide ? min(2.3, endRoom) : 0
        let gutter = min(1, span / 64)
        // Short panels can carry a circular gauge very close to both lips.
        let extra = side ? min(1, max(0, (tile.height / tile.width - 0.76) * 5)) : (wide ? 1.0 : 0.0)
        let inset = side ? 0.25 + 1.2 * extra : 1.25 * extra
        rim = tile.insetBy(dx: side ? 2.6 * gutter : -reach, dy: inset * gutter)
        let depth = min(9.2, max(4, span * 0.119))
        let xDepth = side ? min(depth, tile.width * 0.138)
            : wide ? reach + 2 : min(depth, tile.width * 0.099)
        let yDepth = side
            ? min(depth * 0.88, tile.height * 0.083 + max(0, 52 - tile.height) * 0.056)
            : min(depth, tile.height * (wide ? 0.125 : 0.100))
        face = rim.insetBy(dx: xDepth, dy: yDepth)
        cut = min(depth * 1.18, min(rim.width, rim.height) * 0.19)
        innerCut = min(2.7, cut * 0.3)
        pitch = depth * (side ? 1.76 : 1.96)
    }

    func corners(_ r: CGRect, _ k: CGFloat) -> [CGPoint] {
        let l = r.minX, t = r.minY, b = r.maxY, u = r.maxX
        return [CGPoint(x: l + k, y: t), CGPoint(x: u - k, y: t), CGPoint(x: u, y: t + k), CGPoint(x: u, y: b - k),
                CGPoint(x: u - k, y: b), CGPoint(x: l + k, y: b), CGPoint(x: l, y: b - k), CGPoint(x: l, y: t + k)]
    }

    // Walk two nested octagons in step. A joint can move along one lip
    // without moving along the other, producing a fitted triangular cut.
    func pieces(seed: Int) -> [Sliver] {
        let outside = corners(rim, cut), inside = corners(face, innerCut)
        var result = [Sliver]()
        var random = Cuts(state: UInt64(seed + 187))
        let bevel = cut * sqrt(2)
        let length = 2 * (rim.width + rim.height - 4 * cut) + 4 * bevel
        var run = (rim.height * 0.5 - cut + bevel)
        for edge in 0..<8 {
            let j = (edge + 1) % 8
            let a = outside[edge], b = outside[j], c = inside[edge], d = inside[j]
            let distance = hypot(a.x - b.x, a.y - b.y)
            func add(_ start: CGFloat, _ end: CGFloat, _ foot: CGFloat, _ tip: CGFloat) {
                let points = [a.toward(b, start), a.toward(b, end), c.toward(d, tip), c.toward(d, foot)]
                let u = (start + end + foot + tip) / 4
                let position = (run + u * distance) / length
                result.append(Sliver(points: points, position: position, seed: seed, random: &random))
            }
            // Match physical distances on both lips. Their lengths differ near
            // the mitres, so matching fractions would produce trapezoids.
            let innerLength = hypot(c.x - d.x, c.y - d.y)
            let offset = (distance - innerLength) / 2
            func foot(_ x: Double) -> Double { (x - offset) / innerLength }

            func triangles(_ x: Double, _ y: Double) {
                let u = x / distance, v = y / distance
                let p = x == 0 ? 0 : foot(x)
                let q = y == distance ? 1 : foot(y)
                if random.next() > 0.5 {
                    add(u, v, p, p)
                    add(v, v, p, q)
                } else {
                    add(u, u, p, q)
                    add(u, v, q, q)
                }
            }

            if edge % 2 == 1 {
                add(0, 1, 0, 1)
            } else if distance < max(26, pitch * 1.95) {
                triangles(0, distance)
            } else {
                let groups = max(1, Int((distance / (4.4 * pitch)).rounded()))
                let step = distance / Double(groups)
                for group in 0..<groups {
                    let start = Double(group) * step
                    let end = group == groups - 1 ? distance : start + step
                    let left = start + step * (0.18 + random.next() * 0.088)
                    let right = end - step * (0.18 + random.next() * 0.088)
                    triangles(start, left)
                    let bars = right - left > 24 && random.next() > 0.43 ? 4 : 3
                    var x = left
                    for k in 1...bars {
                        let fraction = (Double(k) + 0.28 * random.next() - 0.14) / Double(bars)
                        let y = k == bars ? right : left + (right - left) * fraction
                        add(x / distance, y / distance, foot(x), foot(y))
                        x = y
                    }
                    triangles(right, end)
                }
            }
            run += distance
        }
        return result
    }
}

extension CGPoint {
    func toward(_ point: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: x + (point.x - x) * t, y: y + (point.y - y) * t)
    }
}

struct Cuts {
    var state: UInt64
    mutating func next() -> Double {
        state = 6364136223846793005 &* state &+ 1442695040888963407
        return Double(state >> 40) / 16777216
    }
}

struct Lustre {
    let r, g, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }
    static let spectrum = [
        Lustre(1, 0.015, 0.43), Lustre(1, 0.055, 0.75), Lustre(0.06, 0.62, 1),
        Lustre(0, 1, 0.92), Lustre(0.33, 1, 0.035), Lustre(0.69, 1, 0.035)
    ]
    static func tint(_ turn: Double) -> Lustre {
        let index = (turn - floor(turn)) * Double(spectrum.count)
        let i = Int(index) % spectrum.count
        let a = spectrum[i], b = spectrum[(i + 1) % spectrum.count]
        let t = index - floor(index)
        let r = a.r + (b.r - a.r) * t
        let g = a.g + (b.g - a.g) * t
        let blue = a.b + (b.b - a.b) * t
        let peak = max(r, g, blue)
        return Lustre(r / peak, g / peak, blue / peak)
    }
    func tone(_ light: Double, _ milk: Double) -> Color {
        func value(_ x: Double) -> Double { min(1, (x + (1 - x) * min(1, milk)) * light) }
        return Color(red: value(r), green: value(g), blue: value(b))
    }
}

struct Sliver {
    let path: Path
    let joint: Path
    let position, hue, intensity, angle, grain, size: Double
    let focus: CGPoint

    init(points: [CGPoint], position: Double, seed: Int, random: inout Cuts) {
        var shape = Path()
        shape.addLines(points)
        shape.closeSubpath()
        path = shape
        // Only the trailing cut owns this seam, even at the closing corner.
        var seam = Path()
        seam.move(to: points[1])
        seam.addLine(to: points[2])
        joint = seam
        self.position = position
        let layer = 2 * Double.pi * (position + 0.173 * Double(seed))
        hue = 0.28 + 0.27 * sin(2 * layer) + 0.13 * cos(5 * layer) + 0.43 * (random.next() - 0.5)
        intensity = 0.63 + 0.45 * random.next()
        angle = 0.82 + 0.36 * random.next()
        grain = 0.41 + 0.16 * random.next()
        let bounds = shape.boundingRect
        let theta = 2 * Double.pi * random.next()
        size = max(6, hypot(bounds.width, bounds.height) * (0.81 + 0.51 * random.next()))
        focus = CGPoint(x: bounds.midX + cos(theta) * size * grain, y: bounds.midY + sin(theta) * size * grain)
    }

    // Tangential growth lines interrupt the broader curved colour bands.
    // They are fixed in the shell as the light passes over it.
    func striations(_ context: GraphicsContext) {
        var g = context
        g.clip(to: path)
        let box = path.boundingRect
        g.translateBy(x: box.midX, y: box.midY)
        g.rotate(by: .radians(atan2(focus.y - box.midY, focus.x - box.midX) - .pi / 2))
        let w = size * 0.64
        var lines = Path()
        for i in 0..<3 {
            let y = size * (Double(i) * 0.139 - 0.16 + (angle - 1) * 0.36)
            let bend = size * (0.18 + (angle - 1) * 0.5)
            lines.move(to: CGPoint(x: -w, y: y + bend))
            lines.addCurve(to: CGPoint(x: w, y: y + bend * 1.6),
                           control1: CGPoint(x: -w * 0.3, y: y - bend),
                           control2: CGPoint(x: w * 0.33, y: y + bend * 0.3))
        }
        g.stroke(lines, with: .color(.white.opacity(0.42)), lineWidth: 0.39)
        g.translateBy(x: 0, y: 0.48)
        g.stroke(lines, with: .color(Color(red: 0.09, green: 0.06, blue: 0.26).opacity(0.31)), lineWidth: 0.35)
    }

    static func phase(at elapsed: Double) -> Double {
        (elapsed / 6.4).truncatingRemainder(dividingBy: 1)
    }

    func wave(_ phase: Double) -> Double {
        let offset = position - phase
        let distance = abs(offset - offset.rounded())
        // A white core with soft shoulders, covering one quarter turn in all.
        let ramp = min(1, max(0, (0.125 - distance) / 0.064))
        return ramp * ramp * (3 - 2 * ramp)
    }

    func draw(_ g: inout GraphicsContext, illumination: ShellLight, pressed: Bool) {
        let crest = illumination.crest
        let activity = illumination.activity
        let turn = illumination.hue
        let body = Lustre.tint(turn)
        let flash = Lustre.tint(turn + angle * (0.145 - 0.075 * activity))
        let edge = Lustre.tint(turn - 0.11)
        let rest = intensity * 0.73
        let bright = 1.02 + 0.15 * intensity + 0.36 * crest
        let light = pressed ? 0.47 : rest + (bright - rest) * activity
        let white = pressed ? 0.13 : 0.44 * (1 - activity) + 0.97 * crest
        let gradient = Gradient(stops: [
            .init(color: edge.tone(light * 0.49, white), location: 0),
            .init(color: edge.tone(light * 0.94, white + 0.18), location: grain - 0.21),
            .init(color: body.tone(light * 0.85, white), location: grain - 0.12),
            .init(color: flash.tone(light * 1.08, white + 0.36), location: grain - 0.084),
            .init(color: body.tone(light, white + 0.16), location: grain - 0.062),
            .init(color: body.tone(light * 1.18, white + 0.4), location: grain - 0.04),
            .init(color: body.tone(light * 0.94, white), location: grain),
            .init(color: body.tone(light * 0.86, white), location: grain + 0.055),
            .init(color: flash.tone(light * 1.15, white + 0.31), location: grain + 0.095),
            .init(color: flash.tone(light, white + 0.04), location: grain + 0.20),
            .init(color: edge.tone(light * 0.49, white), location: 1)
        ])
        g.fill(path, with: .radialGradient(gradient, center: focus, startRadius: 0, endRadius: size))
    }
}
