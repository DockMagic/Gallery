import SwiftUI

extension GraphicsContext {
    mutating func haze(_ center: CGPoint, _ radius: CGFloat, _ rgb: Int, _ power: Double) {
        let box = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
        fill(Path(box), with: .radialGradient(Gradient(colors:[ink(rgb,power),ink(rgb,power*0.43),ink(rgb,0)]),
                                            center:center,startRadius:0,endRadius:radius))
    }

    mutating func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(color))
    }
}

extension Bloom {
    func paint(_ canvas: inout GraphicsContext, _ t: Double, _ focus: Double, _ chosen: Bool) {
        let open = openness(t, focus:focus)
        let r = radius * (0.96 + 0.04 * focus)
        var g = canvas
        g.translateBy(x:center.x,y:center.y)
        g.haze(.zero, r * (2.1 + 1.5 * focus), 0x90faff, chosen ? 0.6 : 0.17 + 0.06 * open)
        g.scaleBy(x:r,y:r)
        // Five overlapping folds unfurl from a tapered, upright bud.
        g.rotate(by:.radians(0.28 * sin(phase)))
        let width = 0.34 + 0.66 * open
        for i in [2,-2,1,-1,0] {
            var lobe = g
            lobe.translateBy(x:0,y:0.38 * (1-open))
            lobe.rotate(by:.radians(Double(i) * 2 * .pi / 5 * pow(open,1.45) + open * 0.2))
            lobe.scaleBy(x:width, y:1)
            var petal = Path()
            petal.move(to: CGPoint(x:0,y:0.05))
            petal.addCurve(to:CGPoint(x:-0.12,y:-0.99),control1:CGPoint(x:-0.24,y:-0.11),control2:CGPoint(x:-0.79,y:-0.69))
            petal.addCurve(to:CGPoint(x:0.46,y:-0.55),control1:CGPoint(x:0.1,y:-0.84),control2:CGPoint(x:0.45,y:-0.93))
            petal.addQuadCurve(to:.zero,control:CGPoint(x:0.38,y:-0.25))
            petal.closeSubpath()
            let shades = [ink(0x6687b9),ink(0xcde6fa),ink(0xfffef7),ink(0xffffff)]
            lobe.fill(petal,with:.linearGradient(Gradient(colors:shades),startPoint:CGPoint(x:-0.13,y:0.02),endPoint:CGPoint(x:0.08,y:-0.87)))
            var pleat = Path()
            pleat.move(to:.zero)
            pleat.addQuadCurve(to:CGPoint(x:-0.12,y:-0.97),control:CGPoint(x:-0.27,y:-0.6))
            pleat.addQuadCurve(to:.zero,control:CGPoint(x:0.15,y:-0.59))
            lobe.fill(pleat,with:.color(ink(0xffffff,0.8)))
        }
        g.opacity *= max(0,(open - 0.5)*2)
        g.dot(0,0,0.29,ink(0x4e8697))
        g.dot(0,0,0.19,ink(0xffc452))
        g.dot(-0.035,-0.045,0.09,ink(0xfffacc))
    }
}

extension Flight {
    func paint(_ canvas: inout GraphicsContext, _ t: Double) {
        let p = position(t)
        var g = canvas
        g.translateBy(x:p.x,y:p.y)
        g.rotate(by:.radians(0.42 * sin(t*0.65 + phase) + (phase == 0 ? -0.32 : 0.32)))
        g.scaleBy(x:radius,y:radius)
        g.haze(.zero,1.65,0xffeba2,0.26)
        let stretch = 0.89 + 0.11 * cos(2.7*t + phase)
        for sign in [-1.0,1.0] {
            var wing = g
            wing.scaleBy(x:sign*stretch, y:1)
            var lower = Path()
            lower.move(to:.zero)
            lower.addCurve(to:CGPoint(x:0.39,y:0.86),control1:CGPoint(x:0.97,y:-0.16),control2:CGPoint(x:0.53,y:0.48))
            lower.addQuadCurve(to:.zero,control:CGPoint(x:0,y:0.42))
            wing.fill(lower,with:.color(ink(0xb4f5df)))
            var upper = Path()
            upper.move(to:CGPoint(x:0,y:-0.18))
            upper.addQuadCurve(to:CGPoint(x:0.72,y:-0.68),control:CGPoint(x:0.41,y:-0.72))
            upper.addCurve(to:CGPoint(x:0.06,y:0.23),control1:CGPoint(x:1.08,y:0.04),control2:CGPoint(x:0.61,y:0.31))
            upper.closeSubpath()
            wing.fill(upper,with:.linearGradient(Gradient(colors:[ink(0xffedb8),.white]),startPoint:.zero,endPoint:CGPoint(x:0.7,y:-0.35)))
            wing.dot(0.52,-0.16,0.095,ink(0xbc824d))
            var feeler = Path()
            feeler.move(to:CGPoint(x:0,y:-0.23))
            feeler.addQuadCurve(to:CGPoint(x:0.29,y:-0.78),control:CGPoint(x:0.04,y:-0.65))
            wing.stroke(feeler,with:.color(ink(0xfff7c9)),lineWidth:0.10)
        }
        g.fill(Path(ellipseIn:CGRect(x:-0.105,y:-0.36,width:0.21,height:0.93)),with:.color(ink(0xcc9655)))
    }
}
