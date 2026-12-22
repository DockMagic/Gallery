import DockMagicKit
import SwiftUI

extension Chart {
    static func tilt(_ index: Int, _ time: Double) -> Double {
        let sign = index%2 == 0 ? 1.0 : -1.0
        return sign * (30 + 16 * sin(time * 0.25 + Double(index)*2.2))
    }

    func antenna(_ context: GraphicsContext, site: CGRect, index: Int, time: Double, c: SkinContext) {
        var g = context
        g.translateBy(x:site.midX, y:site.midY)
        if c.edge == .left { g.rotate(by:.degrees(-90)) }
        if c.edge == .right {
            g.scaleBy(x:1,y:-1)
            g.rotate(by:.degrees(-90))
        }
        let size = site.width
        g.scaleBy(x:size/20, y:size/20)
        let metal = GraphicsContext.Shading.color(Atlas.gold)
        var mount = Path()
        mount.rule(-6,8.6,6,8.6)
        mount.rule(-3.6,8.6,0,1.5)
        mount.rule(3.6,8.6,0,1.5)
        g.stroke(mount,with:metal,lineWidth:size < 14 ? 2.1 : 1.65)
        g.translateBy(x:0,y:2)
        g.rotate(by:.degrees(Self.tilt(index,time)))
        var bowl = Path()
        bowl.move(to:CGPoint(x:-8.1,y:-4.8))
        bowl.addQuadCurve(to:CGPoint(x:8.1,y:-4.8),control:CGPoint(x:0,y:6.8))
        bowl.closeSubpath()
        g.fill(bowl,with:metal)
        var arms = Path()
        arms.rule(-6.6,-4.8,0,-10.2)
        arms.rule(6.6,-4.8,0,-10.2)
        g.stroke(arms,with:metal,lineWidth:size < 11 ? 1.42 : 0.95)
        g.fill(Path(ellipseIn:CGRect(x:-1.3,y:-11.5,width:2.6,height:2.6)),with:.color(Atlas.ivory))
    }

    static func amplitude(_ index: Int) -> Double {
        let carrier = Atlas.sample(index)*2-1
        let burst = pow(max(0,cos(Double(index)*0.073)),12)
        return carrier * (0.35+0.65*burst)
    }

    static let step = 1.65

    // Advance by a fraction of one sample, keeping every peak attached to its index.
    static func phase(_ time: Double) -> (first: Int, offset: Double) {
        let shift = time * 4.4 / step
        return (Int(floor(shift)), (shift - floor(shift)) * step)
    }

    func signal(_ g: inout GraphicsContext, time: Double) {
        let band = min(6,depth - (obstacles.map(\.maxY).max() ?? depth-6))
        guard band >= 1.5 else { return }
        let step = Self.step
        let (first, offset) = Self.phase(time)
        var trace = Path()
        for n in 0...Int(length/step)+2 {
            let y = depth - band * (0.47 + 0.39 * Self.amplitude(first+n))
            let p = CGPoint(x:Double(n)*step-offset,y:y)
            if n == 0 { trace.move(to:p) } else { trace.addLine(to:p) }
        }
        g.stroke(trace,with:.color(Atlas.blue.opacity(0.62)),lineWidth:0.86)
    }
}
