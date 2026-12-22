import SwiftUI

// The long edges undulate gently. The end caps join both tangents without a seam.
struct Silver {
    let side: Bool
    let length, depth: CGFloat
    let outer, shoulder, bevel, lip, pool: Path
    let metal: Path

    init(_ size: CGSize, side: Bool) {
        self.side = side
        let l = side ? size.height : size.width
        let d = side ? size.width : size.height
        length = l
        depth = d
        func contour(_ inset: CGFloat) -> Path {
            let r = min(min(l,d) * 0.32, 18)
            let radius = r - inset
            let k = radius * 0.5523
            func xy(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                side ? CGPoint(x:v, y:u) : CGPoint(x:u, y:v)
            }
            var p = Path()
            p.move(to: xy(inset, r))
            p.addCurve(to: xy(r,inset), control1: xy(inset,r-k), control2: xy(r-k,inset))
            let n = max(2, Int((l-2*r)/32))
            let step = (l-2*r)/CGFloat(n)
            for back in [false, true] {
                var v = back ? d-inset : inset
                for i in 1...n {
                    let u = back ? l-r-step*CGFloat(i) : r+step*CGFloat(i)
                    let a = CGFloat(i) + (back ? 1.5 : 0)
                    let wave = (1 + cos(a*2.1)) * (0.38 + 0.15*inset)
                    let w = (i == n ? 0 : wave) + inset
                    let next = back ? d-w : w
                    let sign: CGFloat = back ? -1 : 1
                    p.addCurve(to: xy(u,next), control1: xy(u-sign*step*0.55,v),
                               control2: xy(u-sign*step*0.45,next))
                    v = next
                }
                if !back {
                    p.addCurve(to: xy(l-inset,r), control1: xy(l-r+k,inset), control2: xy(l-inset,r-k))
                    p.addLine(to: xy(l-inset,d-r))
                    p.addCurve(to: xy(l-r,d-inset), control1: xy(l-inset,d-r+k), control2: xy(l-r+k,d-inset))
                }
            }
            p.addCurve(to: xy(inset,d-r), control1: xy(r-k,d-inset), control2: xy(inset,d-r+k))
            p.closeSubpath()
            return p
        }
        let profile = contour(0.25)
        outer = profile
        shoulder = contour(0.76)
        bevel = contour(1.58)
        lip = contour(3.74)
        pool = contour(4.76)
        var band = profile
        band.addPath(pool)
        metal = band
    }

    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
    }

    func paint(_ g: inout GraphicsContext) {
        let silver = [0x182642,0x7484a1,0xffffff,0xeefaff,0x5d6e8b,0x14203b,
                      0xcdd8eb,0xffffff,0x7182a0,0xf9f6ff,0x42506d]
        func band(_ path: Path, _ shades: [Int], _ offset: CGFloat, period: CGFloat = 185) {
            let repeats = max(1,Int(length / period))
            let colors = Array(repeating: shades, count: repeats).flatMap { $0 }.map { ink($0) }
            g.fill(path, with: .linearGradient(Gradient(colors: colors),
                   startPoint: point(-offset,0), endPoint: point(length-offset,depth*1.6)))
        }
        g.fill(outer, with: .color(ink(0x405279)))
        g.stroke(outer, with: .color(ink(0xeaf9ff)), lineWidth: 0.5)
        g.fill(shoulder, with: .color(.white))
        band(bevel, silver, 0)
        g.stroke(bevel, with: .color(ink(0x192947,0.66)), lineWidth: 0.68)
        band(lip, [0x151f39,0x465475,0xaab8d3,0x171f36], 25)
        g.stroke(lip, with: .color(.white.opacity(0.86)), lineWidth: 0.62)
        let opal = [0x5edfff,0xa7c3ff,0xff9bdc,0xffd6f5,0x8acbff,0x69f5ff,0xb5aaff,0xffa0d8]
        band(pool, opal, 8, period:240)
        g.stroke(pool, with: .color(.white.opacity(0.92)), lineWidth: 0.85)
        g.clip(to: pool)
        var ribbon = Path()
        ribbon.move(to: point(0,depth*0.46))
        let waves = max(1,Int(length/123))
        let dx = length / CGFloat(waves)
        for i in 0..<waves {
            let x = CGFloat(i)*dx
            ribbon.addCurve(to: point(x+dx,depth*0.46), control1: point(x+0.42*dx,-depth*0.23),
                            control2: point(x+0.58*dx,depth*1.15))
        }
        ribbon.addLine(to: point(length,depth))
        ribbon.addLine(to: point(0,depth))
        ribbon.closeSubpath()
        g.fill(ribbon, with: .linearGradient(Gradient(colors:[.white.opacity(0.8),ink(0xedb9ff,0.22),ink(0x607cf4,0.42)]),
                                              startPoint:point(0,depth*0.15),endPoint:point(0,depth)))
        g.stroke(ribbon, with: .color(.white.opacity(0.46)), lineWidth: 1)
    }

    func shine(_ g: inout GraphicsContext, _ t: Double) {
        var overlay = g
        overlay.clip(to: metal, style: FillStyle(eoFill:true))
        let x = Bubble.sweep(t, length:length)
        let span = min(length*0.24, 54)
        let shine = Gradient(colors: [.clear,.white.opacity(0.42),.white,.white.opacity(0.64),.clear])
        for i in -1...1 {
            let center = x + CGFloat(i) * length
            if center < -1.31*span || center > length+1.31*span+depth*0.55 { continue }
            overlay.fill(outer, with: .linearGradient(shine, startPoint: point(center-span,0),
                                                      endPoint:point(center+span,span*1.1)))
        }
    }
}
