import SwiftUI
import DockMagicKit

struct PelagicSkin: DockSkin {
    let id = "pelagic"
    let name = "Deep Sea"
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: Color.cyan.opacity(0.14), pressed: Color.cyan.opacity(0.23))
    }
    func background(_ c: SkinContext) -> some View { Ocean(c: c) }
}

private final class Shoal {
    var previous = [Double]()
    var lastTime = -1.0

    func advance(_ targets: [Double], at time: Double) -> [Double] {
        let dt = time-lastTime
        lastTime = time
        if previous.count != targets.count || dt < 0 || dt > 0.5 {
            previous = targets
        } else {
            // A common interpolation factor preserves the minimum spacing.
            let rate = 1-exp(-dt*7)
            for i in targets.indices {
                previous[i] += (targets[i]-previous[i])*rate
            }
        }
        return previous
    }
}

private struct Ocean: View {
    @State private var shoal = Shoal()
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    var focus: CGRect? {
        if let i = c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red:0.02,green:0.64,blue:0.73),
                Color(red:0,green:0.28,blue:0.41), Color(red:0.014,green:0.12,blue:0.26),
                Color(red:0.008,green:0.026,blue:0.12)], startPoint:.top,endPoint:.bottom)
            Canvas { g,s in
                let h = min(s.height,s.width)
                for i in 0...Int(s.width/26) {
                    let a = Double(i)
                    let x = 26*a + 11*sin(8*a)
                    var ray = Path()
                    ray.move(to: .init(x:x,y:0))
                    ray.addLine(to:.init(x:x+5+4*cos(a),y:0))
                    ray.addLine(to:.init(x:x-18,y:h))
                    ray.addLine(to:.init(x:x-41,y:h))
                    ray.closeSubpath()
                    g.fill(ray,with:.linearGradient(Gradient(colors:[.white.opacity(0.16),.clear]),startPoint:.zero,endPoint:.init(x:0,y:h*0.82)))
                }
                for r in c.occupied {
                    g.fill(Path(roundedRect:r,cornerRadius:10),with:.color(Color(red:0,green:0.06,blue:0.16).opacity(side ? 0.52 : 0.32)))
                }
            }
            DMAnimation(c, fps: 12) { t in
                Canvas { g,s in
                    waves(&g,s.width,t)
                    if side { g.concatenate(.init(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                    let w = side ? s.height : s.width
                    let h = side ? s.width : s.height
                    let blocks = (c.occupied + [c.separator].compactMap{$0}).map(local).sorted{$0.minX < $1.minX}
                    let margin = h - (blocks.map(\.maxY).max() ?? 0)
                    let lane = min(13,margin, w/6)
                    let size = min(13,lane*1.85)
                    if size > 3 {
                        school(&g,w,h,lane,size,t,focus.map { Double(local($0).midX) })
                    }
                    var end = 0.0
                    var last = -120.0
                    for r in blocks + [CGRect(x:w,y:0,width:0,height:0)] {
                        let gap = r.minX-end
                        let x = end+gap/2
                        if gap >= (side ? 4 : 6) && x-last > 112 && x > 9 && x < w-8 {
                            if side {
                                var upright = g
                                upright.concatenate(.init(a:0,b:1,c:1,d:0,tx:0,ty:0))
                                let d = min(12, gap/2)
                                jelly(&upright,h*0.55,x-0.3*d,t,d,fixed:true)
                            } else {
                                jelly(&g,x,h,t,min(16,gap-1))
                            }
                            last = x
                        }
                        end = max(end,r.maxX)
                    }
                }
            }
        }.clipped()
    }

    func waves(_ g: inout GraphicsContext,_ w: Double,_ t: Double) {
        for k in 0...1 {
            let f = Double(k)
            func level(_ x: Double) -> Double {
                let a = sin(x*0.073-t*1.4+f*3)
                let b = sin(x*0.16+t*1.8+f)
                return 2.4+2*f+1.15*a+0.75*b
            }
            var p = Path()
            p.move(to:.zero)
            for x in stride(from:0.0,through:w+3,by:3) {
                p.addLine(to:.init(x:x,y:level(x)))
            }
            g.stroke(p,with:.color(.white.opacity(k == 0 ? 0.64 : 0.33)),lineWidth:0.8)
            p.addLine(to:.init(x:w+3,y:0))
            g.fill(p,with:.color(Color.mint.opacity(0.32)))
            for i in 0...Int(w/19) {
                let n = Double(i)*7.77+f*3
                let x = Double(i)*19+8*sin(n+t)
                let y = level(x)
                let a = pow(max(0,sin(n*3+t*3)),4)
                g.fill(Path(ellipseIn:CGRect(x:x-4*a,y:y-0.9,width:8*a,height:1.8)),with:.color(Color(red:1,green:0.97,blue:0.71).opacity(a)))
            }
        }
    }

    func school(_ g: inout GraphicsContext,_ w: Double,_ h: Double,_ lane: Double,_ size: Double,_ t: Double,_ mouse: Double?) {
        let count = max(2,min(10,Int(w/(size*3.4))))
        let span = Double(count-1)*size*1.38
        let phase = t*0.29
        let center = w/2 + max(0,(w-span)/2-size)*sin(phase)
        var xs = [Double]()
        for i in 0..<count {
            let n = Double(i)
            let home = center-span/2+n*size*1.38+size*0.29*sin(t*1.7+n*4)
            var x = home
            if let m = mouse {
                let delta = home-m
                x += 68*tanh(delta/10)*exp(-abs(delta)/72)
            }
            // Keep neighbours separated even when pushed against the ends.
            let lower = (xs.last ?? (-size*0.5))+size*1.06
            let upper = w-size*0.6-Double(count-i-1)*size*1.06
            xs.append(min(upper,max(lower,x)))
        }
        for (i,x) in shoal.advance(xs, at:t).enumerated() {
            let n = Double(i)
            let y = h-lane/2+lane*0.12*sin(t*2+n*2.6)
            let turn = tanh(9*cos(phase-n*0.019))
            let direction = mouse.map { abs(x-$0)<87 ? (x<$0 ? -1.0 : 1.0) : turn } ?? turn
            var b = g
            b.translateBy(x:x,y:y)
            b.scaleBy(x:size*direction,y:size)
            let flick = 0.045*sin(8*t+n)
            var p = Path()
            p.move(to:.init(x:-0.27,y:0))
            p.addQuadCurve(to:.init(x:0.5,y:0),control:.init(x:0.14,y:-0.32))
            p.addQuadCurve(to:.init(x:-0.27,y:0),control:.init(x:0.19,y:0.31))
            p.addLine(to:.init(x:-0.5,y:-0.16+flick))
            p.addLine(to:.init(x:-0.46,y:flick))
            p.addLine(to:.init(x:-0.5,y:0.16+flick))
            p.closeSubpath()
            let tint = i%4 == 1 ? Color.orange : Color.cyan
            b.fill(p,with:.linearGradient(Gradient(colors:[.white,tint]),startPoint:.init(x:0,y:-0.15),endPoint:.init(x:0,y:0.14)))
            b.fill(Path(ellipseIn:CGRect(x:0.22,y:-0.08,width:0.09,height:0.09)),with:.color(.black))
        }
    }

    func jelly(_ g: inout GraphicsContext,_ x: Double,_ h: Double,_ t: Double,_ d: Double,fixed: Bool = false) {
        let a = t*2.2+x
        let pulse = sin(a)
        let y = fixed ? h : h*(0.46+0.128*sin(a*0.42))
        var b = g
        b.translateBy(x:x,y:y)
        let hue = Color(red:0.91,green:0.47,blue:1)
        b.fill(Path(ellipseIn:CGRect(x:-16,y:-16,width:32,height:32)),with:.radialGradient(Gradient(colors:[hue.opacity(0.45+0.13*pulse),.clear]),center:.zero,startRadius:0,endRadius:16))
        b.scaleBy(x:d*(0.88+0.11*pulse),y:d*(1-0.11*pulse))
        for j in -2...2 {
            let u = Double(j)*0.16
            var thread = Path()
            thread.move(to:.init(x:u,y:0))
            let sway = 0.12*sin(a+u*5)
            thread.addCurve(to:.init(x:u+sway,y:1.16-abs(u)*1.6),control1:.init(x:u+sway,y:0.28),control2:.init(x:u-sway,y:0.49))
            b.stroke(thread,with:.linearGradient(Gradient(colors:[.white,hue.opacity(0.12)]),startPoint:.zero,endPoint:.init(x:0,y:1.1)),lineWidth:0.073)
        }
        var bell = Path()
        bell.move(to:.init(x:-0.5,y:0))
        bell.addCurve(to:.init(x:0.5,y:0),control1:.init(x:-0.5,y:-0.87),control2:.init(x:0.5,y:-0.87))
        bell.addQuadCurve(to:.init(x:-0.5,y:0),control:.init(x:0,y:0.19))
        b.fill(bell,with:.linearGradient(Gradient(colors:[.white,hue,.purple.opacity(0.58)]),startPoint:.init(x:0,y:-0.65),endPoint:.zero))
        b.stroke(bell,with:.color(.white.opacity(0.85)),lineWidth:0.065)
    }
}
