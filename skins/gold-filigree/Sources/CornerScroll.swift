import SwiftUI

// Local origin is the outside edge of the bar above the start of the
// plaque. Mirror this corner into the other three positions.
struct CornerScroll {
    let turn, lift, progress, gauge, radius, rim: CGFloat
    let center, root, branch: P

    init(plate:Setting, order:Int, seed:Int, phase:CGFloat, press:CGFloat) {
        progress = unit((phase-CGFloat(order)*0.18)/0.46)
        lift = smooth(progress)*(1-0.9*press)
        let r = plate.radius
        let v = variation(seed)
        rim = r
        let scale = min(1.18,r/33)
        gauge = 1.1+scale*1.04
        radius = (5.65+0.3*v+0.45*lift-0.5*press)*scale + 0.77*unit((r-26)/7)
        center = P(x:radius+0.65-1.1*lift, y:radius+2.2-0.46*lift)
        turn = (2.12+0.055*v-0.84*lift+0.28*press)*CGFloat.pi
        root = P(x:r*(1-cos(0.33)),y:plate.face.minY+r*(1-sin(0.33)))
        branch = P(x:r*(1-sin(0.29)),y:plate.face.minY+r*(1-cos(0.29)))
    }

    func sample(_ t:CGFloat) -> P {
        let a = turn*t
        let d = radius*(1-(0.91-0.58*lift)*pow(t,1.55))
        // Flatten the inner shoulder along the rim as the loop opens.
        let x = center.x-d*cos(a) - 0.72*radius*t*t*t*lift
        let y = center.y-d*sin(a)
        let bias = max(0,x+y-(rim*0.54-0.7+1.85*unit((rim-26)/7)))*0.48
        return P(x:x-bias,y:y-bias)
    }

    var tendril: Path {
        var p = Path()
        let scale = rim/33
        p.move(to:branch)
        p.addCurve(to:P(x:16.8*scale,y:2.0),control1:P(x:branch.x-2,y:2.0),
                   control2:P(x:18*scale,y:2.0))
        p.addCurve(to:P(x:13.8*scale,y:4.75*scale),
                   control1:P(x:13.6*scale,y:2.0),
                   control2:P(x:11.7*scale,y:4.9*scale))
        return p.trimmedPath(from:0,to:lift)
    }

    func draw(_ g:inout GC) {
        var p = Path()
        p.move(to:root)
        p.addCurve(to:sample(0),control1:P(x:root.x-1.7,y:root.y-3),
                   control2:P(x:sample(0).x,y:center.y+radius*0.88))
        for i in 1...44 { p.addLine(to:sample(CGFloat(i)/44)) }
        wire(&g,p,gauge,lift)
        granule(&g,sample(1),gauge*1.08)
        if lift > 0 {
            let tip = tendril
            wire(&g,tip,gauge*0.83,lift)
            if let end = tip.currentPoint { granule(&g,end,gauge*0.69) }
        }
        if progress > 0 && progress < 1 {
            let head = 1.36*progress
            let light = p.trimmedPath(from:max(0,head-0.36),to:min(1,head))
            line(&g,light,gauge*0.89,.color(metal(0xfffda2)))
        }
    }
}
