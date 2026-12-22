import SwiftUI

struct Forest {
    let size: CGSize
    let side: Bool
    let t: Double
    let wake: Wake
    var unit: Double { max(1, side ? size.width : size.height) }

    enum Layer { case far, middle, near }
    private var shadow = Path()
    private var olive = Path()
    private var gold = Path()
    private var stipes = Path()

    init(size: CGSize, side: Bool, t: Double, wake: Wake) {
        self.size = size
        self.side = side
        self.t = t
        self.wake = wake
    }

    func swell(_ x: Double, _ y: Double) -> Double {
        let phase = x / unit * 1.6 + y / unit * 2.1
        return unit * (0.092 * sin(t * 0.63 - phase) + 0.04 * sin(t * 0.39 + phase * 1.7))
    }

    mutating func draw(_ g: inout GraphicsContext, layer: Layer) {
        let far = layer == .far, near = layer == .near
        if side {
            let roots = far ? [0.23, 0.62, 0.92] : near ? [-0.09, 1.1] : [0.035, 0.93]
            for (i, p) in roots.enumerated() {
                vine(x: p * unit, length: size.height + unit, id: i + (far ? 4 : near ? 9 : 1), layer: layer)
            }
            if !near {
                vine(x: unit * 0.42, length: unit * 2.45, id: 14, layer: layer)
            }
        } else {
            let pitch = unit * (far ? 0.93 : near ? 3.1 : 1.67)
            for i in 0...Int(size.width / pitch) + 1 {
                let id = 7*i + (far ? 21 : near ? 41 : 1)
                let x = pitch * (Double(i) + 0.02 + seed(id) * 0.48)
                let height = unit * (0.65 + seed(id+5) * 0.49)
                if !near {
                    vine(x: x, length: height * 1.15, id: id, layer: layer)
                }
                for j in 0..<(near ? 3 : 5) {
                    let a = seed(id*5+j)
                    let spread = (Double(j) - (near ? 1 : 2)) * 0.19
                    let root = x + unit * (spread * 0.69 + a * 0.12)
                    let h = height * (0.45 + a * 0.63) * (near ? 0.64 : 1)
                    let push = wake.push(root, size.height, unit, side: false)
                    let bend = far ? 0 : swell(root, h) + push * 0.86
                    let drift = unit * (spread + 0.19 * sin(Double(id)))
                    let width = unit * (near ? 0.19 : 0.095 + a * 0.073)
                    blade(CGPoint(x: root, y: size.height + 2), dx: drift + bend, h: h,
                          width: width, curl: unit * (j % 2 == 0 ? 0.22 : -0.19) + bend * 0.18,
                          lit: j % 3 != 0)
                }
            }
        }

        let base = CGPoint(x: 0, y: size.height)
        func paint(_ path: Path, _ top: Int, _ bottom: Int, _ opacity: Double) {
            let gradient = Gradient(colors: [Color(sea: top), Color(sea: bottom)])
            var ink = g
            ink.opacity = opacity
            ink.fill(path, with: .linearGradient(gradient, startPoint: .zero, endPoint: base))
        }
        switch layer {
        case .far:
            g.stroke(stipes, with: .color(Color(sea: 0x002d30).opacity(0.55)), lineWidth: unit * 0.018)
            paint(shadow, 0x013e40, 0x001920, 0.66)
            paint(olive, 0x145747, 0x003333, 0.67)
        case .middle:
            paint(shadow, 0x376538, 0x063636, 1)
            g.stroke(stipes, with: .color(Color(sea: 0x867634).opacity(0.82)), lineWidth: unit * 0.018)
            paint(olive, 0xab8a27, 0x424e1b, 0.95)
            paint(gold, 0xdfb745, 0xab7d26, 0.54)
        case .near:
            paint(shadow, 0xa39735, 0x71872d, 0.065)
            paint(olive, 0xd8c75d, 0x9ab539, 0.085)
            paint(gold, 0xffe278, 0xe4b846, 0.09)
        }
    }

    // A long curved stem with alternating blades and small floats at their bases.
    private mutating func vine(x: Double, length: Double, id: Int, layer: Layer) {
        let step = unit * (side ? 0.31 : 0.215)
        let phase = Double(id) * 4.83
        let near = layer == .near
        func position(_ n: Int) -> CGPoint {
            let u = (Double(n) + 0.44 * seed(7 * id + n)) * step
            let y = size.height + unit * 0.13 - u
            let motion = layer == .far ? 0 : swell(x, y)
            let amount = min(1, u / unit)
            let shift = wake.push(x, y, unit, side: side)
            let sway = unit * 0.125 * sin(phase + u / unit * (3.4 + seed(id))) + motion
            return CGPoint(x: x + (sway + shift) * (side ? 0.86 : amount), y: y)
        }
        var p = position(0)
        stipes.move(to: p)
        for j in 1...max(1,Int(length/step)) {
            let q = position(j)
            let mid = (p.y + q.y) * 0.5
            stipes.addCurve(to: q, control1: CGPoint(x: p.x, y: mid), control2: CGPoint(x: q.x, y: mid))
            let variation = seed(id*53 + j)
            let sign = (j + id) % 2 == 0 ? 1.0 : -1.0
            let w = unit * (0.082 + 0.064 * variation) * (near ? 1.6 : 1)
            let h = unit * (0.22 + variation * 0.24) * (side ? 1.55 : 1)
            let flutter = layer == .far ? 0 : swell(x, q.y - h) * 0.55
            let dx = unit * sign * (0.19 + 0.17 * variation) + flutter
            blade(q, dx: dx, h: h, width: w, curl: sign * unit * (0.12 + variation * 0.09), lit: variation > 0.23)
            if layer == .middle && variation > 0.32 {
                let r = unit * 0.022
                gold.addEllipse(in: CGRect(x: q.x + sign*r - r, y: q.y - r*2, width: r*2, height: r*2.5))
            }
            p = q
        }
    }

    // Two tapered sweeps share a pointed tip. The narrower one catches the light.
    private mutating func blade(_ p: CGPoint, dx: Double, h: Double, width: Double,
                                curl: Double, lit: Bool) {
        let tip = CGPoint(x: p.x + dx, y: p.y - h)
        let a = CGPoint(x: p.x + dx * 0.19 + curl, y: p.y - h * 0.38)
        let b = CGPoint(x: p.x + dx * 0.85 - curl, y: p.y - h * 0.72)
        func ribbon(_ left: Double, _ right: Double) -> Path {
            var path = Path()
            path.move(to: p)
            path.addCurve(to: tip, control1: CGPoint(x: a.x + width*left, y: a.y),
                          control2: CGPoint(x: b.x + width*left*0.6, y: b.y))
            path.addCurve(to: p, control1: CGPoint(x: b.x + width*right, y: b.y),
                          control2: CGPoint(x: a.x + width*right*0.72, y: a.y))
            path.closeSubpath()
            return path
        }
        if lit {
            olive.addPath(ribbon(-0.72, 0.72))
            gold.addPath(ribbon(-0.72, -0.35))
        } else {
            shadow.addPath(ribbon(-0.72, 0.72))
        }
    }
}
