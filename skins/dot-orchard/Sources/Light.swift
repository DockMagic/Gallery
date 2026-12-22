import SwiftUI

struct Rim {
    let frame: CGRect
    let radius: Double
    var horizontal: Double { frame.width - 2 * radius }
    var vertical: Double { frame.height - 2 * radius }
    var length: Double { 2 * (horizontal + vertical + Double.pi * radius) }

    // Walk the four straight sections and quarter arcs at uniform speed.
    func point(_ fraction: Double, offset: Double) -> CGPoint {
        let x = frame.maxX - radius
        let y = frame.maxY - radius
        let left = frame.minX + radius
        let top = frame.minY + radius
        let quarter = Double.pi / 2
        var s = fraction * length
        for edge in 0..<4 {
            let line = edge.isMultiple(of: 2) ? horizontal : vertical
            let angle = Double(edge - 1) * quarter
            let end = CGPoint(x: edge < 2 ? x : left, y: edge == 0 || edge == 3 ? top : y)
            if s <= line {
                return CGPoint(x: end.x + (radius + offset) * cos(angle) - (s - line) * sin(angle),
                               y: end.y + (radius + offset) * sin(angle) + (s - line) * cos(angle))
            }
            s -= line
            if s <= quarter * radius || edge == 3 {
                let a = angle + s / radius
                return CGPoint(x: end.x + (radius + offset) * cos(a),
                               y: end.y + (radius + offset) * sin(a))
            }
            s -= quarter * radius
        }
        return .zero
    }
}

struct SunFocus: View, Animatable {
    var amount: Double
    let pressed: Bool
    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        Canvas { context, size in
            guard amount > 0.001 else { return }
            let bar = min(size.width, size.height)
            let radius = bar * 0.216
            let rect = CGRect(origin: .zero, size: size)
            let rim = Rim(frame: rect, radius: radius)
            let honey = Pigment(pressed ? 0xeb8317 : 0xffb711).color
            let sunshine = Pigment(pressed ? 0xffd564 : 0xffef93).color
            let plate = Path(roundedRect: rect, cornerRadius: radius)
            context.opacity = amount
            context.fill(plate, with: .color(sunshine.opacity(0.82)))
            context.stroke(plate, with: .color(sunshine.opacity(0.48)), lineWidth: bar * 0.20)
            context.stroke(plate, with: .color(honey.opacity(0.88)), lineWidth: bar * 0.086)
            context.stroke(plate, with: .color(.white.opacity(0.95)), lineWidth: bar * 0.038)

            var scatter = Scatter(seed: 818)
            let count = Int(rim.length / max(1.2, bar * 0.046))
            for n in 0..<count {
                let fraction = (Double(n) + scatter.next() * 0.8) / Double(count)
                let spread = 0.09 + (1 - amount) * 0.36
                let offset = bar * (scatter.next() - 0.44) * spread
                let point = rim.point(fraction, offset: offset)
                let r = bar * (0.012 + scatter.next() * 0.021)
                let mark = CGRect(x: point.x-r, y: point.y-r, width: r*2, height: r*2)
                context.fill(Path(ellipseIn: mark), with: .color(n % 3 == 0 ? honey : .white))
            }
        }
    }
}

struct SunFlecks: View {
    let time: Double
    let side: Bool

    static func glow(_ t: Double) -> Double {
        let wave = max(0, sin(t))
        return wave * wave * wave * wave
    }

    var body: some View {
        Canvas { context, size in
            let breadth = side ? size.width : size.height
            let length = side ? size.height : size.width
            let count = max(4, Int(length / 24))
            var scatter = Scatter(seed: 375)
            for i in 0..<count {
                let phase = scatter.next() * 2 * Double.pi
                let light = Self.glow(time * (0.69 + 0.48 * scatter.next()) + phase)
                let a = (Double(i) + scatter.next()) * length / Double(count)
                let margin = (0.015 + 0.035 * scatter.next()) * breadth
                let b = i.isMultiple(of: 2) ? margin : breadth - margin
                if light < 0.01 { continue }
                let point = CGPoint(x: side ? b : a, y: side ? a : b)
                let r = min(1.8, breadth * 0.029) * (0.65 + light * 0.35)
                let spot = CGRect(x: point.x-r, y: point.y-r, width: r*2, height: r*2)
                context.fill(Path(ellipseIn: spot.insetBy(dx: -r, dy: -r)), with: .color(.yellow.opacity(light * 0.17)))
                context.fill(Path(ellipseIn: spot), with: .color(.white.opacity(light * 0.84)))
            }
        }
    }
}
