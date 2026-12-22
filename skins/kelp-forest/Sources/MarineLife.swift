import SwiftUI

enum Shoal {
    static func passage(_ t: Double, side: Bool) -> (cycle: Int, fraction: Double)? {
        let duration = side ? 7.0 : 14.0
        let period = duration + 16
        let age = t + 0.46 * duration
        let cycle = floor(age / period)
        let fraction = (age - cycle * period) / duration
        return fraction < 1 ? (Int(cycle), fraction) : nil
    }

    static func draw(_ g: inout GraphicsContext, size: CGSize, side: Bool, t: Double, tiles: [CGRect]) {
        guard let pass = passage(t, side: side) else { return }
        let u = side ? size.width : size.height
        let travel = min(size.width, u * 4.8)
        let dir = pass.cycle.isMultiple(of: 2) ? 1.0 : -1.0
        let center = travel * 0.5 + (size.width - travel) * seed(pass.cycle+30)
        var level = size.height * (side ? 0.16 + seed(pass.cycle+82) * 0.65 : 0.15)
        if side, tiles.count > 1 {
            let i = abs(pass.cycle) % (tiles.count - 1)
            level = (tiles[i].maxY + tiles[i+1].minY) / 2
        }
        for i in 0..<3 {
            let f = pass.fraction - [0, 0.10, 0.16][i]
            guard f > 0 && f < 0.84 else { continue }
            var ink = g
            ink.opacity = 0.72 * min(1, f*8, (0.84-f)*8)
            let x = center + dir * (f/0.84 - 0.5) * (travel + u*0.3)
            let y = level + u * ([0, 0.085, -0.068][i] + 0.035 * sin(f*8 + t*0.27))
            ink.translateBy(x: x, y: y)
            let scale = u * [0.26, 0.215, 0.17][i]
            ink.scaleBy(x: scale*dir, y: scale)
            var fish = Path()
            let beat = sin(6*t + Double(i)) * 0.065
            fish.move(to: CGPoint(x: -0.26, y: 0))
            fish.addQuadCurve(to: CGPoint(x: 0.50, y: -0.02), control: CGPoint(x: 0.22, y: -0.35))
            fish.addQuadCurve(to: CGPoint(x: -0.26, y: 0.04), control: CGPoint(x: 0.21, y: 0.32))
            fish.addLine(to: CGPoint(x: -0.53 + beat, y: 0.19))
            fish.addLine(to: CGPoint(x: -0.47 + beat, y: 0))
            fish.addLine(to: CGPoint(x: -0.53 + beat, y: -0.18))
            fish.closeSubpath()
            ink.fill(fish, with: .linearGradient(Gradient(colors: [Color(sea: 0x77b9c6), .white]),
                                                 startPoint: CGPoint(x: 0, y: -0.16), endPoint: .zero))
            ink.fill(Path(ellipseIn: CGRect(x: 0.27, y: -0.075, width: 0.09, height: 0.09)),
                     with: .color(Color(sea: 0x003140)))
        }
    }
}

enum Upwelling {
    static func outline(_ frame: CGRect) -> CGRect {
        frame.insetBy(dx: 0.5, dy: 0.5)
    }

    static func bubble(_ i: Int, in f: CGRect, side: Bool, t: Double) -> (point: CGPoint, radius: Double, alpha: Double) {
        let unit = min(f.width, f.height)
        let age = t / 3.15 + (Double(i) + 0.48 * seed(i+5)) / 9
        let step = age - floor(age)
        let x = f.minX + f.width * (side ? 0.86 : 0.68)
        let wobble = 0.075 * sin(7 * step + Double(i)) + (seed(i) - 0.5) * 0.13
        let lift = 0.72 * step + 0.28 * step * step
        let point = CGPoint(x: x + unit*wobble, y: f.maxY - lift*f.height)
        let radius = unit * (0.019 + seed(i+22) * 0.038) * (0.85 + step*0.3)
        return (point, radius, min(1, step*8, (1-step)*6))
    }

    static func draw(_ g: inout GraphicsContext, frame: CGRect, side: Bool, t: Double, pressed: Bool) {
        let f = outline(frame)
        let r = min(f.width, f.height) * 0.21
        let shape = Path(roundedRect: f, cornerRadius: r, style: .continuous)
        let top = CGPoint(x: f.midX, y: f.minY)
        let bottom = CGPoint(x: f.midX, y: f.maxY)
        let fill = Gradient(colors: [Color(sea: 0x158884), Color(sea: 0x07565f), Color(sea: 0x097977)])
        var glass = g
        glass.opacity = 0.74
        glass.fill(shape, with: .linearGradient(fill, startPoint: top, endPoint: bottom))
        let rim = Gradient(colors: [Water.foam.opacity(0.95), Water.foam.opacity(0.42), Water.foam.opacity(0.8)])
        g.stroke(shape, with: .linearGradient(rim, startPoint: top, endPoint: bottom), lineWidth: pressed ? 1.7 : 1)
        var stream = g
        stream.clip(to: shape)
        for i in 0..<9 {
            let b = bubble(i, in: f, side: side, t: t)
            let edge = abs(b.point.y - f.midY) / f.height
            let glint = b.alpha * (0.53 + 0.47 * Wake.amount((edge - 0.23) * 5))
            let circle = CGRect(x: b.point.x - b.radius, y: b.point.y - b.radius,
                                width: b.radius*2, height: b.radius*2)
            stream.stroke(Path(ellipseIn: circle), with: .color(Water.foam.opacity(0.67*glint)), lineWidth: 0.7)
            let spark = CGRect(x: circle.minX + b.radius*0.25, y: circle.minY + b.radius*0.2,
                               width: b.radius*0.72, height: b.radius*0.58)
            stream.fill(Path(ellipseIn: spark), with: .color(Color.white.opacity(0.75*glint)))
        }
    }
}
