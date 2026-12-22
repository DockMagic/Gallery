import SwiftUI

enum Landscape {
    static func paint(_ g: inout GraphicsContext, _ s: CGSize, _ side: Bool) {
        let r = CGRect(origin: .zero, size: s)
        let unit = side ? s.width : s.height
        guard unit > 0 else { return }
        g.fill(Path(r), with: .linearGradient(Gradient(colors: [
            Color(red: 0.951, green: 0.891, blue: 0.78), Pigment.paper,
            Color(red: 0.96, green: 0.925, blue: 0.845)
        ]), startPoint: .zero, endPoint: CGPoint(x: side ? unit : 0,y: side ? 0 : unit)))

        var brush = Brush(seed: 702)
        if side {
            let count = max(1, Int((s.height/(unit*1.7)).rounded()))
            let h = s.height / CGFloat(count)
            for n in 0..<count {
                var panel = g
                panel.translateBy(x: 0, y: CGFloat(n)*h)
                let flip = n % 2 == 1
                if flip { panel.translateBy(x: unit, y: 0); panel.scaleBy(x: -1, y: 1) }
                // Alternate steep ravines with open stretches of water.
                let high = 0.18 + brush.random()*0.22
                let far = 0.6 + brush.random()*0.27
                let valley = n % 3 == 1
                ridge(&panel, &brush, unit, h, 0.74, 0.32,
                      [(-0.1,0.31),(0.1,0.4),(0.33,0.23),(0.48,0.29),(far,0.09),(1.1,0.45)])
                if valley {
                    ridge(&panel, &brush, unit, h, 0.7, 0.58,
                          [(-0.05,0.31),(0.18,0.22),(0.31,0.41),(0.49,0.39),(0.72,0.6),(1.1,0.69)])
                    ridge(&panel, &brush, unit, h, 0.91, 0.88,
                          [(0.12,0.91),(0.58,0.64),(0.79,0.54),(0.82,0.43),(1.1,0.31)])
                } else {
                    let summit = 0.12 + 0.15*brush.random()
                    ridge(&panel, &brush, unit, h, 0.82, 0.68,
                          [(-0.05,0.54),(high-0.13,0.36),(high,summit),(high+0.12,0.31),
                           (0.61,0.5),(0.76,0.43),(1.05,0.65)])
                    ridge(&panel, &brush, unit, h, 0.93, 0.79,
                          [(-0.2,0.58),(0.13,0.76),(0.44,0.79),(0.8,0.58),(1.06,0.48)])
                }
                water(&panel, &brush, unit, h, 0.89)
            }
        } else {
            let count = max(1, Int((s.width/(unit*5.5)).rounded()))
            let w = s.width / CGFloat(count)
            for n in 0..<count {
                var panel = g
                panel.translateBy(x: CGFloat(n)*w,y: 0)
                let high = 0.22 + 0.3*brush.random()
                let crest = 0.045 + brush.random()*0.22
                let d = 0.08 * brush.random()
                ridge(&panel,&brush,w,unit,0.8,0.33,
                      [(-0.17,0.78),(0.02,0.27),(0.08,0.42),(0.21,0.18),(0.3,0.34),
                       (0.44,0.11),(0.65,0.43),(0.76+d,0.16),(0.88,0.37),(1.12,0.78)])
                ridge(&panel,&brush,w,unit,0.87,0.67,
                      [(-0.06,0.86),(high-0.19,0.48),(high-0.13,0.54),(high-0.06,crest+0.27),
                       (high,crest),(high+0.04,crest+0.12),(high+0.06,crest+0.29),
                       (high+0.13,crest+0.19),(high+0.22,0.61),(0.85,0.85)])
                ridge(&panel,&brush,w,unit,0.98,0.87,
                      [(0.34,0.98),(0.52,0.73),(0.6,0.63),(0.65,0.69),(0.76+d,0.36),
                       (0.9,0.59),(0.93,0.54),(1.12,0.97)])
                ridge(&panel,&brush,w,unit,1.06,0.85,
                      [(-0.17,1.06),(0.03,0.74),(0.1,0.59),(0.16,0.73),(0.29,1.06)])
                water(&panel,&brush,w,unit,0.91)
            }
        }
        // Fine fibres across both the exposed paper and the pigment.
        for layer in 0..<3 {
            var fibres = Path()
            for _ in 0..<Int(s.width*s.height/18) {
                let p = CGPoint(x: brush.random()*s.width,y: brush.random()*s.height)
                fibres.move(to:p)
                fibres.addLine(to: CGPoint(x:p.x+brush.random()*2.8,y:p.y+brush.jitter()*1.6))
            }
            let ink = layer == 0 ? Pigment.soot.opacity(0.12) : Color.white.opacity(0.27)
            g.stroke(fibres, with:.color(ink),lineWidth:0.7)
        }
    }

    // Broken wet edges, then shorter strokes dragged down the shaded rock faces.
    static func ridge(_ g: inout GraphicsContext, _ brush: inout Brush, _ w: CGFloat, _ h: CGFloat,
                      _ base: CGFloat, _ density: CGFloat, _ points: [(CGFloat,CGFloat)]) {
        var line = [CGPoint]()
        let unit = min(w,h)
        for (a,b) in zip(points, points.dropFirst()) {
            let steps = max(1, Int((b.0-a.0)*w/1.1))
            let phase = brush.random()*8
            for j in 0..<steps {
                let f = CGFloat(j)/CGFloat(steps)
                let x = (a.0 + (b.0-a.0)*f)*w
                let rough = sin(x*0.26+phase)*1.3 + sin(x*0.75)*0.58 + brush.jitter()*1.35
                let y = (a.1 + (b.1-a.1)*f)*h + rough*unit/77
                line.append(CGPoint(x:x,y:y))
            }
        }
        let floor = base*h
        let peak = line.map(\.y).min() ?? 0
        let tone = density > 0.75 ? Pigment.soot : Pigment.stone
        for k in 0...4 {
            var p = Path()
            p.move(to: CGPoint(x:line[0].x, y:floor))
            for q in line {
                let delta = k == 0 ? 0 : brush.jitter()*2 + CGFloat(k)-3
                p.addLine(to: CGPoint(x:q.x,y:min(floor,q.y+delta)))
            }
            p.addLine(to: CGPoint(x:line.last!.x,y:floor))
            p.closeSubpath()
            let strength = density * (k == 0 ? 0.58 : 0.21)
            let gradient = Gradient(colors: [tone.opacity(strength),tone.opacity(strength*0.68),tone.opacity(0)])
            g.fill(p,with:.linearGradient(gradient,startPoint:CGPoint(x:0,y:peak),endPoint:CGPoint(x:0,y:floor)))
        }
        var marks = Path()
        var stipple = Path()
        for q in line where q.y < floor - 5 {
            if brush.random() < 0.27 {
                let length = (floor-q.y)*(0.08+brush.random()*0.58)
                let dx = -length*(0.12 + brush.random()*0.63)
                marks.move(to:q)
                marks.addLine(to:CGPoint(x:q.x+dx,y:q.y+length))
                marks.addLine(to:CGPoint(x:q.x+brush.random()*4,y:q.y+2))
                marks.closeSubpath()
            }
            if density > 0.58 && brush.random() < 0.18 {
                let height = 1.6+brush.random()*4
                stipple.addEllipse(in:CGRect(x:q.x-1,y:q.y-height*0.64,width:1.6,height:height))
            }
        }
        g.fill(marks,with:.color(tone.opacity(0.16*density)))
        g.fill(stipple,with:.color(tone.opacity(0.52*density)))
    }

    static func water(_ g: inout GraphicsContext, _ brush: inout Brush, _ w: CGFloat, _ h: CGFloat, _ y: CGFloat) {
        var ripples = Path()
        for _ in 0..<Int(w/4) {
            let p = CGPoint(x:brush.random()*w,y:h*(y+brush.jitter()*0.075))
            ripples.move(to:p)
            ripples.addLine(to:CGPoint(x:p.x+min(w,h)*0.32*brush.random(),y:p.y+0.2))
        }
        g.stroke(ripples,with:.color(Pigment.stone.opacity(0.19)),lineWidth:0.7)
    }

    static func drift(_ time: Double, _ index: Int) -> CGFloat {
        sin(time*0.18 + Double(index)*2.41)
    }

    static func mist(_ g: inout GraphicsContext, _ s: CGSize, _ side: Bool, _ time: Double) {
        let unit = side ? s.width : s.height
        guard unit > 0 else { return }
        let length = side ? s.height : s.width
        for i in 0...Int(length/(unit*1.25)) {
            let pos = CGFloat(i)*unit*1.25
            let offset = drift(time,i)
            let x = side ? unit*(0.48+0.44*offset) : pos+unit*0.86*offset
            let y = side ? pos+unit*(0.83+offset*0.09) : unit*(0.54+0.15*sin(CGFloat(i)*3.9)+offset*0.065)
            var cloud = g
            cloud.translateBy(x:x,y:y)
            cloud.scaleBy(x:unit*(side ? 0.83 : 1.41),y:unit*0.125)
            let grad = Gradient(colors:[Pigment.paper.opacity(0.82),Pigment.paper.opacity(0.46),Pigment.paper.opacity(0)])
            cloud.fill(Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2)),
                       with:.radialGradient(grad,center:.zero,startRadius:0,endRadius:1))
        }
    }
}
