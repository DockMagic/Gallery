import SwiftUI

enum Shower {
    static func unit(_ x: Double) -> Double { min(1, max(0, x)) }
    static func fraction(_ x: Double) -> Double { x - floor(x) }

    // Each lane traverses a little more than the visible height, so the
    // entire streak clears the bottom before it comes back at the top.
    static func rain(_ g: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        let w = size.width, h = size.height
        let slope = 0.32
        let span = w + 12
        for layer in 0...2 {
            let z = Double(layer)
            let speed = 67 + z * 34
            let count = max(3, Int(span * (h + 16) / (245 + z * 186)))
            var lines = Path()
            for j in 0..<count {
                let i = Double(j) + z * 37.3
                let len = 4 + z * 3 + fraction(i * 0.7234) * 6
                let y = (h + 19) * fraction(i * 0.618034 + t * speed / (h + 19)) - 2
                let x = span * fraction(i * 0.41421 + 0.15 + 0.0271*i*i - y * slope / span) - 6
                if x < -6 || x > w + 1 { continue }
                lines.move(to: CGPoint(x: x, y: y))
                lines.addLine(to: CGPoint(x: x + len * slope, y: y - len))
            }
            g.stroke(lines, with: .color(pigment(0xb6ffeb, 0.108 + z * 0.048)),
                     style: StrokeStyle(lineWidth: 0.56 + z * 0.16, lineCap: .round))
        }
    }

    static func bead(_ g: inout GraphicsContext, _ p: CGPoint, _ r: Double) {
        let oval = CGRect(x: p.x-r, y: p.y-1.7*r, width: 2*r, height: 3.4*r)
        g.fill(Path(ellipseIn: oval), with: .color(pigment(0x61e2cd, 0.8)))
        g.fill(Path(ellipseIn: CGRect(x: p.x-0.69*r, y: p.y-1.3*r, width: r*0.87, height: 1.9*r)),
               with: .color(.white.opacity(0.93)))
    }

    static func droplet(_ t: Double, _ i: Int) -> (distance: Double, radius: Double) {
        let phase = fraction(t / (2.74 + Double(i)*0.53) + 0.36 + Double(i)*0.31)
        let swell = unit(phase / 0.81)
        let fall = unit((phase - 0.81) / 0.19)
        return (swell*2.1 + fall*fall*68, 1.53*swell)
    }

    static func drip(_ g: inout GraphicsContext, _ tip: CGPoint, _ height: CGFloat, _ t: Double, _ i: Int) {
        let drop = droplet(t, i)
        let y = tip.y + drop.distance
        if y < height + 3 {
            var water = g
            water.opacity = 1 - unit((y - tip.y - 10) / 16)
            bead(&water, CGPoint(x: tip.x, y: y), drop.radius)
        }
    }

    static func plate(_ g: inout GraphicsContext, _ tile: CGRect, _ pressed: Bool) {
        let rect = tile.insetBy(dx: -0.65, dy: -0.65)
        let path = Path(roundedRect: rect, cornerRadius: min(9, min(rect.width, rect.height)*0.21))
        let wash = Gradient(colors: [pigment(pressed ? 0x09594a : 0x147853, 0.94),
                                     pigment(pressed ? 0x02362b : 0x045042, 0.92)])
        g.fill(path, with: .linearGradient(wash, startPoint: rect.origin,
                        endPoint: CGPoint(x: rect.minX, y: rect.maxY)))
        g.stroke(path, with: .color(pigment(0x91ffd4, pressed ? 1 : 0.82)), lineWidth: pressed ? 1.6 : 1.05)
    }

    static func tilt(_ age: Double) -> Double {
        if age < 0.38 { return 0.5 - 0.5 * cos(.pi * unit(age/0.38)) }
        if age < 0.61 { return 1 }
        let t = age - 0.61
        return t < 1.2 ? (1 + 6*t) * exp(-7*t) * cos(9*t) : 0
    }

    static func sprig(_ r: CGRect, _ size: CGSize, _ side: Bool, _ age: Double) -> Banana {
        let k = tilt(age)
        // Wide tiles have room between the two labels. On a narrow tile
        // the blade arches across the top and pours beside the center text.
        let wide = !side && r.width >= 2.75*r.height
        let length = wide ? min(r.width * 0.39, r.height * 1.85) : min(r.width * 0.81, r.height * 1.65)
        let x = wide ? r.midX + length*0.44 : r.maxX - min(7.5, r.width*0.13)
        let top = max(0, r.minY - (side ? 4 : 3))
        let breadth = min(length * 0.213, r.height * (wide ? 0.32 : (side ? 0.176 : 0.143)), 16)
        let lift = min(breadth * 0.97, r.height * 0.26)
        return Banana(base: CGPoint(x: x-length, y: top + breadth * 1.13),
                      tip: CGPoint(x: x - k*0.85, y: top + breadth * 0.91 + k*lift),
                      breadth: breadth, arch: breadth * (0.24 + k*0.16),
                      young: true, pouring: true)
    }

    static let start = 0.18, stop = 0.76, flight = 0.34

    // Evaluate past tip positions so the tail detaches as the leaf lifts.
    static func stream(_ r: CGRect, _ size: CGSize, _ side: Bool, _ age: Double) -> Path {
        var flow = Path()
        guard age >= start && age < stop + flight else { return flow }
        let a = max(0, age-stop)
        for j in 0...12 {
            let dt = a + (min(flight, age-start)-a) * Double(j)/12
            let p = sprig(r, size, side, age-dt).tip
            let u = dt / flight
            let drop = CGPoint(x: p.x + 1.35*u, y: p.y + (r.maxY-2-p.y)*(0.28*u + 0.72*u*u))
            if j == 0 { flow.move(to: drop) } else { flow.addLine(to: drop) }
        }
        return flow
    }

    static func focus(_ g: inout GraphicsContext, _ r: CGRect, _ size: CGSize,
                      _ side: Bool, _ age: Double, _ pressed: Bool) {
        plate(&g, r, pressed)
        let leaf = sprig(r, size, side, age)
        leaf.paint(g)
        let landing = r.maxY - 2
        let flow = stream(r, size, side, age)
        if !flow.isEmpty {
            g.stroke(flow, with: .color(pigment(0x39efdf, 0.84)), style: StrokeStyle(lineWidth: 4.1, lineCap: .round))
            g.stroke(flow, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 1.95, lineCap: .round))
            if let head = flow.currentPoint { bead(&g, head, 1.95) }
        }
        if age < stop { bead(&g, CGPoint(x: leaf.tip.x, y: leaf.tip.y + 1), 1.79) }
        let ripple = unit((age - start - flight) / 0.77)
        if ripple > 0 && ripple < 1 {
            let impact = sprig(r, size, side, min(stop, age-flight)).tip.x + 1.35
            let radius = min(14, r.width*0.23) * sqrt(ripple)
            let center = min(r.maxX-radius, impact)
            var spray = g
            spray.opacity = 1-ripple
            spray.stroke(Path(ellipseIn: CGRect(x: center-radius, y: landing-1.7, width: radius*2, height: 3.4)),
                         with: .color(pigment(0xb9fffc)), lineWidth: 1.35)
            // Two small fans break away from the foot of the stream.
            for i in 0..<6 {
                let sign: CGFloat = i.isMultiple(of: 2) ? -1 : 1
                let t = unit((ripple - Double(i/2)*0.09) / 0.65)
                if t == 0 || t == 1 { continue }
                let dx = sign * min(21, r.width*0.34) * t * (1 - Double(i/2)*0.2)
                let dy = min(8.5, r.height*0.2) * 4*t*(1-t)
                let p = CGPoint(x: impact+dx, y: landing-dy*(i < 2 ? 0.55 : 1))
                if p.x > r.minX+1 && p.x < r.maxX-1 {
                    bead(&spray, p, i < 2 ? 1.02 : 0.79)
                }
            }
        }
    }
}
