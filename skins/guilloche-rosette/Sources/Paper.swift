import SwiftUI

struct Paper {
    let length: CGFloat
    let breadth: CGFloat

    static func drift(_ time: Double) -> Double {
        16 * sin(time * .pi / 25)
    }

    func orient(_ g: inout GraphicsContext, _ side: Bool) {
        if side {
            g.translateBy(x: breadth, y: 0)
            g.rotate(by: .degrees(90))
        }
    }

    // Cross two banks of engraved curves. Only one plate moves.
    func waves(moving: Bool) -> Path {
        var path = Path()
        let step = moving ? 2.9 : 2.6
        let scale = max(0.7, breadth / 66)
        for row in stride(from: -22.0, through: breadth + 22, by: step * scale) {
            let phase = row / scale * (moving ? -0.126 : 0.097)
            for x in stride(from: -20.0, through: length + 24, by: 2.0) {
                let u = x / scale
                let a = u * (moving ? 0.119 : 0.135) + phase
                let b = sin(u * 0.037 + phase * 0.3)
                let dy = (6 + 2.3 * b) * sin(a + b) + 3.1 * cos(u * 0.071 - phase)
                let p = CGPoint(x: x, y: row + dy * scale)
                if x == -20 { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
        return path
    }

    func printBase(_ g: inout GraphicsContext) {
        let field = Path(CGRect(x: 0, y: 0, width: length, height: breadth))
        let green = Color(red: 0.52, green: 0.824, blue: 0.728)
        let pale = Color(red: 0.79, green: 0.946, blue: 0.847)
        g.fill(field, with: .linearGradient(Gradient(colors: [green, pale, green, pale, green]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: breadth)))
        let hatch = waves(moving: false)
        g.stroke(hatch, with: .color(Ink.light.opacity(0.9)), lineWidth: 1.3)
        g.stroke(hatch, with: .color(Ink.teal.opacity(0.72)), lineWidth: 0.5)
    }

    func teeth(_ g: inout GraphicsContext) {
        let n = max(1, Int(length / (breadth > 70 ? 4.8 : 4.15)))
        let pitch = length / CGFloat(n)
        for flip in [false, true] {
            var edge = g
            if flip {
                edge.translateBy(x: 0, y: breadth)
                edge.scaleBy(x: 1, y: -1)
            }
            var cut = Path()
            cut.move(to: CGPoint(x: 0, y: 1))
            for i in 0..<n {
                let x = CGFloat(i) * pitch
                cut.addLine(to: CGPoint(x: x + pitch * 0.5, y: 2.8))
                cut.addLine(to: CGPoint(x: x + pitch, y: 1))
            }
            edge.stroke(cut, with: .color(Ink.light), lineWidth: 1.65)
            edge.stroke(cut, with: .color(Ink.dark), lineWidth: 0.91)
            edge.fill(Path(CGRect(x: 0, y: 0, width: length, height: 0.95)), with: .color(Ink.dark))
        }
    }
}
