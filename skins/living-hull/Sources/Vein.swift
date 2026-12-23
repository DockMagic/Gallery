import SwiftUI

/// A fork lives in a single strip on one rib. Both paths use the same depth
/// parameter, and the daughter separates only toward the far side of the strip.
struct Vein {
    let root: CGPoint
    let bend: CGPoint
    let tip: CGPoint
    let fork: CGFloat
    let separation: CGPoint
    let vertical: Bool
    let delay: CGFloat

    func position(_ t: CGFloat, daughter: Bool) -> CGPoint {
        let u = 1 - t
        var along = u*u*root.x + 2*u*t*bend.x + t*t*tip.x
        var depth = u*u*root.y + 2*u*t*bend.y + t*t*tip.y
        if daughter {
            let d = max(0, (t-fork)/(1-fork))
            let divergence = d*(1.52-0.52*d)
            along += separation.x * divergence
            depth += separation.y * divergence
        }
        return vertical ? point(depth,along) : point(along,depth)
    }

    // The growing ends are pointed at every phase. Keep widths in screen points.
    func strand(front: CGFloat, daughter: Bool, width: CGFloat) -> Path {
        let start = daughter ? fork : 0
        guard front > start else { return Path() }
        var outline = Path()
        var back = [CGPoint]()
        for i in 0...8 {
            let f = CGFloat(i)/8
            let t = start + (front-start)*f
            let p = position(t,daughter:daughter)
            let before = position(max(start,t-0.01),daughter:daughter)
            let after = position(min(1,t+0.01),daughter:daughter)
            let dx = after.x-before.x, dy = after.y-before.y
            let taper = (1 - f*f*0.74) * (daughter ? 0.90 : 1)
            let k = width * 0.5 * taper / max(0.0001,hypot(dx,dy))
            let edge = point(p.x-dy*k,p.y+dx*k)
            if i == 0 { outline.move(to:edge) } else { outline.addLine(to:edge) }
            back.append(point(p.x+dy*k,p.y-dx*k))
        }
        for p in back.reversed() { outline.addLine(to:p) }
        outline.closeSubpath()
        return outline
    }

    static func network(w: CGFloat, h: CGFloat, scale s: CGFloat, wide: Bool,
                        side: Bool, compact: Bool, variation v: CGFloat,
                        motion m: Aperture) -> [Vein] {
        let unit = min(s,w/19,h/19)
        var veins = [Vein]()
        if wide {
            // The first fan arches over the corner. The others lean toward
            // that corner in disjoint, uneven intervals along the long ribs.
            let depth = (8.55-0.7*m.lift)*unit
            let joint = min(w*0.42,(17+v*3)*unit)
            veins.append(Vein(root:point(joint,depth),bend:point(8*unit,depth+1.1*unit),
                              tip:point(2.3*unit,5.6*unit),fork:0.32,
                              separation:point(6.4*unit,-2.6*unit),vertical:false,delay:0))
            let room = w-joint-1.3*unit
            let count = max(1,Int((room/(19*unit)).rounded()))
            let pitch = room/CGFloat(count)
            var lo = joint
            for i in 0..<count {
                let seed = (v + CGFloat(i)*0.618).truncatingRemainder(dividingBy:1)
                let bias = i+1 == count ? 0 : (seed-0.5)*0.50
                let hi = joint+pitch*(CGFloat(i+1)+bias)
                let width = hi-lo
                let start = hi-width*0.04
                let end = lo+width*0.04
                let outer = (3.36+0.95*seed)*unit
                let bend = point(lo+width*(0.30+0.32*seed),depth-(0.3+seed*0.65)*unit)
                veins.append(Vein(root:point(start,depth),bend:bend,
                                  tip:point(end,outer),fork:0.22+seed*0.22,
                                  separation:point(width*(0.29+seed*0.15),-1.46*unit),
                                  vertical:false,delay:0.16*seed))
                lo = hi
            }
        } else {
            // Wrap around the short edge first. These branches have identical
            // heights at every step and separate toward the outside of the rib.
            let shoulder = min(w*0.46,10.8*unit)
            let start = min(h-1.8*unit,h*(0.78+v*0.13))
            let reach = (compact ? 4.4 : 4.1)*unit
            veins.append(Vein(root:point(start,(side ? 4.4 : 1.45)*unit),
                              bend:point(7.5*unit,(side ? 3.4 : 1.4)*unit),
                              tip:point(reach,shoulder),fork:0.20+0.12*v,
                              separation:point(0,-(side ? 6.45 : 4.8)*unit),vertical:true,delay:0))
            if !compact {
                veins.append(Vein(root:point(w-2.7*unit,5.2*unit),
                                  bend:point(w*0.69,4.9*unit),
                                  tip:point(shoulder+1.3*unit,2.0*unit),fork:0.27,
                                  separation:point(4.9*unit,-1.02*unit),vertical:false,delay:0.12*v))
            }
        }
        return veins
    }

    static func illuminate(_ g: inout GraphicsContext, _ veins: [Vein], motion: Aperture) {
        // All ribs start at the membrane. A small timing offset breaks up the wave.
        let strength = min(1, motion.spread*4) * (1-0.23*motion.push)
        var glow = Path(), core = Path()
        for vein in veins {
            let t = max(0,(motion.spread-vein.delay)/(1-vein.delay))
            let front = (1-(1-t)*(1-t)*(1-t))*0.88+t*0.12
            for daughter in [false,true] {
                glow.addPath(vein.strand(front:front,daughter:daughter,width:2.05))
                core.addPath(vein.strand(front:front,daughter:daughter,width:0.63))
            }
        }
        g.stroke(glow,with:.color(nacre(0x002a36).opacity(0.18*strength)),style:StrokeStyle(lineWidth:0.9,lineJoin:.round))
        g.fill(glow,with:.color(nacre(0x05ffdf).opacity(0.51*strength)))
        g.fill(core,with:.color(nacre(0xbdffee).opacity(strength)))
    }
}
