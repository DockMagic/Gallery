import SwiftUI

struct Jelly: View, Animatable {
    var puff: CGFloat
    let down, side, button: Bool
    var animatableData: CGFloat {
        get { puff }
        set { puff = newValue }
    }

    // Bow the four sides outward. The ends get rounder as the pill inflates.
    func profile(_ r: CGRect, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        if button { return Path(ellipseIn:r) }
        let dx = min(0.48, (r.width - 2*rx)*0.16)
        let dy = min(0.4, (r.height - 2*ry)*0.14)
        let k: CGFloat = 0.56
        var path = Path()
        for s: CGFloat in [1,-1] {
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x:r.midX+s*(x-r.width/2),y:r.midY+s*(y-r.height/2))
            }
            let w = r.width, h = r.height
            if s > 0 { path.move(to:pt(rx,dy)) }
            path.addQuadCurve(to:pt(w-rx,dy),control:pt(w/2,-dy))
            path.addCurve(to:pt(w-dx,ry),control1:pt(w-rx+k*rx,0),control2:pt(w,ry-k*ry))
            path.addQuadCurve(to:pt(w-dx,h-ry),control:pt(w+dx,h/2))
            path.addCurve(to:pt(w-rx,h-dy),control1:pt(w,h-ry+k*ry),control2:pt(w-rx+k*rx,h))
        }
        path.closeSubpath()
        return path
    }

    var body: some View {
        Canvas { g, size in
            let tile = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3)
            let r = Bubble.plate(tile, puff, side: side, button: button)
            let short = min(r.width,r.height)
            let radius = short * (button ? 0.5 : (0.36 + 0.09*puff))
            // Shallow shoulders keep side labels on the light face, even on tall tiles.
            let rx = button ? radius : min(radius, side ? 14+5*puff : 18+4*puff)
            let ry = button ? radius : min(radius, side ? 14+5*puff : 13+5*puff)
            let shell = profile(r,rx,ry)
            let top = CGPoint(x:r.midX, y:r.minY)
            let foot = CGPoint(x:r.midX, y:r.maxY)
            let line: CGFloat = button ? 0.8 : 1.15
            let active = down ? 0x314697 : 0x5554d9
            g.stroke(shell, with: .color(ink(0x3d5186,0.53)), lineWidth: line*1.6)
            let white = Gradient(stops:[
                .init(color: .white.opacity(0.97), location: 0),
                .init(color: .white.opacity(0.72), location: 0.25),
                .init(color: .white.opacity(0.50), location: 0.59),
                .init(color: .white.opacity(0.72), location: 0.86),
                .init(color: ink(0xb4c8fd,0.8), location: 1)
            ])
            g.fill(shell, with:.linearGradient(white,startPoint:top,endPoint:foot))
            if puff > 0 {
                let bubble = Gradient(stops:[
                    .init(color: ink(0x37cffe), location: 0),
                    .init(color: ink(0xa0efff), location: 0.14),
                    .init(color: ink(0xe2faff), location: 0.32),
                    .init(color: ink(0xffefff), location: 0.64),
                    .init(color: ink(0xffb4ed), location: 0.84),
                    .init(color: ink(0xeb71eb), location: 0.95),
                    .init(color: ink(0x846bff), location: 1)
                ])
                var tint = g
                tint.opacity = puff
                tint.fill(shell, with:.linearGradient(bubble,startPoint:top,endPoint:foot))
                tint.clip(to: shell)
                let rim = Gradient(colors:[ink(0x00aaff,0.76),.clear])
                for x in [r.minX,r.maxX] {
                    tint.fill(shell,with:.radialGradient(rim,center:CGPoint(x:x,y:r.midY),
                                                        startRadius:0,endRadius:short*0.38))
                }
                if down { g.fill(shell, with: .color(ink(0x5860bf,0.16))) }
                g.stroke(shell, with:.color(ink(active,puff)), lineWidth: (button ? 1.5 : 2.35)*puff)
            }
            let inside = r.insetBy(dx:line,dy:line)
            let inset = profile(inside,rx-line,ry-line)
            g.stroke(inset, with: .linearGradient(Gradient(colors:[.white,.white.opacity(0.38),.white.opacity(0.92)]),
                                                   startPoint:top,endPoint:foot), lineWidth:line)
            g.clip(to: inset)
            let half = r.minY + min(short*0.54,r.height*0.37)
            let reflection = Gradient(colors:[.white.opacity(0.92-0.85*puff),.white.opacity(0.24-puff*0.18)])
            var cap = Path()
            cap.move(to: CGPoint(x:r.minX,y:r.minY))
            cap.addLine(to: CGPoint(x:r.maxX,y:r.minY))
            cap.addLine(to: CGPoint(x:r.maxX,y:half-short*0.16))
            cap.addQuadCurve(to: CGPoint(x:r.minX,y:half),control: CGPoint(x:r.midX,y:half+short*0.13))
            cap.closeSubpath()
            g.fill(cap, with:.linearGradient(reflection,startPoint:top,endPoint:CGPoint(x:r.midX,y:half)))
            if !button {
                // Curved softbox reflections on opposite shoulders of the bubble.
                let reach = min(r.width*0.48,rx*(1.45+0.72*puff))
                for right in [false,true] {
                    func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                        right ? CGPoint(x:r.maxX-x,y:r.maxY-y) : CGPoint(x:r.minX+x,y:r.minY+y)
                    }
                    let w = reach * (right ? 0.78 : 1)
                    let h = ry * (right ? 0.58 : 0.84)
                    let b = 1.8 + puff*1.0
                    var light = Path()
                    light.move(to: p(b,h))
                    light.addQuadCurve(to:p(w,b),control:p(b,b-0.7))
                    light.addCurve(to:p(b,h), control1:p(w,b+3+4*puff),control2:p(b+6+4*puff,h*0.39))
                    g.fill(light, with:.color(.white.opacity(right ? 0.88 : 1)))
                    if !right && puff > 0 && r.width > 60 {
                        let spot = CGRect(x:r.minX+w+2,y:r.minY+b,width:6,height:3.2)
                        g.fill(Path(ellipseIn:spot),with:.color(.white.opacity(puff)))
                    }
                }
            }
        }
    }
}
