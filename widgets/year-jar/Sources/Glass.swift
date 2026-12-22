import SwiftUI

let hues: [Double] = [0.57,0.76,0.47,0.35,0.14,0.075,0.99,0.91,0.64,0.045,0.81,0.51]
func marbleColor(_ m: Int, _ saturation: Double = 0.92, _ brightness: Double = 0.92) -> Color {
    Color(hue: hues[m], saturation: saturation, brightness: brightness)
}

struct Glass: View, Animatable {
    let count: Int
    var tiny = false
    var months: [Int] = []
    var order: [Int] = []
    var old: [Int] = []
    var stars: Set<Int> = []
    var selected = 0
    var drop: CGFloat = 1
    var shake: CGFloat = 1
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(drop, shake) }
        set { drop = newValue.first; shake = newValue.second }
    }
    static func slot(_ i: Int) -> CGPoint {
        let row = i / 19
        let col = (i % 19 * 7 + 9) % 19
        return CGPoint(x: 205.1 + CGFloat(col-9)*19.5 + CGFloat(row%2)*9.75,
                       y: 379 - CGFloat(row)*17.1)
    }
    static func bounce(_ t: CGFloat) -> CGFloat {
        if t < 0.58 { return 1 - pow(t/0.58,2) }
        if t < 0.85 { return 0.18 * (1 - pow((t-0.715)/0.135,2)) }
        return 0.045 * (1 - pow((t-0.925)/0.075,2))
    }
    var body: some View {
        Canvas { g, size in paint(&g, size) }
    }
    func paint(_ g: inout GraphicsContext, _ size: CGSize) {
            let s = min(size.width,size.height)/420
            g.translateBy(x: (size.width-420*s)/2, y: (size.height-420*s)/2)
            g.scaleBy(x: s,y: s)
            let wave = sin(shake * .pi * 6) * (1-shake)
            g.translateBy(x: wave * 12, y: 0)
            let blue = Color(red: 0.18,green: 0.48,blue: 0.60)
            func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ r: CGFloat) -> Path {
                Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
            }
            func ball(_ p: CGPoint,_ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
            }
            func wash(_ colors: [Color],_ x: CGFloat,_ end: CGFloat) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors: colors),startPoint: .init(x:x,y:0),endPoint:.init(x:end,y:0))
            }
            var shadow = g
            shadow.scaleBy(x:1,y:0.09)
            shadow.fill(box(0,4200,420,500,0),with:.radialGradient(Gradient(colors:[ink.opacity(0.36),.clear]),center:.init(x:210,y:4440),startRadius:40,endRadius:210))
            let body = box(10,34,400,367,32)
            let neck = box(48,18,324,39,10)
            let edge = blue.opacity(0.56)
            let glass = wash([edge,.white.opacity(0.86),blue.opacity(0.12),.white.opacity(0.32),blue.opacity(0.05),blue.opacity(0.23),.white,edge],10,410)
            g.fill(neck,with:glass)
            g.fill(body,with:glass)
            g.stroke(body,with:.color(edge),lineWidth:tiny ? 10 : 2)
            g.stroke(box(16,42,388,352,26),with:.color(blue.opacity(0.24)),lineWidth:4)
            let rim = box(38,8,344,24,12)
            g.fill(rim,with:wash([blue,.white,edge,.white,edge,blue],38,382))
            g.stroke(rim,with:.color(edge),lineWidth:tiny ? 9 : 2)
            g.fill(box(45,12,328,5,3),with:.color(.white.opacity(0.9)))
            g.fill(box(48,25,324,3,2),with:.color(ink.opacity(0.24)))
            g.fill(box(38,393,344,5,3),with:wash([edge,.white,blue,.white,edge],38,382))
            for i in 0..<count {
                let d = tiny ? i+1 : order[i]
                let m = tiny ? months[i] : months[d-1]
                var p = Self.slot(i)
                if shake < 1, let prior = old.firstIndex(of:d) {
                    let start = Self.slot(prior)
                    let u = shake*shake*(3-2*shake)
                    p.x += (start.x-p.x)*(1-u)
                    p.y += (start.y-p.y)*(1-u)
                    p.y -= abs(sin(shake * .pi * 3)) * (1-shake) * min(p.y-28,CGFloat(14+d%23))
                }
                if d == count && drop < 1 {
                    p.y -= (p.y-14)*Self.bounce(drop)
                    p.x += (210-p.x)*pow(1-drop,3)
                }
                let circle = ball(p,9.65)
                if tiny {
                    g.fill(circle,with:.color(marbleColor(m,0.82,0.74+Double(i%5)*0.06)))
                    continue
                }
                let light = CGPoint(x:p.x-3.6,y:p.y-4.4)
                let colors = [marbleColor(m,0.16,1),marbleColor(m,0.7,1),marbleColor(m),marbleColor(m,1,0.46),marbleColor(m,0.62,1)]
                g.fill(circle,with:.radialGradient(Gradient(colors:colors),center:light,startRadius:0,endRadius:15.5))
                g.fill(ball(light,2.1),with:.color(.white.opacity(0.94)))
                g.fill(ball(.init(x:p.x+3,y:p.y+6),1.25),with:.color(.white.opacity(0.68)))
                if stars.contains(d) {
                    var star = Path()
                    for k in 0..<10 {
                        let a = CGFloat(k)*CGFloat.pi/5
                        let r: CGFloat = k%2 == 0 ? 8.8 : 4.2
                        let point = CGPoint(x:p.x+sin(a)*r,y:p.y-cos(a)*r)
                        if k == 0 { star.move(to:point) } else { star.addLine(to:point) }
                    }
                    star.closeSubpath()
                    g.stroke(star,with:.color(ink),lineWidth:2)
                    g.fill(star,with:.color(.yellow))
                }
                if d == selected {
                    g.stroke(ball(p,8.5),with:.color(ink),lineWidth:2)
                    g.stroke(ball(p,7.3),with:.color(.white),lineWidth:1.5)
                }
                if i < 19 {
                    var reflection = g
                    reflection.opacity = 0.14
                    reflection.addFilter(.blur(radius:3))
                    reflection.fill(box(p.x-9,403,18,10,5),with:.color(marbleColor(m)))
                }
            }
            g.fill(box(19,58,10,299,5),with:.color(.white.opacity(0.55)))
            g.fill(box(35,50,5,90,3),with:.color(.white.opacity(0.38)))
            g.fill(box(391,70,6,296,3),with:.color(.white.opacity(0.58)))
        }
    }
