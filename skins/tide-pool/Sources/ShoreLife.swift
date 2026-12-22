import SwiftUI

extension Resident {
    func draw(_ context: inout GraphicsContext, open: Double) {
        var g = context
        g.translateBy(x: center.x, y: lower ? area.maxY : area.minY)
        g.scaleBy(x: scale, y: lower ? -scale : scale)
        switch kind {
        case .anemone: anemone(&g, open)
        case .star: seaStar(&g)
        case .limpet: limpet(&g)
        }
    }

    // In the bud the tips curl back towards the disc. The outside arms
    // reach along the rocks while the longest ones extend down the channel.
    func tip(_ index: Int, open: Double) -> CGPoint {
        let reach: [(Double, Double)] = [(0,1.1), (5.6,1.4), (10.4,1.2),
                                         (12.5,5.0), (10.2,7.0), (5.0,10.2),
                                         (3.1,13.7), (0,15.9)]
        let j = index <= 7 ? index : 14-index
        let sign = index <= 7 ? 1.0 : -1.0
        let angle = Double(index)*2 * .pi/14 - .pi/2 + 0.36
        let x = 7.25*cos(angle), y = 5.7 + 4.7*sin(angle)
        return CGPoint(x: x + (sign*reach[j].0-x)*open, y: y + (reach[j].1-y)*open)
    }

    private func anemone(_ g: inout GraphicsContext, _ open: Double) {
        let p = CGPoint(x: 0, y: 5.5)
        let body = tint == 0 ? 0xff476d : 0xb67aff
        let tipColor = tint == 0 ? 0xffebac : 0xe4ffff
        g.bead(p, 5.35, sea(0x290e31, 0.92))
        var arms = Path(), tips = Path()
        for i in 0..<14 {
            let angle = Double(i)*2 * .pi/14 - .pi/2
            let end = tip(i, open: open)
            let mid = CGPoint(x: end.x * 0.64, y: p.y + (end.y-p.y) * 0.64)
            let bend = (1-open) * -1.7 + open * (i.isMultiple(of: 2) ? 1.1 : -1.1)
            arms.move(to: p.polar(angle, 1.7))
            arms.addQuadCurve(to: end, control: mid.polar(angle + .pi/2, bend))
            let r = 0.67 + open * 0.26
            tips.addEllipse(in: CGRect(x: end.x-r, y: end.y-r, width: 2*r, height: 2*r))
        }
        let edge = StrokeStyle(lineWidth: 2.35, lineCap: .round)
        g.stroke(arms, with: .color(sea(0x390c33, 0.87)), style: edge)
        g.stroke(arms, with: .color(sea(body)), lineWidth: 1.48)
        g.fill(tips, with: .color(sea(tipColor, 0.64 + 0.36*open)))
        g.bead(p, 2.9, sea(0x7d174b))
        g.bead(p, 1.55 + 0.85*open, sea(0xffac55))
        g.bead(p, 0.8 + 0.44*open, sea(0x6d1634))
    }

    private func seaStar(_ g: inout GraphicsContext) {
        let p = CGPoint(x: 0, y: 7)
        var star = Path(), ridge = Path()
        for j in 0..<5 {
            let a = Double(j)*2 * .pi/5 + .pi/2
            let start = p.polar(a - .pi/5, 3.46)
            if j == 0 { star.move(to: start) }
            let tip = p.polar(a, j == 0 ? 8.3 : 8.0)
            star.addQuadCurve(to: tip, control: p.polar(a - 0.17, 6.0))
            star.addQuadCurve(to: p.polar(a + .pi/5, 3.46), control: p.polar(a + 0.23, 5.9))
            ridge.move(to: p.polar(a, 1.5))
            ridge.addLine(to: p.polar(a, 6.5))
        }
        star.closeSubpath()
        g.stroke(star, with: .color(sea(0x452120)), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
        g.stroke(star, with: .color(sea(0xffbe51)), style: StrokeStyle(lineWidth: 1.28, lineJoin: .round))
        g.fill(star, with: .color(sea(0xff611d)))
        g.stroke(ridge, with: .color(sea(0xffed9d)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, dash: [0.3,1.7]))
        g.bead(p, 1.2, sea(0xffd671))
    }

    private func limpet(_ g: inout GraphicsContext) {
        let shell = Path(ellipseIn: CGRect(x: -7.4, y: 0.55, width: 14.8, height: 10.9))
        let peak = CGPoint(x: -1.75, y: 4.8)
        g.stroke(shell, with: .color(sea(0x19222b)), lineWidth: 1.3)
        g.fill(shell, with: .radialGradient(Gradient(colors: [sea(0xffffe5), sea(0xffc982), sea(0x7a4239)]),
                                           center: peak, startRadius: 1, endRadius: 9.1))
        var ribs = Path()
        for j in 0..<13 {
            let a = Double(j)*2 * .pi/13
            ribs.move(to: peak)
            ribs.addLine(to: CGPoint(x: 7.1*cos(a), y: 6 + 5.2*sin(a)))
        }
        g.stroke(ribs, with: .color(sea(0x542b23)), lineWidth: 0.98)
        g.stroke(shell, with: .color(sea(0xffddab)), lineWidth: 0.75)
        g.bead(peak, 1.7, sea(0xfff5ce))
    }
}
