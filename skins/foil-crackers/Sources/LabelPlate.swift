import SwiftUI

struct Snap {
    let progress: CGFloat
    var pull: CGFloat {
        let t = progress
        if t < 0.3 { return 5 * pow(t/0.3, 1.5) }
        if t < 0.4 { return 5 + 3 * (1 - pow(1-(t-0.3)*10,2)) }
        if t < 0.52 { return 8 }
        let v = min(1,(t-0.52)/0.48)
        return 8 * (1-v*v*(3-2*v))
    }
    var burst: CGFloat { min(1,max(0,(progress-0.34)/0.6)) }
}

struct LabelPlate: View {
    let rect: CGRect
    let side: Bool
    let index: Int
    let hover, down, preview, animate: Bool
    @State private var phase: CGFloat = 0
    @State private var squeeze: CGFloat = 0

    func trigger() {
        if hover && animate && !preview && phase == 0 {
            withAnimation(.linear(duration: 1), completionCriteria: .removed) {
                phase = 1
            } completion: {
                phase = 0
            }
        }
    }

    var body: some View {
        Paper(size: rect.size, side: side, seed: index,
              phase: preview && hover ? 0.51 : animate ? phase : 0,
              press: preview || !animate ? (down ? 1 : 0) : squeeze,
              held: hover && !animate && !preview)
        .onAppear { trigger(); squeeze = down ? 1 : 0 }
        .onChange(of:hover) { _, active in if active { trigger() } }
        .onChange(of:animate) { _, active in if !active { phase = 0 } }
        .onChange(of:down) { _, value in
            withAnimation(animate ? .easeInOut(duration:value ? 0.13 : 0.25) : nil) {
                squeeze = value ? 1 : 0
            }
        }
    }
}

struct Paper: View, Animatable {
    let size: CGSize
    let side: Bool
    let seed: Int
    var phase, press: CGFloat
    let held: Bool
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(phase,press) }
        set { phase = newValue.first; press = newValue.second }
    }
    var turned: Bool { side && size.height > size.width*1.04 }
    var w: CGFloat { turned ? size.height : size.width }
    var h: CGFloat { turned ? size.width : size.height }
    var compact: Bool { side ? size.height < size.width*0.86 : w <= h*1.16 }
    var scale: CGFloat { min(1.24, h/65) }
    var lift: CGFloat { (held ? 6 : Snap(progress:phase).pull) * (1-press) - 4*press }
    var margin: CGFloat {
        if compact { return min(side ? -2.5 : -0.65, h*0.14-9.0) }
        return (side ? (turned ? 4.05 : 7.2) : 9.5) * scale
    }
    var depth: CGFloat { (side ? 4.9 : 4.0) * scale }
    var base: CGFloat { (side ? (turned ? 2.55 : 1.95) : -2.95) * scale }

    // The two ends open further at their shoulders than at the text baseline.
    func cut(_ t: CGFloat, valley: Bool) -> CGFloat {
        let reach = abs(2*t-1)
        let crown = max(0,(reach-0.64)/0.36)
        let gap: CGFloat = side ? (turned ? -0.6 : -1.2) : -4.2
        let tooth = valley ? depth : 0
        var x = base + tooth
        var bound = CGFloat.greatestFiniteMagnitude
        if compact {
            let radius = min(w,h)*0.36 + 9.6
            let y = (h/2-margin)*reach
            bound = w/2 - sqrt(max(0,radius*radius - y*y))
            x = min(x + 9*reach*reach,bound - (valley ? 0 : depth*0.65))
        } else {
            x += (side ? 5.4 : 9.4)*crown*crown*scale
        }
        let travel = side ? 0.5 : 0.23
        let tip = t < 0.5 ? 1.0 : -0.65
        let offset = max(0,lift)*(travel + crown*(tip-travel)) - press*crown*4
        if !compact && !side {
            bound = 0.8 + 6.6 * min(1, pow(scale,4)) * crown*crown*crown
        } else if !compact && !turned {
            bound = 7.8 + 2 * crown*crown
        }
        return max(gap,min(x - offset,bound))
    }

    var perimeter: Path {
        let count = max(3,Int(((h-2*margin)/(side ? 12.5 : 11)).rounded()))
        var points: [CGPoint] = []
        for end in 0...1 {
            for i in 0...(2*count) {
                let t = CGFloat(i)/CGFloat(2*count)
                let x = cut(t, valley:i%2==1)
                let y = margin + t*(h-2*margin)
                points.append(CGPoint(x:end==0 ? x : w-x, y:end==0 ? y : h-y))
            }
        }
        return polygon(points)
    }

    var body: some View {
        Canvas { g, _ in
            g.translateBy(x:12,y:12)
            if turned { g.concatenate(.init(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            for end in 0...1 {
                var e = g
                if end == 1 { e.translateBy(x:w,y:0); e.scaleBy(x:-1,y:1) }
                for lower in [true,false] {
                    var f = e
                    if lower { f.translateBy(x:0,y:h); f.scaleBy(x:1,y:-1) }
                    pleat(&f, reverse:lower, end:end)
                }
            }
            let p = perimeter
            let finish = CGPoint(x:w*0.22,y:h)
            let stroke = StrokeStyle(lineWidth:2.3, lineJoin:.round)
            var shadow = g
            shadow.translateBy(x:0.35,y:1.45)
            shadow.stroke(p,with:.color(tone(0x001e13).opacity(0.75)),style:stroke)
            g.stroke(p,with:.color(tone(0x66370c)),style:stroke)
            g.fill(p,with:.color(tone(0xfffef9)))
            g.stroke(p,with:sheen(gilt,.zero,finish),style:.init(lineWidth:1.75,lineJoin:.round))
            for end in 0...1 {
                var e = g
                if end == 1 { e.translateBy(x:w,y:0); e.scaleBy(x:-1,y:1) }
                flecks(&e, end)
            }
        }
    }

    var rail: CGFloat { side ? (turned ? -2.2 : -1.1) : -4.6 }
    var outerEdge: CGFloat { side ? (turned ? -0.8 : -2.1) : -4.1 }
    var twist: CGFloat { (max(0,lift)/8 * 22 - press*18) * .pi/180 }
    var fanWidth: CGFloat { min(w*0.36, (side ? 23 : 29)*scale) }
    var fanStart: CGFloat { outerEdge + 8.8 - lift }

    func lip(_ i: Int, reverse: Bool, end: Int) -> CGPoint {
        let skew = CGFloat((seed+end+(reverse ? 1 : 0))%3)*0.035
        let u: CGFloat = [0,0.32+skew,0.70-skew,1][i]
        let angle = (reverse != (end == 1)) ? twist : -twist
        let rise = (u-0.5)*fanWidth*sin(angle)
        let x = fanStart + u*fanWidth*cos(angle)
        let crimp: CGFloat = i%2 == 0 ? 0 : (i == 1 ? 2.3 : 1.5)
        let tucked = max(0,1-max(0,lift)/8-press)
        let inset = min(6.8,max(1.4,(margin-rail)*0.58))*tucked
        return CGPoint(x:x,y:rail + 0.45 + inset + crimp + max(0, rise + abs(sin(angle))*2))
    }

    func pleat(_ g: inout GraphicsContext, reverse: Bool, end: Int) {
        let open = max(0,lift)/8
        let tense = max(open, press)
        let edge = outerEdge
        // The leading ribbon takes the place of the resting fold. Leave the
        // silhouette open at the waist when the label is drawn over the tie.
        if seed == 0 && end == 0 && (!side || turned) {
            let reach = side ? 14.5 : 34
            let left = reach-(side ? 3 : 5)*tense
            g.clip(to:polygon([CGPoint(x:side ? edge+4 : 13,y:margin+6),
                               CGPoint(x:left,y:rail),CGPoint(x:w,y:rail),
                               CGPoint(x:w,y:h),CGPoint(x:edge,y:h)]))
        }
        let bottom = min(h*0.43, max(12,margin+13))
        let root = edge+1+(reverse ? 1 : -1)*sin(twist)*4
        let cuff = min(fanWidth*0.43,12)
        let lining = (side ? 4.4 : 5.7)*tense
        for i in 0..<3 {
            let a = lip(i,reverse:reverse,end:end)
            let b = lip(i+1,reverse:reverse,end:end)
            let u = CGFloat(i)/3
            let d = CGPoint(x:root+cuff*u,y:bottom)
            let c = CGPoint(x:d.x+cuff/3,y:bottom)
            let ratio: CGFloat = i%2 == 0 ? 0.38 : 0.63
            let ridge = CGPoint(x:a.x+(b.x-a.x)*ratio,y:a.y+(b.y-a.y)*ratio)
            let foot = CGPoint(x:d.x+(c.x-d.x)*(1-ratio),y:bottom)
            let border = polygon([a,b,c,d])
            g.fill(border,with:.color(tone(0x00261c)))
            // A narrow folded hem, visible only along the released rim.
            let inset = i%2 == 0 ? lining : lining*0.68
            let aa = CGPoint(x:a.x+(d.x-a.x)*inset/max(8,bottom-a.y), y:a.y+inset)
            let bb = CGPoint(x:b.x+(c.x-b.x)*inset/max(8,bottom-b.y), y:b.y+inset)
            let peak = CGPoint(x:ridge.x+(foot.x-ridge.x)*inset/max(8,bottom-ridge.y),
                               y:ridge.y+inset*0.72)
            if inset > 0 {
                g.fill(polygon([a,b,bb,peak,aa]),
                       with:sheen([0xb7690c,0xffdd5b,0xfff5aa,0xf8ac1f,0x864412],a,b))
            }
            let mid = CGPoint(x:(peak.x+foot.x)/2, y:(peak.y+foot.y)/2)
            let left = CGPoint(x:(aa.x+d.x)/2,y:(aa.y+d.y)/2)
            let right = CGPoint(x:(bb.x+c.x)/2,y:(bb.y+c.y)/2)
            g.fill(polygon([aa,peak,foot,d]),with:sheen([0x003527,0x00975d,0x58ffc0],left,mid))
            g.fill(polygon([peak,bb,c,foot]),with:sheen([0x12d783,0x006139,0x00281c],mid,right))
            g.fill(polygon([aa,peak,foot]),with:.color(.white.opacity(0.03+0.66*open)))
            g.fill(polygon([foot,bb,c]),with:.color(tone(0x001e12).opacity(0.50)))
            if tense > 0 {
                let lipEdge = CGPoint(x:bb.x, y:bb.y+1.4*tense)
                g.fill(polygon([peak,bb,lipEdge,foot]),with:.color(tone(0x002b1e).opacity(0.46*tense)))
            }
        }
    }

    func flecks(_ g: inout GraphicsContext, _ end: Int) {
        let t = Snap(progress:phase).burst
        guard t>0 && t<1 && !held && press<1 else {return}
        let long = w > h*1.6 && w >= 118
        let number = long && !compact ? 3 : 2
        for j in 0..<number {
            var f = g
            let lower = (j+end)%2 == 1
            if lower { f.translateBy(x:0,y:h); f.scaleBy(x:1,y:-1) }
            let k = CGFloat(j)
            let x = min(w*0.32,27) + (long ? 6*k : 0) + t*(10+3*k)
            let y = margin*0.5 + (1 - 2*sin(t * .pi))*(side ? 0.9 : 2.4) + k*0.26
            let spin = (t*(1.6+k*0.5)+0.23*k+0.38*CGFloat(end)) * .pi
            var s = min(1,min(t*9,(1-t)*5)) * (1-press)
            if compact {
                f.translateBy(x:side ? 1.3 : -2.15,y:2.8+10*t)
                s *= side ? 0.73 : 0.6
            } else {
                f.translateBy(x:!long && end == 1 ? w*0.42 - t*11 : x,y:y)
                s *= min(1, (margin + (side ? 1.3 : 4.6))/9)
            }
            f.rotate(by:.radians(spin))
            f.scaleBy(x:s,y:s*(0.57+0.43*abs(cos(spin))))
            let chip = polygon([.init(x:-3.8,y:-2.3),.init(x:2.8,y:-2.7),.init(x:3.7,y:2.1),.init(x:-2.8,y:2.5)])
            f.stroke(chip,with:.color(tone(0x5a3305)),lineWidth:1.25)
            f.fill(chip,with:sheen([0xff9c0d,0xffed58,0xfffdb7,0xffac11],.init(x:-2,y:-2),.init(x:2,y:1)))
        }
    }
}
