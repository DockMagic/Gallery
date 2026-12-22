import SwiftUI
import Foundation

let cream = Color(red: 1, green: 0.94, blue: 0.79)
let gold = Color(red: 1, green: 0.74, blue: 0.31)
let ink = Color(red: 0.13, green: 0.08, blue: 0.16)
let cherry = Color(red: 0.78, green: 0.14, blue: 0.22)
let paint = [cherry, Color(red: 0.04, green: 0.46, blue: 0.47), Color(red: 0.95, green: 0.58, blue: 0.13), Color(red: 0.33, green: 0.21, blue: 0.53), Color(red: 0.84, green: 0.25, blue: 0.15), Color(red: 0.07, green: 0.32, blue: 0.49)]

struct Marquee: View {
    let names: [String]
    let winner: String?
    let spin: Spin?
    let now: Double
    var body: some View {
        Canvas { g, size in
            let d = min(size.width, size.height)
            let big = d > 140
            let r = d * 0.465
            let tau = 2 * Double.pi
            let t = spin?.progress(now) ?? 0
            let n = names.isEmpty ? 12 : names.count
            let angle = tau / Double(n)
            let rotation = spin.map { $0.rotation(t)*tau } ?? (-Double(names.firstIndex(of: winner ?? "") ?? 0)*angle)
            g.translateBy(x: size.width/2, y: size.height/2 + d*0.022)
            func point(_ a: Double, _ radius: Double) -> CGPoint {
                .init(x: sin(a)*radius, y: -cos(a)*radius)
            }
            func disc(_ radius: Double, _ center: CGPoint = .zero) -> Path {
                Path(ellipseIn: CGRect(x:center.x-radius,y:center.y-radius,width:radius*2,height:radius*2))
            }
            g.fill(disc(r), with: .linearGradient(Gradient(colors:[cream,gold,.brown,gold]),startPoint:point(0,r),endPoint:point(.pi,r)))
            g.fill(disc(r*0.965), with: .color(ink))
            g.fill(disc(r*0.86), with: .color(gold))
            let count = min(120,n)
            let step = tau / Double(count)
            for i in 0..<count {
                let a = rotation + step*Double(i)
                var wedge = Path()
                wedge.move(to: .zero)
                wedge.addArc(center:.zero,radius:r*0.84,startAngle:.radians(a-step/2 - .pi/2),endAngle:.radians(a+step/2 - .pi/2),clockwise:false)
                wedge.closeSubpath()
                let k = i == count-1 && i%6 == 0 ? 3 : i%6
                let color = paint[k]
                g.fill(wedge,with:.linearGradient(Gradient(colors:[color.opacity(0.72),color,color, color.opacity(0.85)]),startPoint:.zero,endPoint:point(a,r)))
                if big && count <= 32 {
                    g.stroke(wedge,with:.color(cream.opacity(0.68)),lineWidth:1.5)
                }
                if big && !names.isEmpty && n <= 24 {
                    var label = g
                    let p = point(a,r*0.54)
                    label.translateBy(x:p.x,y:p.y)
                    label.rotate(by:.radians(a - .pi/2 + (sin(a) < -0.001 ? .pi : 0)))
                    let font = n > 16 || names[i].count > 6 ? 11.0 : 13.0
                    var s = String(names[i].prefix(16))
                    func caption(_ string: String) -> Text {
                        Text(verbatim:string).font(.system(size:font,weight:.bold,design:.rounded)).foregroundColor(k == 2 ? ink : .white)
                    }
                    while s.count > 0 && label.resolve(caption(s == names[i] ? s : s+"…")).measure(in:CGSize(width:1000,height:50)).width > r*0.49 { s.removeLast() }
                    label.draw(caption(s == names[i] ? s : s+"…"),at:.zero)
                }
            }
            let lamps = big ? 36 : 16
            for i in 0..<lamps {
                let p = point(tau*Double(i)/Double(lamps),r*0.91)
                let on = spin == nil ? i%2 == 0 : (i+600-Int(t*72))%6 < 3
                let bulb = big ? r*0.028 : max(0.6,r*0.046)
                if on && big { g.fill(disc(bulb*1.55,p),with:.color(gold.opacity(0.32))) }
                g.fill(disc(bulb,p),with:.color(on ? cream : gold.opacity(spin == nil ? 0.85 : 0.32)))
            }
            g.fill(disc(r*0.24),with:.color(ink))
            g.fill(disc(r*0.21),with:.color(gold))
            if big {
                g.fill(disc(r*0.185),with:.color(cherry))
                g.draw(Image(systemName:"star.fill").resizable().renderingMode(.template),in:CGRect(x:-13,y:-13,width:26,height:26))
            }
            g.translateBy(x:0,y:-r*1.015)
            if spin != nil {
                let phase = (rotation/angle+0.5+Double(n)).truncatingRemainder(dividingBy:1)
                let speed = 3*(spin?.turns ?? 0)*Double(n)*pow(1-t,2)/3.6
                let flap = max(0,1-phase/max(0.001,min(1,speed*0.13)))
                g.rotate(by:.degrees(-28*flap))
            }
            let w = big ? r*0.094 : r*0.16
            var tip = Path()
            tip.move(to:CGPoint(x:-w,y:0))
            tip.addLine(to:CGPoint(x:0,y:w*2.45))
            tip.addLine(to:CGPoint(x:w,y:0))
            tip.addQuadCurve(to:CGPoint(x:-w,y:0),control:CGPoint(x:0,y:-w))
            g.fill(tip,with:.color(cream))
            g.stroke(tip,with:.color(ink),lineWidth:big ? 2 : 0.7)
            if big { g.fill(disc(4,CGPoint(x:0,y:3)),with:.color(cherry)) }
        }.foregroundStyle(cream)
    }
}
