import SwiftUI

let gold = Color(red: 1, green: 0.825, blue: 0.49)
let ink = Color(red: 0.055, green: 0.061, blue: 0.17)
let pearl = Color(red: 1, green: 0.965, blue: 0.86)
let dim = Color(red: 0.73, green: 0.75, blue: 0.90)
let panel = Color(red: 0.085, green: 0.092, blue: 0.217)

func disk(_ center: CGPoint, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x:center.x-r, y:center.y-r, width:2*r, height:2*r))
}

func shine(_ ctx: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ color: Color, rays: Int = 4) {
    let halo = r > 7 ? r : r*1.65
    ctx.fill(disk(p,halo), with: .radialGradient(Gradient(colors:[color.opacity(0.78),color.opacity(0.2),color.opacity(0)]), center:p, startRadius:0, endRadius:halo))
    var star = Path()
    for i in 0..<(rays*2) {
        let a = CGFloat(i) * .pi / CGFloat(rays)
        let scale = i%2 == 1 ? 0.217 : (rays == 8 && i%4 == 2 ? 0.57 : 1)
        let q = p + CGPoint(x:cos(a),y:sin(a)) * (r*scale)
        if i == 0 { star.move(to:q) } else { star.addLine(to:q) }
    }
    star.closeSubpath()
    ctx.fill(star, with:.color(color))
    ctx.fill(disk(p,max(0.75,r*0.155)), with:.color(.white))
}

struct Sky: View {
    var mini = false
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            let mid = CGPoint(x:w/2,y:h/2)
            let box = Path(CGRect(origin:.zero,size:size))
            ctx.fill(box,with:.linearGradient(Gradient(colors:[ink,Color(red:0.105,green:0.109,blue:0.30),ink]),startPoint:.zero,endPoint:CGPoint(x:w,y:h)))
            var seed: UInt64 = 7181
            func rand() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1
                return CGFloat(seed >> 40) / 16777216
            }
            let violet = Color(red:0.45,green:0.26,blue:0.86)
            let blue = Color(red: 0.12,green:0.43,blue:0.94)
            for i in 0..<(mini ? 12 : 80) {
                let x = rand()
                let p = CGPoint(x:x*w,y:(0.95 - x*0.91 + (rand()-0.5)*0.49)*h)
                let r = (rand()*0.34 + 0.06)*h
                let tone = (i%3 == 0 ? blue : violet).opacity(rand()*0.105)
                ctx.fill(disk(p,r),with:.radialGradient(Gradient(colors:[tone,tone.opacity(0)]),center:p,startRadius:0,endRadius:r))
            }
            if !mini {
                for r in [h*0.405, h*0.68, h*0.697] {
                    ctx.stroke(disk(mid,r),with:.color(gold.opacity(0.145)),lineWidth:0.7)
                }
                for i in 0..<240 {
                    let a = CGFloat(i) * .pi / 120
                    let d = CGPoint(x: cos(a),y: sin(a))
                    var tick = Path()
                    tick.move(to:mid+d*(h*0.68))
                    tick.addLine(to:mid+d*(h*0.68 - (i%5 == 0 ? 8 : 3)))
                    ctx.stroke(tick,with:.color(gold.opacity(i%5 == 0 ? 0.46 : 0.23)),lineWidth:0.8)
                }
                for x in [CGFloat(24),w-24] {
                    for y in [CGFloat(23),h-23] {
                        let p = CGPoint(x:x,y:y)
                        shine(&ctx,p,6,gold.opacity(0.88))
                        var path = Path()
                        let dx: CGFloat = x < w/2 ? 1 : -1
                        let dy: CGFloat = y < h/2 ? 1 : -1
                        path.move(to:p+CGPoint(x:dx*9,y:0))
                        path.addLine(to:p+CGPoint(x:dx*38,y:0))
                        path.move(to:p+CGPoint(x:0,y:dy*9))
                        path.addLine(to:p+CGPoint(x:0,y:dy*28))
                        ctx.stroke(path,with:.color(gold.opacity(0.47)),lineWidth:0.7)
                    }
                }
            }
            for i in 0..<(mini ? 53 : 1080) {
                let p = CGPoint(x:rand()*w,y:rand()*h)
                if mini {
                    if w > h*1.65 && p.x > w*0.41 && abs(p.y-h/2) < min(17,h*0.26) { continue }
                    if w <= h*1.65 && p.y > h*0.50 { continue }
                }
                let color = (i%4 == 0 ? gold : Color.white).opacity(0.15+rand()*0.59)
                if i%53 == 0 && !mini { shine(&ctx,p,2+rand()*1.9,color) }
                else { ctx.fill(disk(p,0.28+pow(rand(),4)*(mini ? 0.48 : 0.72)),with:.color(color)) }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct NorthStar: View {
    var color = gold
    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width,size.height)/2
            let p = CGPoint(x:size.width/2,y:size.height/2)
            ctx.stroke(disk(p,r*0.68),with:.color(color.opacity(0.67)),lineWidth:0.9)
            ctx.stroke(disk(p,r*0.88),with:.color(color.opacity(0.55)),style:StrokeStyle(lineWidth:1,dash:[1,3]))
            shine(&ctx,p,r,color,rays:8)
            for i in 0..<4 {
                let a = CGFloat(i) * .pi / 2 + .pi/4
                ctx.fill(disk(p+CGPoint(x:cos(a),y:sin(a))*(r*0.88),max(1,r*0.064)),with:.color(pearl))
            }
        }
    }
}

struct MiniMap: View {
    let map: SkyMap
    var body: some View {
        let stars = map.visible
        let marks = map.colors
        Canvas { ctx,size in
            let w = size.width, h = size.height
            let center = CGPoint(x:w/2,y:h/2)
            let r = min(12,min(h,w)*0.20)
            if stars.count == 1 {
                let radius = min(w,h)*0.415
                ctx.stroke(disk(center,radius*0.77),with:.color(gold.opacity(0.62)),lineWidth:0.9)
                shine(&ctx,center,radius,gold,rays:8)
                for i in [1.0, 3.0, 5.0, 7.0] {
                    let a = i*Double.pi/4
                    ctx.fill(disk(center+CGPoint(x:cos(a),y:sin(a))*radius,1),with:.color(pearl))
                }
                return
            }
            let area = stars.reduce(CGRect.null) { $0.union(CGRect(origin:$1.point,size:CGSize(width:1,height:1))) }
            let scale = min((w-2*r)/area.width,(h-2*r)/area.height)
            let positions = Dictionary(uniqueKeysWithValues:stars.map { ($0.id,center+($0.point-CGPoint(x:area.midX,y:area.midY))*scale) })
            var lines = Path()
            for item in stars {
                if let a = positions[item.parent ?? -1],let b = positions[item.id] {
                    lines.move(to:a)
                    lines.addLine(to:b)
                }
            }
            ctx.stroke(lines,with:.color(gold.opacity(0.84)),lineWidth:0.91)
            for s in stars.reversed() {
                guard let p = positions[s.id] else { continue }
                let tone = marks[s.id]?.color ?? gold
                if s.id == 0 { shine(&ctx,p,r,tone,rays:8) }
                else if s.parent == 0 { shine(&ctx,p,max(2,r*0.55),tone) }
                else { ctx.fill(disk(p,max(0.95,r*0.17)),with:.color(tone)) }
            }
        }
    }
}
