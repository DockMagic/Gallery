import SwiftUI

extension Garden {
    func lattice(_ g: inout GraphicsContext) {
        g.fill(Path(bed),with:.linearGradient(Gradient(colors:[ink(0xDFBB87),ink(0xFFECC3),ink(0xEAC794)]),
                                              startPoint:.zero,endPoint:pt(0,size.height)))
        let pitch = min(34,max(20,breadth*0.4))
        for direction: CGFloat in [-1,1] {
            var slats = Path()
            for x in stride(from:-size.height, through:size.width+size.height,by:pitch) {
                slats.move(to:pt(x,0))
                slats.addLine(to:pt(x+direction*size.height,size.height))
            }
            g.stroke(slats.offsetBy(dx:0,dy:1.3),with:.color(ink(0x96643F,0.62)),lineWidth:4.7)
            g.stroke(slats,with:.color(.white),lineWidth:3.8)
        }
    }

    func frame(_ g: inout GraphicsContext) {
        // Only the continuous border needs a cutout. Fit each leaf and
        // flower as a whole before drawing it in the free space.
        for rect in obstacles {
            var gate = Path(bed)
            gate.addRect(rect.insetBy(dx:-0.12,dy:-0.12))
            g.clip(to:gate,style:FillStyle(eoFill:true))
        }
        let railEdge = Path(roundedRect:bed.insetBy(dx:1.5,dy:1.5),cornerRadius:6.5)
        g.stroke(railEdge,with:.color(ink(0xA97F49,0.7)),lineWidth:4)
        g.stroke(railEdge,with:.color(.white),lineWidth:2.8)
        let w = size.width, h = size.height
        func sprout(_ base:Point,_ tip:Point,_ light:Bool) {
            let length = hypot(base.x-tip.x,base.y-tip.y)
            let pad = 0.30*length
            let box = CGRect(x:min(base.x,tip.x)-pad,y:min(base.y,tip.y)-pad,
                             width:abs(base.x-tip.x)+2*pad,height:abs(base.y-tip.y)+2*pad)
            if clear(box) { leaf(g,base,tip,light:light) }
        }
        func cane(_ path: Path,_ width: CGFloat) {
            g.stroke(path,with:.color(ink(0x155132)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            g.stroke(path.offsetBy(dx:0.18,dy:-0.28),with:.color(ink(0x74A638)),lineWidth:width*0.38)
        }
        // Two upright climbing stems, even on the narrowest side rails.
        for right in [false,true] {
            func stalk(_ y:CGFloat) -> Point {
                let wave = sin(y/10 + (right ? 1 : 4))
                let x = side ? 1.5+0.54*wave : 4.7+2.6*wave
                return pt(right ? w-x : x,y)
            }
            var stem = Path()
            stem.move(to:pt(right ? w-9 : 9,2))
            for y in stride(from:6.0,through:h-6,by:2.0) { stem.addLine(to:stalk(y)) }
            stem.addLine(to:pt(right ? w-8 : 8,h-2))
            cane(stem,side ? 1.8 : 2.25)
            if !side {
                for y in stride(from:24.0,through:h-4,by:15.0) {
                    let p = stalk(y)
                    sprout(p,pt(p.x+(right ? -2 : 2),y-10),sin(y)>0)
                }
            }
        }
        if !side {
            func rail(_ x:CGFloat) -> CGFloat { 3.1+1.42*sin(x/13) }
            var stem = Path()
            stem.move(to:pt(4,6))
            for x in stride(from:6.0,through:w-6,by:2.0) { stem.addLine(to:pt(x,rail(x))) }
            stem.addLine(to:pt(w-4,6))
            cane(stem,2.05)
            for x in stride(from:14.0,through:w-24,by:18.0) {
                let y = 3+0.45*sin(x/13)
                sprout(pt(x,y),pt(x+8.0,3.0),sin(x/13)>0)
            }
        }
        for shoot in shoots {
            let box = shoot.bounds
            let x = box.midX, y = box.midY
            let sign: CGFloat = x < w/2 ? 1 : -1
            var twig = Path()
            if side && box.width > box.height*1.15 {
                // A short branch grows into the horizontal gap from the rail.
                twig.move(to:pt(sign > 0 ? 1.5 : w-1.5,y))
                twig.addQuadCurve(to:shoot.base,control:pt(x-sign*6,y+2.4))
                cane(twig,1.5)
                let reach = min(9,box.height*1.58)
                sprout(pt(x-sign*3,y),pt(x-sign*(3+reach),y),false)
                sprout(pt(x+sign*3,y),pt(x+sign*(3+reach),y),true)
            } else if box.height > 7 {
                if !side {
                    var tendril = Path()
                    tendril.move(to:pt(x-2,3))
                    tendril.addQuadCurve(to:shoot.base,control:pt(x+3,y*0.42))
                    if clear(tendril.boundingRect.insetBy(dx:-1,dy:-1)) { cane(tendril,1.6) }
                }
                let reach = min(h-y-2,box.height*1.78)
                twig.move(to:shoot.base)
                twig.addCurve(to:pt(x,y+reach),control1:pt(x-4,y+reach*0.38),control2:pt(x+4,y+reach*0.72))
                if clear(twig.boundingRect.insetBy(dx:-1,dy:-1)) { cane(twig,1.7) }
                let length = min(13,box.width*0.83)
                let root = pt(x,y+box.height*0.36)
                for dir: CGFloat in [-1,1] {
                    let tip = pt(x+dir*length*0.67,root.y+length*0.76)
                    sprout(root,tip,dir > 0)
                    if box.width < 15 {
                        let a = pt(x,y+box.height*(dir > 0 ? 0.5 : 1.05))
                        sprout(a,pt(x+dir*1.65,a.y+length),dir < 0)
                    }
                }
                if side && box.width > 14 {
                    sprout(pt(x,y+5),pt(x+sign*9,y+8),true)
                    sprout(pt(x,y+5),pt(x-sign*10,y+8),false)
                }
            }
        }
    }

    func plate(_ g: inout GraphicsContext,rect r: CGRect,active:Bool,pressed:Bool,small:Bool) {
        let corner = min(11,min(r.width,r.height)*0.24)
        let p = Path(roundedRect:r,cornerRadius:corner)
        let wash = active ? ink(pressed ? 0xFFB7A0 : 0xFFDDC9) : ink(0xFFFEF0)
        g.fill(p,with:.color(wash.opacity(small ? 0.72 : active ? 0.78 : 0.71)))
        g.stroke(p,with:.color(.white.opacity(0.94)),lineWidth:1.35)
        if active {
            let contour = Path(roundedRect:r.insetBy(dx:0.55,dy:0.55),cornerRadius:corner)
            g.stroke(contour,with:.color(ink(pressed ? 0xB82D47 : 0xED594A)),lineWidth:2.65)
            g.stroke(Path(roundedRect:r.insetBy(dx:2.3,dy:2.3),cornerRadius:corner-1.5),
                     with:.color(.white.opacity(0.88)),lineWidth:1)
        }
    }
}

struct Drift {
    let x: CGFloat
    let y: CGFloat
    let angle: Double
    let alpha: Double

    init?(time:Double,origin:Point,distance:CGFloat,phase:Int,sway:CGFloat = 12) {
        let cycle = time.truncatingRemainder(dividingBy:18)
        let t = (cycle - (phase == 0 ? 1 : 2.8))/4.8
        guard t > 0 && t < 1 else { return nil }
        x = origin.x + (7*sin(t*7.5) + (phase == 0 ? -5 : 5)*t)*sway/12
        y = origin.y + distance*t
        angle = t*4.4 + sin(8*t)*0.6
        alpha = min(1,t*6,(1-t)*5)
    }
}

extension Garden {
    struct Route {
        let origin: Point
        let distance: CGFloat
        let sway: CGFloat
        let radius: CGFloat
        var bounds: CGRect {
            let half = radius+sway
            return CGRect(x:origin.x-half,y:origin.y-radius,width:2*half,height:distance+2*radius)
        }
    }

    // Reserve a full turning circle plus the maximum lateral drift on
    // both sides. Narrow gaps lose sway first, then shrink the petal.
    mutating func drop(in slot:CGRect,below start:CGFloat) {
        let half = min(18,slot.width/2-0.4)
        let end = slot.maxY-2
        let top = start+0.5
        let radius = min(6,half*0.86,(end-top-8.25)/2)
        let y = top+radius
        let distance = min(95,end-y-radius)
        guard radius >= 3, distance >= 8 else { return }
        let route = Route(origin:pt(slot.midX,y),distance:distance,sway:half-radius,radius:radius)
        guard clear(route.bounds), !shoots.contains(where: { $0.bounds.intersects(route.bounds) }) else { return }
        routes.append(route)
    }

    func petals(_ g: inout GraphicsContext,time:Double,routes:[Route]) {
        guard !routes.isEmpty, time.truncatingRemainder(dividingBy:18) < 7.6 else { return }
        for phase in 0...1 {
            let count = routes.count
            let route = routes[(Int(abs(time/18)) + phase*max(1,count/2)) % count]
            guard let p = Drift(time:time,origin:route.origin,distance:route.distance,phase:phase,sway:route.sway) else { continue }
            var petal = Path()
            petal.move(to:pt(-5,-2))
            petal.addCurve(to:pt(5,-3),control1:pt(-3,-5),control2:pt(2,0))
            petal.addQuadCurve(to:pt(-1,4),control:pt(4,4))
            petal.addQuadCurve(to:pt(-5,-2),control:pt(-5,3))
            var ctx = g
            ctx.translateBy(x:p.x,y:p.y)
            ctx.rotate(by:.radians(p.angle))
            ctx.scaleBy(x:route.radius/6,y:route.radius/6)
            ctx.opacity = p.alpha
            ctx.fill(petal,with:.linearGradient(Gradient(colors:[ink(0xFFAEAD),ink(0xE7365B)]),startPoint:pt(0,-3),endPoint:pt(0,4)))
        }
    }
}
