import SwiftUI

extension Setting {
    func drawStone(_ context: GraphicsContext, center: CGPoint, tail: Bool) {
        var g = context
        let lit = polish.amount(center)
        let rx = m.stoneSize.width/2
        let ry = m.stoneSize.height/2
        let sign: CGFloat = tail ? 1 : -1
        let u = m.bezelUnit
        g.translateBy(x:center.x,y:center.y)
        // Flare the solder joint out into the stock of the cuff.
        let reach = m.side ? (tail ? m.bar.width-center.x : center.x) : (tail ? m.bar.height-center.y : center.y)
        let stop = max(0,reach-1.5)
        if stop > ry*0.65 {
            var link = context
            let profile = CuffProfile(w:m.side ? m.bar.height : m.bar.width,
                                      h:m.side ? m.bar.width : m.bar.height,side:m.side)
            link.clip(to:profile.solderLimit)
            link.translateBy(x:center.x,y:center.y)
            if m.side { link.rotate(by:.degrees(-90)) }
            let flare: CGFloat = m.wide ? 2.04 : (m.side ? 1.08 : 1.15)
            link.scaleBy(x:u*flare,y:sign)
            var strap = Path()
            strap.move(to:point(-5.3,0))
            strap.addLine(to:point(-4.4,stop*0.55))
            strap.addQuadCurve(to:point(-6.7,stop),control:point(-4.3,stop*0.92))
            strap.addLine(to:point(6.7,stop))
            strap.addQuadCurve(to:point(4.4,stop*0.55),control:point(4.3,stop*0.92))
            strap.addLine(to:point(5.3,0))
            strap.closeSubpath()
            link.stroke(strap,with:.color(metal(0x292729)),lineWidth:1.1)
            link.fill(strap,with:ramp([0x424145,0xb9b7b0,0xe2ded7,0x848187,0x49474d,0xb2b0aa],point(-5,0),point(5,0)))
        }
        g.rotate(by:.degrees(m.stoneAngle))
        let a = point(-rx*0.5,-ry), b = point(rx*0.48,ry)
        g.fill(oval(point(0,0.32),rx+0.65,ry+0.65),with:.color(metal(0x28272a)))
        g.fill(oval(.zero,rx,ry),with:ramp([0xfaf6e8,0xb8b6b3,0x68666a,0xf5f4ea,0x747378,0x39383d],a,b))
        g.fill(oval(.zero,rx-1.25*u,ry-1.25*u),with:ramp([0x161619,0x313237,0x727371,0xe4e3db],a,b))
        let x = (rx-1.92*u)*(1-0.18*pressure)
        let y = (ry-1.92*u)*(1-0.23*pressure)
        let dome = oval(.zero,x,y)
        let source = point(-x*0.24,-y*0.36)
        g.fill(dome,with:.radialGradient(Gradient(colors:[0x96efe0,0x44cfc3,0x15a9a9,0x04676e].map(metal)),center:source,startRadius:0,endRadius:x*1.22))
        var glaze = g
        glaze.opacity = lit
        glaze.fill(dome,with:.radialGradient(Gradient(colors:[0x14ced2,0x008e9e,0x005a75,0x002938].map(metal)),center:source,startRadius:0,endRadius:x*1.03))
        g.clip(to:dome)
        var rng = Hammer(state:UInt64(m.index*523+(tail ? 352 : 471)))
        var veins = Path()
        for k in 0...1 {
            let offset = x*(rng.next()*0.25+0.39)*(k==0 ? -1 : 1)
            var p = point(offset,-y)
            veins.move(to:p)
            for j in 1...8 {
                p = point(p.x+(rng.next()-0.49)*x*0.46,-y+y*CGFloat(j)*0.25)
                veins.addLine(to:p)
                if j == 5 {
                    veins.addLine(to:point(p.x+x*0.23,p.y-y*0.04))
                    veins.addLine(to:point(p.x+x*0.44,p.y-y*0.4))
                    veins.move(to:p)
                }
            }
        }
        g.stroke(veins,with:.color(metal(0x123b39).opacity(0.84)),lineWidth:u*0.74)
        g.stroke(dome,with:.color(metal(0x0c3336).opacity(0.67)),lineWidth:1.22*u)
        g.fill(oval(point((-0.34+0.46*lit)*x,-0.45*y),x*(0.21+0.22*lit),y*(0.16+0.083*lit)),
               with:.color(.white.opacity(0.59+lit*0.37)))
        g.fill(oval(point(0.08*x,0.69*y),x*0.46,y*0.1),with:.color(.cyan.opacity(0.24+lit*0.53)))
    }
}
