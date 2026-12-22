import SwiftUI

extension Grove {
    // A tapered brush mark, with the tip slightly below the spine.
    static let leaf: Path = {
        var p = Path()
        p.move(to: .zero)
        p.addCurve(to: CGPoint(x: 1, y: 0.13),
                   control1: CGPoint(x: 0.29, y: -0.20), control2: CGPoint(x: 0.66, y: -0.05))
        p.addCurve(to: .zero, control1: CGPoint(x: 0.72, y: 0.06), control2: CGPoint(x: 0.26, y: 0.17))
        return p
    }()

    static let frond: Path = {
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: 0.65, y: -0.22), control: CGPoint(x: 0.3, y: -0.30))
        p.addQuadCurve(to: CGPoint(x: 0, y: 0.038), control: CGPoint(x: 0.28, y: -0.25))
        p.closeSubpath()
        let blades: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.18,-0.13,-1.1,0.30), (0.24,-0.16,0.94,0.43), (0.36,-0.20,-0.69,0.38),
            (0.49,-0.22,0.63,0.39), (0.57,-0.22,-0.22,0.46), (0.67,-0.22,0.24,0.40)
        ]
        for (x,y,a,s) in blades {
            p.addPath(leaf, transform: CGAffineTransform(translationX: x, y: y)
                .rotated(by: a).scaledBy(x: s, y: s))
        }
        return p
    }()

    static func variation(_ seed: Int) -> CGFloat {
        let n = sin(CGFloat(seed) * 78.233 + 3.1) * 1234.56
        return n - floor(n)
    }

    func distance(_ g: inout GraphicsContext, focus: CGRect?) {
        let sky = Color(red: 0.73, green: 0.86, blue: 0.68)
        let moss = Color(red: 0.34, green: 0.59, blue: 0.40)
        let forest = Color(red: 0.045, green: 0.30, blue: 0.24)
        let top = CGPoint(x: size.width * 0.4, y: 0)
        let foot = CGPoint(x: top.x, y: size.height)
        let field = Path(bounds)
        g.fill(field, with: .linearGradient(Gradient(colors: [moss, sky, forest]),
                                            startPoint: top, endPoint: foot))
        // The distant rows are fixed in the haze. Always grow up the screen.
        for row in 0...1 {
            let spacing = unit * (row == 0 ? 0.22 : 0.44)
            let count = Int(ceil(size.width / spacing)) + 2
            let tone = row == 0 ? forest.opacity(0.29) : forest.opacity(0.66)
            var rowPath = Path()
            for i in 0..<count {
                let seed = i + row * 241
                let x = (CGFloat(i) - 0.88 + 0.79 * Self.variation(seed)) * spacing
                let w = unit * (0.021 + 0.045 * Self.variation(seed + 99)) * (row == 0 ? 0.76 : 1.32)
                var stalk = Path(CGRect(x: 0, y: -unit, width: w, height: size.height + 2 * unit))
                let step = unit * (0.49 + 0.40 * Self.variation(seed + 7))
                var y = Self.variation(seed + 11) * step
                var k = seed
                while y < size.height + unit * 0.35 {
                    stalk.addRect(CGRect(x: -w*0.18, y: y, width: w*1.36, height: w*0.32))
                    if Self.variation(k + 28) < 0.31 {
                        let reach = unit * (0.45 + 0.36 * Self.variation(k + 9))
                        let sign: CGFloat = k.isMultiple(of: 2) ? 1 : -1
                        stalk.addPath(Self.frond, transform: CGAffineTransform(translationX: w/2, y: y)
                            .scaledBy(x: sign*reach, y: reach))
                    }
                    k += 1
                    y += step
                }
                let lean = (Self.variation(seed + 66) - 0.5) * (side ? 0.075 : 0.35)
                rowPath.addPath(stalk, transform: CGAffineTransform(translationX: x, y: 0).rotated(by: lean))
            }
            g.fill(rowPath, with: .color(tone))
            // Overlapping banks of pale mist break up the regular verticals.
            let length = side ? size.height : size.width
            let stride = unit * (row == 0 ? 2.9 : 3.7)
            for i in 0...Int(length / stride) {
                var fog = g
                let along = (CGFloat(i) + (row == 0 ? 0.23 : 0.67)) * stride
                let cross = unit * (0.23 + 0.54 * Self.variation(i + row))
                fog.translateBy(x: side ? cross : along, y: side ? along : cross)
                fog.scaleBy(x: side ? 1 : 2.7, y: side ? 1.9 : 0.8)
                let r = unit * 0.89
                let mist = Color(red: 0.88, green: 0.98, blue: 0.87)
                fog.fill(Path(CGRect(x: -r, y: -r, width: r*2, height: r*2)),
                         with: .radialGradient(Gradient(colors: [mist.opacity(row == 0 ? 0.68 : 0.54), .clear]),
                                               center: .zero, startRadius: 0, endRadius: r))
            }
        }
        g.fill(field, with: .linearGradient(Gradient(colors: [
            Self.pine.opacity(0.24), .clear, Self.pine.opacity(0.38)
        ]), startPoint: top, endPoint: foot))

        if let focus {
            g.translateBy(x: focus.midX, y: focus.midY)
            g.scaleBy(x: focus.width/2 + 6, y: focus.height/2 + 6)
            let glow = Gradient(colors: [Color(red: 0.84, green: 1, blue: 0.74),
                                         Self.jade.opacity(0.83), Self.jade.opacity(0)])
            g.fill(Path(CGRect(x: -1.55, y: -1.55, width: 3.1, height: 3.1)),
                   with: .radialGradient(glow, center: .zero, startRadius: 0, endRadius: 1.55))
        }
    }
}
