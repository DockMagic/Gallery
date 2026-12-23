import SwiftUI

enum Enamel {
    case black, red, yellow
    var body: Color {
        switch self {
        case .black: return Color(red:0.065,green:0.052,blue:0.049)
        case .red: return Color(red:0.91,green:0.085,blue:0.023)
        case .yellow: return Color(red:1,green:0.73,blue:0.012)
        }
    }
    var edge: Color {
        switch self {
        case .black: return Color(white:0.014)
        case .red: return Color(red:0.48,green:0.025,blue:0.008)
        case .yellow: return Color(red:0.76,green:0.39,blue:0.012)
        }
    }
}

extension Pour {
    // A variable-width ribbon, offset toward the light for the reflected strip.
    func paint(_ g: inout GraphicsContext, _ pigment: Enamel, wet: CGFloat = 0.62, tip: Bool = false, pressure: CGFloat = 0) {
        guard samples.count > 1 else { return }
        // Keep each fork synchronized with the tip, even on a partial lap.
        var fork = Pour()
        for s in samples {
            if let offset = s.branch {
                fork.line(s.p+offset,0.36+0.085*offset.length)
            } else if !fork.samples.isEmpty {
                fork.paint(&g,pigment,wet:wet*0.4)
                fork = Pour()
            }
        }
        if fork.samples.count > 1 { fork.paint(&g,pigment,wet:wet*0.4) }
        var left = [CGPoint](), right = [CGPoint]()
        var shine = Path(), glint = Path()
        var reflecting = false
        var endRadius: CGFloat = 0
        let fresh = pigment == .red && wet > 0 && (samples.last?.time ?? 0)>0
        for (i,s) in samples.enumerated() {
            let v = samples[min(samples.count-1,i+1)].p - samples[max(0,i-1)].p
            let n = CGPoint(x:-v.y,y:v.x)*(1/max(0.001,v.length))
            let remaining = length - s.distance
            let pool = tip ? max(0,1-abs(remaining-3)/10) : 0
            let wave = max(0,1-abs(remaining-32*pressure)/21)*pressure
            let extra = (fresh ? 0.64*wet : 0) + pool*1.65 + pressure*0.5 + wave*1.05
            let rad = min(s.limit,s.radius+extra)
            endRadius = rad
            left.append(s.p+n*rad)
            right.append(s.p-n*rad)
            let light = s.p + CGPoint(x:-0.28,y:-0.5)*rad
            if i == 0 { shine.move(to:light) } else { shine.addLine(to:light) }
            let d = s.distance
            if sin(d*0.29) + cos(d*0.13) + 0.36*sin(d*0.81) > 0.65 && rad > 1.55 {
                if reflecting { glint.addLine(to:light) } else { glint.move(to:light) }
                reflecting = true
            } else { reflecting = false }
        }
        var band = Path()
        band.addLines(left)
        for p in right.reversed() { band.addLine(to:p) }
        band.closeSubpath()
        var head = Path()
        if let s = samples.last, tip {
            head.addEllipse(in:CGRect(x:s.p.x-endRadius,y:s.p.y-endRadius,width:endRadius*2,height:endRadius*2))
        }
        func layer(_ dx: CGFloat, _ dy: CGFloat, _ color: Color) {
            g.fill(band.offsetBy(dx:dx,dy:dy),with:.color(color))
            if tip { g.fill(head.offsetBy(dx:dx,dy:dy),with:.color(color)) }
        }
        layer(0.28,0.85,Color(red:0.23,green:0.13,blue:0.045).opacity(0.28))
        layer(0.11,0.34,pigment.edge)
        layer(0,0,pigment.body)
        if wet > 0 {
            var sheen = g
            sheen.clip(to:band)
            sheen.stroke(shine,with:.color(.white.opacity(0.21*wet)),lineWidth:1.22)
            sheen.stroke(glint,with:.color(.white.opacity(0.82*wet)),style:StrokeStyle(lineWidth:fresh ? 1.18 : 0.82,lineCap:.round))
            if tip, let s = samples.last {
                let spot = CGRect(x:s.p.x-endRadius*0.64,y:s.p.y-endRadius*0.6,width:endRadius*0.88,height:endRadius*0.44)
                g.fill(Path(ellipseIn:spot),with:.color(.white.opacity(0.93*wet)))
            }
        }
    }
}
