import SwiftUI

extension Color {
    static func ink(_ h: Int) -> Color {
        Color(red:Double(h >> 16)/255, green:Double((h >> 8)&255)/255, blue:Double(h&255)/255)
    }
    static let ice = ink(0xe1f7ff), aqua = ink(0x75deff), amber = ink(0xffac4c), navy = ink(0x101e36)
}

extension V {
    var cg: CGPoint { CGPoint(x:x,y:y) }
    func circle(_ radius: Double) -> Path {
        Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
    }
}

extension GraphicsContext {
    func line(_ pts: [V], _ color: Color, _ width: Double, dash: [CGFloat] = []) {
        var p = Path()
        p.addLines(pts.map(\.cg))
        stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round,dash:dash))
    }

    func dot(_ p: V,_ r: Double,_ c: Color) { fill(p.circle(r),with:.color(c)) }
    func ring(_ p: V,_ r: Double,_ c: Color,_ width: Double) {
        stroke(p.circle(r),with:.color(c),lineWidth:width)
    }
    func gradient(_ p: Path, _ a: V, _ b: V, _ colors: [Int]) {
        fill(p,with:.linearGradient(Gradient(colors:colors.map(Color.ink)),startPoint:a.cg,endPoint:b.cg))
    }
    func ball(_ p: V,_ radius: Double, spin: Double = 0, blue: Bool = false) {
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:radius,y:radius)
        g.dot(V(0.05,0.18),1.07,.black.opacity(0.34))
        let shades = blue ? [0xffffff,0x92fff9,0x12c6c8,0x007299,0x092769] : [0xfffbd7,0xffcf54,0xff721c,0xeb3812,0x991726]
        g.fill(V().circle(1),with:.radialGradient(Gradient(colors:shades.map(Color.ink)),center:V(-0.38,-0.46).cg,startRadius:0,endRadius:1.56))
        g.ring(V(),0.965,blue ? .ice : .ink(0xffdda1),0.07)
        var s = g
        s.rotate(by:.radians(spin))
        var arc = Path()
        arc.addArc(center:.zero,radius:0.73,startAngle:.degrees(16),endAngle:.degrees(115),clockwise:false)
        s.stroke(arc,with:.color(.white.opacity(0.49)),style:StrokeStyle(lineWidth:0.12,lineCap:.round))
        g.dot(V(-0.32,-0.43),0.225,.white.opacity(0.96))
        g.dot(V(0.05,-0.61),0.084,.white.opacity(0.8))
    }

    func board(_ live: Bool) {
        let panel = Path(roundedRect:CGRect(x:0,y:0,width:32,height:19), cornerRadius:0.62)
        var g = self
        g.clip(to:panel)
        g.gradient(panel,V(0,0),V(9,21),live ? [0x895134,0x633421,0x3c211b] : [0x164c99,0x103f83,0x0d3169])
        if live {
            for i in 0..<8 {
                let x = Double(i)*4
                g.line([V(x,0),V(x,19)],.black.opacity(0.42),0.09)
                g.line([V(x+0.08,0),V(x+0.08,19)],.white.opacity(0.16),0.05)
                for j in 1...32 {
                    let seed = Double(i*32+j)
                    let a = x + Double(j)*0.12
                    let pts = (0...40).map { n -> V in
                        let y = Double(n)*0.5
                        return V(a+0.09*sin(y*0.62+x+a*0.4)+0.032*cos(seed+y*1.6),y)
                    }
                    g.line(pts,j%3 == 0 ? .white.opacity(0.06) : .black.opacity(0.09),0.02+0.018*abs(sin(seed)))
                }
            }
        } else {
            for x in 1...63 {
                let v = Double(x)/2
                let color = Color.aqua.opacity(x%8 == 0 ? 0.21 : x%2 == 0 ? 0.11 : 0.05)
                g.line([V(v,0),V(v,19)],color,0.036)
                if v<19 { g.line([V(0,v),V(32,v)],color,0.036) }
            }
        }
        for x in 1...31 {
            for y in 1...18 {
                let p = V(Double(x),Double(y))
                if live {
                    g.dot(p+V(0,0.044),0.092,.white.opacity(0.28))
                    g.dot(p,0.092,.black.opacity(0.52))
                } else {
                    g.dot(p,0.061,.aqua.opacity(0.44))
                }
            }
        }
        g.stroke(panel,with:.color(.white.opacity(0.36)),lineWidth:0.105)
        for x in [0.56,31.44] {
            for y in [0.56,18.44] {
                let p = V(x,y)
                g.dot(p,0.18,.black.opacity(0.34))
                g.ring(p,0.146,.ice.opacity(0.65),0.044)
                g.line([p-V(0.06,0.06),p+V(0.06,0.06)],.ice.opacity(0.84),0.044)
            }
        }
    }
    func bolt(_ p: V, _ r: Double, _ live: Bool) {
        dot(p,r+0.052,.navy)
        if live { gradient(p.circle(r),p-V(0,r),p+V(0,r),[0xffffff,0x8b9fac,0x374554,0xd2effc]) }
        else { dot(p,r,.ice) }
        dot(p,r*0.47,.navy)
    }
    func arrow(_ p: V, _ angle: Double, _ color: Color,_ scale: Double = 1) {
        let pts = [V(-0.13,-0.19),V(0.07,0),V(-0.13,0.19)]
        line(pts.map { p+$0.rotated(angle)*scale },color,0.094*scale)
    }
    func drawPiece(_ piece: Piece, live: Bool = false, rotor: Double? = nil, time: Double = 0, selected: Bool = false, mini: Bool = false, blue: Bool = false) {
        let part = piece.part
        var g = self
        g.translateBy(x:piece.center.x,y:piece.center.y)
        g.rotate(by:.radians(rotor ?? piece.angle))
        let rim: Color = selected ? .amber : .ice
        let steel: [Int] = [0x627184,0xfcffff,0xabbfcc,0x455267,0xa1bacc]
        let dark = Color.ink(0x08244e)
        let paths = part.paths
        if selected {
            for path in paths {
                if path.count == 1 { g.ring(V(),part.radius+0.2,.amber,0.11) }
                else { g.line(path,.amber.opacity(0.32),part.radius*2+0.45) }
            }
        }
        switch part {
        case .marble: g.ball(V(),0.55,blue:blue)
        case .bumper:
            g.dot(V(0,0.13),0.9,.black.opacity(0.32))
            g.dot(V(),0.85,live ? .ink(0x932416) : dark)
            g.ring(V(),0.78,.amber,0.13)
            g.ring(V(),0.58,rim,0.065)
            if live { g.gradient(V().circle(0.46),V(0,-0.46),V(0,0.46),steel) }
            else { g.dot(V(),0.45,.ink(0x1c67ae)) }
            for i in 0..<8 {
                let v = V(1,0).rotated(Double(i)*Double.pi/4)
                g.line([v*0.6,v*0.77],dark,0.065)
            }
            g.bolt(V(),0.195,live)
        case .spinner:
            if !mini {
                g.stroke(V().circle(1.99),with:.color(rim.opacity(0.46)),style:StrokeStyle(lineWidth:0.055,dash:[0.15,0.18]))
            }
            for i in 0..<4 {
                var s = g
                s.rotate(by:.degrees(Double(i)*90))
                let arm = [V(),V(1.68,0)]
                s.line(arm.map{$0+V(0,0.08)},.black.opacity(0.34),0.72)
                s.line(arm,rim,0.65)
                s.line(arm,live ? .ink(0x834424) : .ink(0x2775ba),0.47)
                s.line([V(0.45,-0.08),V(1.65,-0.08)],live ? .amber : .aqua,0.13)
                s.bolt(V(1.62,0),0.145,live)
            }
            g.dot(V(),0.54,dark)
            g.dot(V(),0.46,.amber)
            g.bolt(V(),0.26,live)
        case .lift:
            let h = mini ? 1.58 : 7.0
            let belt = Path(roundedRect:CGRect(x:-0.86,y:-h-0.86,width:1.72,height:h*2+1.72),cornerRadius:0.86)
            g.fill(belt,with:.color(live ? .ink(0x22262d) : dark))
            g.stroke(belt,with:.color(rim),lineWidth:0.105)
            for x in [-0.62,0.62] {
                g.line([V(x,-h),V(x,h)],live ? .gray : .aqua,0.094,dash:[0.16,0.15])
            }
            for i in 0..<(mini ? 1 : 8) {
                let v = (Double(i)*1.5-time*5.8).truncatingRemainder(dividingBy:12)
                let y = mini ? 0 : (v < 0 ? v+12 : v)-6
                g.arrow(V(0,y),-.pi/2,.amber,1.62)
            }
            for y in [-h,h] {
                var s = g
                s.translateBy(x:0,y:y)
                s.rotate(by:.radians(time*5.8/0.65))
                s.dot(V(),0.72,dark)
                s.ring(V(),0.62,rim,0.094)
                for i in 0...2 {
                    let v = V(0.6,0).rotated(Double(i)*Double.pi/3)
                    s.line([v,v * -1],live ? .gray : .aqua,0.1)
                }
                s.bolt(V(),0.27,live)
            }
            if !mini {
                g.arrow(V(1.17,-7),0,.amber,1.3)
                g.arrow(V(1.17,7),.pi,.amber,1.3)
            }
        default:
            if part == .cup {
                var bowl = Path()
                bowl.addLines(paths[0].map(\.cg))
                g.fill(bowl,with:.color(.amber.opacity(0.34)))
                g.line([V(-1.6,-1),V(1.6,-1)],.amber,0.11,dash:[0.25,0.18])
            }
            for path in paths {
                let w = mini ? 0.74 : 0.52
                g.line(path.map{$0+V(0,0.14)},.black.opacity(0.3),w+0.12)
                if live {
                    g.line(path,.ink(0x26313d),w+0.1)
                    g.line(path.map{$0+V(0,0.058)},.ink(0x92aabe),w+0.04)
                }
                g.line(path,rim,w)
                if live {
                    if part == .ramp {
                        let normal = V(-0.243,0.97)
                        let sheen = Gradient(colors:[0xf5fbff,0xa2b6ca,0x3c4a58,0xffd785,0xf39d42,0xc56a25,0x803611,0x4a2f25,0xe6edf4].map(Color.ink))
                        var beam = Path()
                        beam.addLines(path.map(\.cg))
                        g.stroke(beam,with:.linearGradient(sheen,startPoint:(normal * -0.25).cg,endPoint:(normal * 0.25).cg),style:StrokeStyle(lineWidth:w,lineCap:.round))
                    } else {
                        g.line(path,.ink(0x693418),w-0.06)
                        g.line(path.map{$0-V(0,0.04)},.ink(0xd58336),w-0.14)
                        g.line(path.map{$0-V(0,0.12)},.ink(0xffdc92),0.11)
                    }
                } else {
                    g.line(path,part == .cup ? .amber : .ink(0x287bc1),w-0.16)
                    g.line(path,.aqua,mini ? 0.11 : 0.045,dash:[0.16,0.15])
                }
                for p in [path.first!,path.last!] { g.bolt(p,mini ? 0.25 : 0.165,live) }
            }
        }
    }
}
