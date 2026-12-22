import SwiftUI

enum Ink {
    static let night = Color(red:0.035,green:0.16,blue:0.19)
    static let dark = Color(red:0.025,green:0.21,blue:0.235)
    static let paper = Color(red:1,green:0.947,blue:0.81)
    static let gold = Color(red:1,green:0.735,blue:0.15)
    static let amber = Color(red:0.84,green:0.41,blue:0.10)
    static let teal = Color(red:0.035,green:0.55,blue:0.54)
    static let sea = Color(red:0.30,green:0.81,blue:0.71)
    static let deep = Color(red:0.02,green:0.35,blue:0.39)
    static let coral = Color(red:1,green:0.48,blue:0.30)
}
func circle(_ p: V, _ r: Double) -> Path {
    Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
}
func line(_ ps: [V], close: Bool = false) -> Path {
    var path = Path()
    for (i,p) in ps.enumerated() {
        if i == 0 { path.move(to:p.point) } else { path.addLine(to:p.point) }
    }
    if close { path.closeSubpath() }
    return path
}
func spark(_ p: V, _ r: Double, points: Int = 4) -> Path {
    line((0..<(2*points)).map { i in
        let scale = i%2 == 0 ? 1.0 : (points == 4 ? 0.29 : 0.48)
        return p + V.polar(Double(i)*Double.pi/Double(points)-Double.pi/2,r*scale)
    },close:true)
}
extension GraphicsContext {
    func fillInk(_ path: Path, _ color: Color) { fill(path,with:.color(color)) }
    func outline(_ path: Path, _ color: Color, _ width: Double = 1) {
        stroke(path,with:.color(color),lineWidth:width)
    }
    func arc(_ p: V, _ r: Double, _ a: Double, _ b: Double, _ color: Color, _ width: Double) {
        var path = Path()
        path.addArc(center:p.point,radius:r,startAngle:.radians(a),endAngle:.radians(b),clockwise:false)
        outline(path,color,width)
    }
    func aura(_ p: V, _ r: Double, _ color: Color) {
        fill(circle(p,r),with:.radialGradient(Gradient(colors:[color,.clear]),center:p.point,startRadius:0,endRadius:r))
    }

    func sky() {
        fillInk(Path(CGRect(x:0,y:0,width:650,height:346)),Ink.night)
        // Sparse deterministic ink flecks and a halftone sweep in opposite corners.
        var seed: UInt64 = 7431
        func rand() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed % 65536)/65536
        }
        var grain = Path()
        for i in 0..<1800 {
            let p = V(rand()*650,rand()*346)
            if i < 180 {
                let r = 0.45+rand()*0.85
                fillInk(circle(p,r),(i%4 == 0 ? Ink.sea : Ink.paper).opacity(rand()*0.60+0.18))
            } else { grain.addPath(circle(p,rand()*0.65)) }
        }
        fillInk(grain,Ink.paper.opacity(0.12))
        for center in [V(-64,-162),V(720,512)] {
            var dots = Path()
            for y in stride(from: 2, to: 346, by: 5) {
                for x in stride(from: 2+y%2*2, to: 650, by: 5) {
                    let p = V(Double(x),Double(y))
                    let r = (322-(p-center).length)*0.013
                    if r > 0.22 { dots.addPath(circle(p,r)) }
                }
            }
            fillInk(dots,Ink.sea.opacity(0.24))
            for r in [285.0,295,324] { outline(circle(center,r),Ink.sea.opacity(0.19),0.85) }
        }
        for (i,p) in [V(64,78),V(168,42),V(387,61),V(525,80),V(45,278),V(183,280),V(408,311),V(530,271),V(609,225)].enumerated() {
            fillInk(spark(p,i%3 == 0 ? 6 : 3.8),i%2 == 0 ? Ink.paper.opacity(0.8) : Ink.sea)
        }
    }

    func planet(_ b: Planet, gold: Bool = false, tile: Bool = false) {
        let moon = b.mass < 0
        let r = b.radius
        let c = b.center
        var g = self
        g.translateBy(x:c.x,y:c.y)
        g.rotate(by:.degrees(moon ? 14 : -19))
        let o = V(0,0)
        let disc = circle(o,r)
        let light = moon ? Ink.coral : gold ? Ink.gold : Ink.sea
        let mid = moon ? Color(red:0.77,green:0.24,blue:0.16) : gold ? Ink.amber : Ink.teal
        let shade = moon ? Color(red:0.48,green:0.18,blue:0.14) : gold ? Color(red:0.62,green:0.28,blue:0.075) : Ink.deep
        if !tile {
            g.outline(circle(o,r+5),light.opacity(0.42),1)
            g.stroke(circle(o,r+10),with:.color(light.opacity(0.5)),style:StrokeStyle(lineWidth:1,dash:[2,6]))
            if moon {
                for i in 0..<8 {
                    var mark = g
                    mark.rotate(by:.degrees(Double(i)*45))
                    mark.outline(line([V(r+11,-4),V(r+15,0),V(r+11,4)]),Ink.coral,2)
                }
            }
        }
        let ring = Path(ellipseIn:CGRect(x:-r*1.59,y:-r*0.32,width:r*3.18,height:r*0.64))
        if !moon && !tile {
            g.outline(ring,Ink.paper.opacity(0.74),2)
            g.outline(Path(ellipseIn:CGRect(x:-r*1.78,y:-r*0.4,width:r*3.56,height:r*0.8)),light.opacity(0.57),1)
        }
        g.fillInk(disc,light)
        var surface = g
        surface.clip(to:disc)
        if moon {
            for (x,y,s) in [(-0.45,-0.54,0.27),(0.53,-0.36,0.18),(-0.36,0.38,0.32),(0.44,0.57,0.22)] {
                let p = V(x*r,y*r)
                surface.fillInk(circle(p,s*r),mid)
                surface.arc(p,s*r,0.2,2.6,Ink.paper.opacity(0.6),1.3)
            }
        } else {
            let bands: [(Double,Double,Color)] = tile ?
                [(-0.48,0.105,Ink.paper),(-0.21,0.14,mid),(0.37,0.28,mid)] :
                [(-0.85,0.05,Ink.paper),(-0.68,0.16,mid),(-0.47,0.04,mid),(-0.30,0.075,Ink.paper.opacity(0.76)),(-0.12,0.19,mid),(0.13,0.04,mid),(0.30,0.20,mid),(0.56,0.12,mid),(0.76,0.22,mid)]
            for (h,w,ink) in bands {
                var stripe = Path()
                stripe.move(to:CGPoint(x:-1.12*r,y:h*r))
                stripe.addQuadCurve(to:CGPoint(x:1.12*r,y:h*r),control:CGPoint(x:0,y:(h+0.32)*r))
                surface.outline(stripe,ink,r*w)
            }
        }
        var shadow = surface
        shadow.clip(to:circle(V(-0.39*r,-0.36*r),r*1.11),style:FillStyle(eoFill:true), options:.inverse)
        shadow.fillInk(disc,shade.opacity(0.78))
        if !tile {
            var dots = Path()
            for y in stride(from:-r,through:r,by:3.5) {
                for x in stride(from:-r,through:r,by:3.5) {
                    let d = (x+y)/r
                    if d > -0.1 { dots.addPath(circle(V(x,y),min(1.55,0.45+d))) }
                }
            }
            surface.fillInk(dots,Ink.night.opacity(0.55))
            g.outline(disc,light,1.4)
            g.arc(o,r-2,3.6,4.84,Ink.paper,1.6)
        }
        if !moon && !tile {
            var front = g
            front.clip(to:Path(CGRect(x:-2*r,y:0,width:4*r,height:r)))
            front.outline(ring,Ink.night,6)
            front.outline(ring,Ink.paper,3)
        }
    }

    func portal(_ p: V, _ radius: Double, _ t: Double, hole: Bool = false) {
        let hue = hole ? Ink.sea : Ink.gold
        aura(p,radius*2,hue.opacity(0.52+0.12*sin(t*2)))
        fillInk(circle(p,radius-2),Ink.night)
        outline(circle(p,radius),hue,4)
        outline(circle(p,radius-3),Ink.paper,1.25)
        if hole {
            for j in 0..<3 {
                var s = Path()
                for i in 0...30 {
                    let u = Double(i)/30
                    let pt = p + V.polar(t+Double(j)*2.094+u*3.5,u*(radius-4))
                    if i == 0 { s.move(to:pt.point) } else { s.addLine(to:pt.point) }
                }
                outline(s,hue,1.8)
            }
        } else {
            for j in 0..<4 {
                let a = t*0.42+Double(j)*Double.pi/2
                arc(p,radius+7,a+0.18,a+1.39,hue,2)
                fillInk(spark(p+V.polar(a,radius+7),5.3),Ink.paper)
            }
            for i in 0..<24 {
                let a = Double(i)*Double.pi/12
                outline(line([p+V.polar(a,radius-6),p+V.polar(a,radius-9)]),hue,1)
            }
        }
    }

    func dust(_ p: V) {
        aura(p,21,Ink.gold.opacity(0.32))
        outline(spark(p,11),Ink.night,3)
        fillInk(spark(p,11),Ink.gold)
        fillInk(spark(p,5),Ink.paper)
        fillInk(circle(p+V(8,-6),1.5),Ink.paper)
        fillInk(circle(p+V(-8,5),1.1),Ink.gold)
    }

    func pad(_ p: V, _ a: Double) {
        fillInk(circle(p,19),Ink.deep)
        outline(circle(p,19),Ink.sea,1.8)
        arc(p,25,a+1.65,a+4.63,Ink.gold,4)
        arc(p,30,a+1.95,a+4.33,Ink.paper,1)
        for i in -2...2 {
            let angle = a + Double.pi + Double(i)*0.41
            outline(line([p+V.polar(angle,31),p+V.polar(angle,35)]),Ink.gold,1.8)
        }
    }

    func ship(_ p: V, _ a: Double, parked: Bool) {
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.rotate(by:.radians(a))
        if !parked { g.scaleBy(x:0.68,y:0.68) }
        g.fillInk(line([V(-9,-3),V(-21,0),V(-9,3)],close:true),Ink.gold)
        g.fillInk(line([V(4,0),V(-12,-12),V(-9,0),V(-12,12)],close:true),Ink.gold)
        let hull = line([V(17,0),V(6,-5),V(-9,-5),V(-9,5),V(6,5)],close:true)
        g.outline(hull,Ink.night,2)
        g.fillInk(hull,Ink.paper)
        g.fillInk(circle(V(3,0),3.2),Ink.night)
        g.fillInk(circle(V(3,0),1.9),Ink.teal)
    }
}
