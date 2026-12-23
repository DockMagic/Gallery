import SwiftUI

struct Mount {
    let r: CGRect
    let side: Bool
    let bar: CGSize
    let index: Int
    var wide: Bool { !side && r.width > 1.38*r.height }
    var compact: CGFloat { clamp((63-min(r.width,r.height))/18) }
    var unit: CGFloat {
        side ? min(1.36,r.width/71) : min(1.48,min(r.height,r.width)/63)
    }
    var canvas: CGRect {
        let whole = CGRect(origin:.zero,size:bar)
        return (side ? CGRect(x:0,y:r.minY-4.5,width:bar.width,height:r.height+9) :
                 CGRect(x:r.minX-7.5,y:0,width:r.width+15,height:bar.height)).intersection(whole)
    }
    var track: CGRect {
        if side {
            let y = min(2.55, max(-2.32,(r.height-61*unit)*0.38))
            return r.insetBy(dx:1.32,dy:y)
        }
        if wide {
            // Allow for the inner groove and its widest (polished) highlight.
            return r.insetBy(dx:-2.28,dy:min(3,5.45-0.585*rope))
        }
        return r.insetBy(dx:-3.06-compact,dy:-3.02-1.09*compact)
    }
    var radius: CGFloat {
        let bend = side ? min(6.05,7*unit) : (wide ? min(8,8*unit) : min(13,17*unit))
        return min(min(track.height,track.width)*0.36,bend)
    }
    var rope: CGFloat { wide ? min(5.0,5.3*unit) : (side ? min(5.6,6.2*unit) : 5.2*unit) }
    var stoneAngle: CGFloat { wide ? -6 : (side ? -45 : -34) }
    var bezelUnit: CGFloat {
        if wide { return min(0.86,unit) }
        return min(side ? 0.58 : 0.72,unit)
    }
    var stones: [CGPoint] {
        // Leave room for the rotated ellipse, its bezel and the offset shadow.
        let dx = side ? 2.42 : (wide ? min(13,12.5*unit) : 0.85)
        let dy: CGFloat = side ? 2.34 : (wide ? 1.1 : 0.85)
        return [point(r.minX+dx,r.minY+dy),point(r.maxX-dx,r.maxY-dy)]
    }
    var stoneSize: CGSize {
        if wide { return CGSize(width:min(22,22*unit),height:min(10.7,13.5*unit)) }
        if side { return CGSize(width:min(9.7,13*unit),height:min(7.8,12*unit)) }
        return CGSize(width:min(12.5,17*unit),height:min(10.5,14*unit))
    }
    func thickness(_ p: CGPoint) -> CGFloat {
        let edgeDistance = min(abs(p.y-track.minY),abs(p.y-track.maxY))
        if side {
            let narrow = min(rope,4.45, max(0.22, (track.minY-r.minY+2.18)*2))
            let bend = clamp(edgeDistance/(radius*0.76))
            let across = min(abs(p.x-track.minX),abs(p.x-track.maxX))
            let corner = clamp(min(across,edgeDistance)/(radius*0.2))
            let width = narrow+(rope-narrow)*bend
            return width - max(0,width-3.32)*corner
        }
        let short = wide ? min(rope,3.58) : 3.57-1.25*compact
        let long = wide ? rope : 4.54-2.27*compact
        let d = min(abs(p.x-track.minX),abs(p.x-track.maxX))
        let straight = short+(long-short)*clamp(d/(radius*0.85))
        // Roll back out to a full twist at the shoulders of a compact setting.
        let corner = clamp(min(d,edgeDistance)/(radius*0.28))
        return straight + (wide ? 0 : 1.94*corner)
    }
    // Continuous distance along straights and quarter circles, clockwise from the top.
    var length: CGFloat { 2*(track.width+track.height-4*radius)+2*CGFloat.pi*radius }
    func location(_ distance: CGFloat, _ out: CGFloat = 0) -> CGPoint {
        var t = distance.truncatingRemainder(dividingBy:length)
        if t < 0 { t += length }
        let lower = t >= length*0.5
        if lower { t -= length*0.5 }
        let a = radius
        let h = track.width-2*a
        let v = track.height-2*a
        let arc = a*CGFloat.pi/2
        let p: CGPoint
        if t < h { p = point(track.minX+a+t,track.minY-out) }
        else if t < h+arc {
            let angle = (t-h)/a
            p = point(track.maxX-a+(a+out)*sin(angle),track.minY+a-(a+out)*cos(angle))
        } else if t < h+arc+v {
            p = point(track.maxX+out,track.minY+a+t-h-arc)
        } else {
            let angle = (t-h-arc-v)/a
            p = point(track.maxX-a+(a+out)*cos(angle),track.maxY-a+(a+out)*sin(angle))
        }
        return lower ? point(2*r.midX-p.x,2*r.midY-p.y) : p
    }
}

struct Polish {
    var rect: CGRect
    var progress: CGFloat
    var reach: CGFloat { min(rect.width*0.23, max(16,rect.width*0.115)) }
    var front: CGFloat { rect.minX-reach + (rect.width+2*reach)*progress }
    func amount(_ p: CGPoint) -> CGFloat {
        if progress <= 0 { return 0 }
        if progress >= 1 { return 1 }
        let d = front-p.x+(p.y-rect.midY)*0.14
        let f = clamp(0.5+d/(1.55*reach))
        return f*f*(3-2*f)
    }
}

struct Satin: View {
    let m: Mount
    var body: some View {
        Canvas { g, _ in
            g.translateBy(x:-m.canvas.minX,y:-m.canvas.minY)
            let p = Path(roundedRect:m.track,cornerRadius:m.radius,style:.circular)
            let t = m.track
            let start = point(t.midX,t.minY), end = point(t.midX,t.maxY)
            g.fill(p,with:ramp([0xd4d3d1,0xf3f2ef,0xe8e7e3,0xd8d8d7,0xc5c6c8],start,end))
            var satin = g
            satin.clip(to:p)
            var rng = Hammer(state:UInt64(m.index+56))
            for n in 0..<Int(t.height*2) {
                let alpha = (rng.next()-0.5)*0.063
                satin.fill(Path(CGRect(x:t.minX,y:t.minY+CGFloat(n)/2,width:t.width,height:0.5)),
                           with:.color((alpha>0 ? Color.white : .black).opacity(abs(alpha))))
            }
        }
    }
}

struct Setting: View, Animatable {
    let m: Mount
    var progress: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(progress,pressure) }
        set { progress = newValue.first; pressure = newValue.second }
    }
    var polish: Polish { Polish(rect:m.track,progress:progress) }
    var body: some View {
        Canvas { g, _ in
            g.translateBy(x:-m.canvas.minX,y:-m.canvas.minY)
            guard m.unit > 0, m.radius > 0 else { return }
            drawRope(g)
            for (i,s) in m.stones.enumerated() {
                drawStone(g, center:s, tail:i==1)
            }
        }
    }

    func drawRope(_ g: GraphicsContext) {
        let length = m.length
        let turn = m.side ? min(9.85,10.35*m.unit) : 10.35*m.unit
        let count = max(8,Int((length/turn).rounded()))
        var rng = Hammer(state:UInt64(742+m.index))
        let weights = (0..<count).map { _ in 0.84+0.32*rng.next() }
        let scale = length/weights.reduce(0,+)
        var distance: CGFloat = 0
        var rim = Path(), inner = Path()
        let samples = count * (m.side ? 10 : 4)
        for j in 0..<samples {
            let d = length * CGFloat(j)/CGFloat(samples)
            let half = m.thickness(m.location(d))/2
            let a = m.location(d,half*1.14), b = m.location(d,-half*1.17)
            if j == 0 { rim.move(to:a); inner.move(to:b) }
            else { rim.addLine(to:a); inner.addLine(to:b) }
        }
        rim.closeSubpath()
        inner.closeSubpath()
        rim.addPath(inner)
        g.fill(rim,with:.color(metal(0x353337)),style:FillStyle(eoFill:true))
        g.stroke(inner,with:.color(metal(0x939194)),lineWidth:0.54)
        // Long turns can cut across a tight bend. Seat them in the curved groove.
        var strands = g
        if m.side { strands.clip(to:rim,style:FillStyle(eoFill:true)) }
        for w in weights {
            let pitch = w*scale
            let center = m.location(distance+pitch/2)
            let lit = polish.amount(center)
            func foot(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                let a = distance+x*pitch
                return m.location(a,y*m.thickness(m.location(a)))
            }
            // An S cut on each side of the strand rolls into the next turn.
            var coil = Path()
            let slope = 0.2 + 0.15*rng.next()
            coil.move(to:foot(-slope,-0.37))
            coil.addCurve(to:foot(slope,0.39),control1:foot(0.09,-0.42),control2:foot(-0.12,0.27))
            coil.addQuadCurve(to:foot(0.94+slope,0.39),control:foot(0.7,0.72))
            coil.addCurve(to:foot(0.94-slope,-0.37),control1:foot(0.83,0.27),control2:foot(1.03,-0.42))
            coil.addQuadCurve(to:foot(-slope,-0.37),control:foot(0.24,-0.72))
            coil.closeSubpath()
            let a = foot(0.21,0.3), b = foot(0.76,-0.31)
            let dark = [0x4f4d4e,0x919090,0xdad7cf,0xb7b2ae,0x95928e,0x625f61,0x464448]
            let clean = [0x788492,0xc8d3dd,0xf2faff,0xffffff,0xf9faf5,0xcad8de,0x9da9b1]
            strands.fill(coil,with:ramp(dark,a,b))
            if lit > 0 {
                var bright = strands
                bright.opacity = lit
                bright.fill(coil,with:ramp(clean,a,b))
            }
            let tone = Gradient(colors:[.black.opacity(0.33-0.19*lit),.white.opacity(0.17),.clear,.black.opacity(0.36-0.21*lit)])
            strands.fill(coil,with:.linearGradient(tone,startPoint:foot(0.5,0.51),endPoint:foot(0.5,-0.51)))
            distance += pitch
        }
        if progress > 0 {
            let x = polish.front - 0.14*m.r.height*0.5
            let y = m.r.midY
            let bright = Gradient(colors:[.white.opacity(0.59),.clear])
            let edge = GraphicsContext.Shading.linearGradient(bright,startPoint:point(x-polish.reach,y),endPoint:point(x+polish.reach,y))
            g.stroke(inner,with:edge,lineWidth:0.61)
        }
        if progress > 0 && progress < 1 {
            var light = g
            light.clip(to:rim,style:FillStyle(eoFill:true))
            let x = polish.front
            let l = polish.reach
            let y = m.r.midY
            let shine = Gradient(colors:[.clear,.white.opacity(0.22),.white.opacity(0.65),.white.opacity(0.32),.clear])
            light.fill(Path(m.canvas),with:.linearGradient(shine,startPoint:point(x-l,y+0.14*l),endPoint:point(x+l,y-0.14*l)))
        }
        if pressure > 0 {
            g.stroke(inner,with:.color(.black.opacity(pressure*0.64)),lineWidth:0.54)
            g.fill(rim,with:.color(.black.opacity(pressure*0.24)),style:FillStyle(eoFill:true))
        }
    }
}
