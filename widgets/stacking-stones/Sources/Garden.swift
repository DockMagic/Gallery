import SwiftUI

extension Color {
    init(ink: Int) {
        self.init(red:Double(ink>>16)/255,green:Double(ink>>8 & 255)/255,blue:Double(ink & 255)/255)
    }
    static let pine = Color(ink:0x233f3c)
}

private func dot(_ c: inout GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
    c.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
}

struct Garden: View, Equatable {
    var mini = false
    var ground: Double
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, g = ground
            let sky = Gradient(colors:[Color(ink:0xf9f4e5),Color(ink:0xf6dfbc),Color(ink:0xffca99)])
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(sky,startPoint:.zero,endPoint:CGPoint(x:0,y:g)))
            let sun = min(w,h)*(mini ? 0.32 : 0.224)
            let sx = w*(mini ? 0.791 : 0.773), sy = g*(mini ? 0.34 : 0.456)
            dot(&ctx,sx,sy,sun,sun,Color(ink:0xfff7d8))
            var r = Grain(seed:761)
            if !mini {
                for (x,y,k) in [(0.14,0.43,5.0),(0.19,0.39,7.0),(0.23,0.41,4.0)] {
                    var bird = Path()
                    bird.move(to:CGPoint(x:-k,y:0))
                    bird.addQuadCurve(to:CGPoint(x:0,y:k*0.42),control:CGPoint(x:-k*0.4,y:0))
                    bird.addQuadCurve(to:CGPoint(x:k,y:-k*0.38),control:CGPoint(x:k*0.25,y:-k*0.38))
                    var b = ctx
                    b.translateBy(x:x*w,y:y*g)
                    b.stroke(bird,with:.color(.pine.opacity(0.66)),style:StrokeStyle(lineWidth:1.35,lineCap:.round))
                }
            }
            let layers = [
                [0.51,0.55,0.60,0.57,0.64,0.69,0.61,0.54,0.58,0.53,0.46],
                [0.59,0.64,0.66,0.72,0.74,0.71,0.68,0.66,0.60,0.64,0.57],
                [0.64,0.69,0.76,0.78,0.83,0.82,0.78,0.74,0.76,0.70,0.65],
                [0.74,0.78,0.83,0.87,0.89,0.89,0.86,0.85,0.82,0.77,0.735]]
            for (index, ridge) in layers.enumerated() {
                let tint = Color(ink:[0xd6b79b,0xb2aca0,0x829995,0x456e6b][index])
                var path = Path(), forest = Path()
                path.move(to:CGPoint(x:0,y:g))
                let n = mini ? 32 : 330
                for i in 0...n {
                    let u = Double(i)/Double(n), j = min(9,Int(u*10)), t = u*10-Double(j)
                    let base = ridge[j]*(1-t)+ridge[j+1]*t
                    let ripple = 0.006*sin(51*u+Double(index)*3)+0.003*sin(141*u) + r.signed()*0.003
                    let x = u*w, y = (base+ripple)*g
                    path.addLine(to:CGPoint(x:x,y:y))
                    if !mini && index >= 2 {
                        let a = abs(u-0.5)*2
                        let len = g*(0.005+pow(a,3)*r.next()*(index == 3 ? 0.105 : 0.047))
                        forest.move(to:CGPoint(x:x-len*0.19,y:y+2))
                        forest.addLine(to:CGPoint(x:x,y:y-len))
                        forest.addLine(to:CGPoint(x:x+len*0.19,y:y+2))
                        forest.closeSubpath()
                    }
                }
                path.addLine(to:CGPoint(x:w,y:g))
                path.closeSubpath()
                ctx.fill(forest,with:.color(tint.opacity(0.85)))
                ctx.fill(path,with:.linearGradient(Gradient(colors:[tint,Color(ink:0xf6e3c8)]),
                    startPoint:CGPoint(x:0,y:g*(ridge.min()!+0.02)),endPoint:CGPoint(x:0,y:g*(ridge.max()!+0.12))))
            }
            var sand = Path()
            sand.move(to:CGPoint(x:0,y:g*0.84))
            sand.addCurve(to:CGPoint(x:w,y:g*0.83),control1:CGPoint(x:w*0.31,y:g*0.96),control2:CGPoint(x:w*0.75,y:g*0.85))
            sand.addLine(to:CGPoint(x:w,y:h)); sand.addLine(to:CGPoint(x:0,y:h)); sand.closeSubpath()
            ctx.fill(sand,with:.linearGradient(Gradient(colors:[Color(ink:0xf1d8ae),Color(ink:0xfbf2e0),Color(ink:0xf6ebd5)]),startPoint:CGPoint(x:0,y:g*0.8),endPoint:CGPoint(x:0,y:h)))
            if !mini {
                var lines = ctx
                lines.clip(to:sand)
                lines.clip(to:Path(CGRect(x:0,y:0,width:w,height:g+17)))
                for j in 0...13 {
                    let offset = Double(j)*5
                    var p = Path()
                    p.move(to:CGPoint(x:0,y:g*0.867+offset))
                    p.addCurve(to:CGPoint(x:w,y:g*0.905+offset),control1:CGPoint(x:w*0.38,y:g*1.04+offset),control2:CGPoint(x:w*0.6,y:g*0.795+offset))
                    let fade = Gradient(colors:[Color(ink:0xb89569).opacity(0.32),.clear])
                    lines.stroke(p,with:.linearGradient(fade,startPoint:CGPoint(x:0,y:g-7),endPoint:CGPoint(x:0,y:g+15)),lineWidth:1)
                    lines.translateBy(x:0,y:1.1)
                    lines.stroke(p,with:.linearGradient(Gradient(colors:[.white.opacity(0.52),.clear]),startPoint:CGPoint(x:0,y:g-7),endPoint:CGPoint(x:0,y:g+15)),lineWidth:1)
                    lines.translateBy(x:0,y:-1.1)
                }
                for (u,v,scale) in [(0.07,0.96,1.0),(0.93,0.935,-0.75)] {
                    var clump = ctx
                    clump.translateBy(x:w*u,y:g*v)
                    clump.scaleBy(x:scale*w/450,y:abs(scale)*w/450)
                    for _ in 0..<20 {
                        let dx = r.signed()*32, dy = -(12+r.next()*(45-abs(dx)))
                        let root = dx*0.38
                        var leaf = Path()
                        leaf.move(to:CGPoint(x:root,y:0))
                        leaf.addQuadCurve(to:CGPoint(x:dx,y:dy),control:CGPoint(x:root,y:dy*0.74))
                        leaf.addQuadCurve(to:CGPoint(x:root+3,y:0),control:CGPoint(x:root+4,y:dy*0.58))
                        clump.fill(leaf,with:.color(Color(ink:r.next()>0.5 ? 0x747852 : 0x989257)))
                    }
                    for _ in 0..<16 {
                        let x = r.signed()*38, y = r.next()*9, d = 3+r.next()*12
                        dot(&clump,x,y,d*1.4,d*0.65,Color(ink:r.next()>0.5 ? 0x97846b : 0x625f50))
                    }
                }
                // Paper flecks stop at the clear areas for the header and controls.
                for _ in 0..<3200 {
                    let x = r.next()*w, y = 100+r.next()*max(0,g-79), d = r.next()*1.5
                    dot(&ctx,x,y,d,d,Color(ink:0x725631).opacity(r.next()*0.14))
                }
            }
        }
    }
}

enum StoneArt {
    // Sunlit rim, body colour and a cool reflected shadow for each mineral.
    static let paint = [
        [0x8b9b96,0x4e6667,0x233638],
        [0xf1d0a7,0xc49973,0x78553f],
        [0xa8b6a2,0x748a78,0x364f47],
        [0x9f9c9c,0x66616a,0x302e38],
        [0xe9a481,0xc37151,0x793e32]
    ]
    static func draw(_ c: GraphicsContext, _ stone: Pebble, x: Double, y: Double, scale: Double, small: Bool) {
        let w = stone.width*scale, h = stone.depth*scale
        let pts = stone.local.map { CGPoint(x:$0.x*scale,y: -$0.y*scale) }
        var shape = Path()
        func mid(_ i: Int) -> CGPoint {
            let a = pts[i], b = pts[(i+1)%pts.count]
            return CGPoint(x:(a.x+b.x)*0.5,y:(a.y+b.y)*0.5)
        }
        shape.move(to:mid(pts.count-1))
        for j in pts.indices { shape.addQuadCurve(to:mid(j),control:pts[j]) }
        shape.closeSubpath()
        var ctx = c
        ctx.translateBy(x:x,y:y)
        ctx.rotate(by:.radians(-stone.angle))
        let colors = paint[stone.tone].map { Color(ink:$0) }
        let start = CGPoint(x:-w*0.07,y:-h*0.57), end = CGPoint(x:0,y:h*0.53)
        ctx.fill(shape,with:.linearGradient(Gradient(colors:colors),startPoint:start,endPoint:end))
        ctx.clip(to:shape)
        var r = Grain(seed:stone.seed)
        if small && w > 14 {
            var dots = Path()
            for _ in 0..<Int(w*0.8) {
                let d = 0.32+r.next()*0.55
                dots.addEllipse(in:CGRect(x:r.signed()*w*0.49,y:r.signed()*h*0.46,width:d*1.2,height:d))
            }
            ctx.fill(dots,with:.color(.white.opacity(0.42)))
        }
        if !small {
            var vein = Path()
            let shift = r.signed()*w*0.34
            ctx.scaleBy(x:r.next() > 0.5 ? 1 : -1,y:1)
            vein.move(to:CGPoint(x:shift-w*0.17,y:-h))
            vein.addCurve(to:CGPoint(x:shift+w*0.25,y:h),control1:CGPoint(x:shift,y:h*0.25),control2:CGPoint(x:shift+w*0.08,y:-h*0.12))
            ctx.stroke(vein,with:.color(.white.opacity(0.16)),lineWidth:w*(r.next()*0.03+0.004))
            ctx.translateBy(x:5,y:0)
            ctx.stroke(vein,with:.color(.white.opacity(0.23)),lineWidth:1)
            ctx.translateBy(x:-5,y:0)
            var flecks = [Path(),Path(),Path()]
            for j in 0..<280 {
                let d = (0.04+pow(r.next(),3)*0.24)*scale
                flecks[j%3].addEllipse(in:CGRect(x:r.signed()*w*0.53,y:r.signed()*h*0.55,width:d*1.35,height:d))
            }
            for j in flecks.indices {
                ctx.fill(flecks[j],with:.color([Color.white.opacity(0.5),.black.opacity(0.27),.white.opacity(0.21)][j]))
            }
            ctx.stroke(shape,with:.linearGradient(Gradient(colors:[.white.opacity(0.48),.clear,.black.opacity(0.3)]),startPoint:start,endPoint:end),lineWidth:scale*0.55)
        }
    }

    static func miniature(_ stones: [Pebble], _ ctx: GraphicsContext, _ rect: CGRect) {
        guard !stones.isEmpty else { return }
        let points = stones.flatMap(\.outline)
        let left = points.map(\.x).min()!, right = points.map(\.x).max()!
        let scale = min(rect.width/(right-left),rect.height/max(points.map(\.y).max()!,1))
        for s in stones {
            draw(ctx,s,x:rect.midX+(s.p.x-(right+left)/2)*scale,y:rect.maxY-s.p.y*scale,scale:scale,small:true)
        }
    }
}
