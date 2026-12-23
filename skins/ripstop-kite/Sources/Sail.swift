import SwiftUI

struct Gust {
    var lift, time, push: CGFloat
    var fill: CGFloat { lift * (1 - 0.8 * push) }
    var light: CGFloat { 0.08 + 0.84 * min(1, time / 1.1) }
    var envelope: CGFloat { fill * min(1, max(0, (1.6 - time) / 0.84)) }
    func ripple(_ u: CGFloat, lower: Bool) -> CGFloat {
        let offset: CGFloat = lower ? -0.9 : 0
        return 2 * envelope * sin(.pi * u) * sin(2 * .pi * (1.55 * u - 1.85 * time) + offset)
    }
}

struct Sail: View {
    let wing: Wing
    let offset: CGFloat
    let index: Int
    let width: CGFloat
    let wind: Gust
    var body: some View {
        Canvas { g, size in
            wing.orient(&g)
            let span = wing.side ? size.height : size.width
            let panel = Panel(span: span, chord: wing.chord, width: width, side: wing.side, index: index)
            panel.draw(&g, wind, offset:offset, trailing:wing.trailing)
        }
    }
}

struct Panel {
    let span, chord, width: CGFloat
    let side: Bool
    let index: Int

    var small: Bool { width < chord * (side ? 0.82 : 1.12) }
    var scale: CGFloat { min(1.2, chord / 77) }
    var margin: CGFloat { (span - width) * 0.5 }
    var end: CGFloat { small ? (side ? 0.14 : 3.0) : margin + (side ? 3.6 * scale : -0.8) }
    var seamWeight: CGFloat { small ? (side ? 0.46 : 0.52) : min(1,scale) }
    var dart: CGFloat { min(span * 0.235, (side ? 14 : 19) * scale) }
    var x0: CGFloat { end + dart }
    var x1: CGFloat { span - x0 }

    // Distances from the perimeter to the inside of the coloured hem.
    // The last bit of the ripple is taken up by the fold at full stretch.
    func edge(_ u: CGFloat, lower: Bool, wind: Gust) -> CGFloat {
        let anchor: CGFloat = side ? 9 : (small ? 9.2 : 10.7)
        let depth: CGFloat = side ? 0.35 : (small ? -3.95 : 4.6)
        let travel: CGFloat = small && !side ? 2.4 : (side ? 4.6 : 5)
        let arch = 4*u*(1-u)
        let d = anchor + (depth - travel * wind.fill) * arch
        let limit: CGFloat = side ? 3.15 : (small ? 3 : 7.2)
        return scale * max(limit, d + wind.ripple(u,lower:lower))
    }

    func endLift(_ wind: Gust) -> CGFloat {
        if side { return small ? 0 : 3.95 * scale * wind.fill }
        return (small ? 2.55 : 2.9) * wind.fill
    }

    func draw(_ g: inout G, _ wind: Gust, offset: CGFloat, trailing: TrailingEdge) {
        let count = max(26,Int((x1-x0)/1.8))
        let endY = (small ? 15 : (side ? 21 : 20)) * scale
        let lift = endLift(wind)
        var sail = Path()
        sail.move(to:point(end,endY))
        for lower in [false,true] {
            var seam = [CGPoint]()
            var roll = [CGFloat]()
            for j in 0...count {
                let u = CGFloat(lower ? count-j : j) / CGFloat(count)
                let x = x0 + (x1-x0)*u
                let border = lower ? trailing.border(at:x+offset) : 0.55
                let d = max(border+1.65,edge(u,lower:lower,wind:wind))
                // Lift a little of the binding onto the newly exposed rim.
                // Never cross the resting seam as the panel inflates.
                let rest = edge(u,lower:lower,wind:Gust(lift:0,time:1.6,push:0))
                let lip = min(1.7*scale*wind.fill,max(0,rest-d)*0.38)
                let p = point(x,lower ? chord-d-lip : d+lip)
                seam.append(p)
                sail.addLine(to:p)
                // Over the scallop the folded tape must narrow, even at
                // the deepest trough of the wave.
                let fold = 2.15 + 4.45*wind.fill - 0.7*wind.ripple(u,lower:lower)
                roll.append(lip + min(max(0,d-border-0.7),fold*scale))
            }
            binding(&g,seam:seam,roll:roll,tint:dye(index.isMultiple(of:2) == lower),lower:lower,wind:wind)
            let x = lower ? end : span-end
            let y = lower ? chord-endY : endY
            sail.addLine(to:point(x,y))
            sail.addQuadCurve(to:point(x,chord-y),control:point(x+(lower ? -2 : 2)*lift,chord/2))
        }
        sail.closeSubpath()
        g.fill(sail,with:.color(Color(red: 0.99,green: 0.998,blue: 1)))
        var face = g
        face.clip(to:sail)
        let seam = Color(red: 0.03,green: 0.25,blue: 0.34)
        // Two separate rows of thread, with white cloth left between them.
        let weight = seamWeight
        face.stroke(sail,with:.color(seam.opacity(0.55)),lineWidth:3.3*weight)
        face.stroke(sail,with:.color(.white),lineWidth:2.15*weight)
        face.stroke(sail,with:.color(ink.opacity(0.86)),lineWidth:1.1*weight)

        for lower in [false,true] {
            for far in [false,true] {
                var corner = g
                if far { corner.translateBy(x:span,y:0); corner.scaleBy(x:-1,y:1) }
                if lower { corner.translateBy(x:0,y:chord); corner.scaleBy(x:1,y:-1) }
                let d = edge(0,lower:lower,wind:wind)
                reinforcement(&corner,y:endY,d:d,tint:dye((far == lower) == index.isMultiple(of:2)))
            }
        }
    }

    func binding(_ g: inout G, seam: [CGPoint], roll: [CGFloat], tint: [Color], lower: Bool, wind: Gust) {
        let center = x0 + (x1-x0)*wind.light
        let reach = max(13,(x1-x0)*0.19)
        let light = ramp([.clear,tint[2].opacity(0.72),.white,tint[2].opacity(0.72),.clear],
                         point(center-reach,0),point(center+reach,0))
        func strip(_ fraction: CGFloat) -> Path {
            var path = Path()
            path.addLines(seam)
            for j in seam.indices.reversed() {
                let p = seam[j]
                path.addLine(to:point(p.x,p.y+(lower ? 1 : -1)*roll[j]*fraction))
            }
            path.closeSubpath()
            return path
        }
        let band = strip(1)
        g.fill(band,with:.color(ink.opacity(0.65)))
        g.fill(strip(0.85),with:.color(tint[0]))
        g.fill(strip(0.68),with:.color(tint[1]))
        g.fill(strip(0.48),with:.color(tint[2]))
        g.fill(strip(0.27),with:.color(tint[0]))
        if wind.fill > 0 {
            var gleam = g
            gleam.clip(to:band)
            gleam.opacity = wind.fill * 0.8
            Fabric.weave(&gleam,bounds:band.boundingRect,step:5.4,angle:lower ? 8 : -6)
            gleam.opacity = wind.envelope
            gleam.fill(band,with:light)
            gleam.opacity = wind.fill
            var piping = Path()
            piping.addLines(seam)
            gleam.stroke(piping,with:.color(ink.opacity(0.84)),lineWidth:1.9*scale)
        }
    }

    func reinforcement(_ g: inout G, y: CGFloat, d: CGFloat, tint: [Color]) {
        let a = point(max(0.6,end),y), b = point(x0,d)
        let top = max(2.25,d-3.35*scale)
        let c = point(end,top)
        var patch = Path()
        patch.move(to:a)
        patch.addLine(to:b)
        patch.addLine(to:point(x0,top))
        patch.addLine(to:c)
        patch.closeSubpath()
        g.fill(patch, with:ramp([tint[0],tint[1],tint[2]],c,point(end+dart*0.6,y)))
        var folded = g
        folded.clip(to:patch)
        Fabric.weave(&folded,bounds:patch.boundingRect,step:4.8,angle:12)
        g.stroke(line(a,b),with:.color(ink.opacity(0.68)),lineWidth:1.1)
        g.stroke(line(point(end,y-2.4),point(x0,d-2.4)),with:.color(.white.opacity(0.89)),lineWidth:1.15)
        let foot = point(end + dart*0.5,(y+d)*0.5)
        let root = point(max(2.55,end-3.5),top+0.5)
        let spar = line(root,foot)
        g.stroke(spar,with:.color(ink.opacity(0.4)),style:.init(lineWidth:4.0*scale,lineCap:.round))
        g.stroke(spar,with:.color(ink),style:.init(lineWidth:3.1*scale,lineCap:.round))
        g.translateBy(x:0,y:-0.5)
        g.stroke(spar,with:.color(.white.opacity(0.62)),lineWidth:0.95*scale)
    }
}
