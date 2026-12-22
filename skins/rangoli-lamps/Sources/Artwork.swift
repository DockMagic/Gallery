import SwiftUI

extension GraphicsContext {
    mutating func pool(_ p: CGPoint, _ r: CGFloat, _ color: Color) {
        let box = CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)
        fill(Path(ellipseIn:box),with:.radialGradient(Gradient(colors:[color,color.opacity(0.36),color.opacity(0)]),center:p,startRadius:0,endRadius:r))
    }

    mutating func stone(_ plan: FloorPlan) {
        let size = plan.size
        let whole = CGRect(origin:.zero,size:size)
        fill(Path(whole),with:.linearGradient(Gradient(colors:[Spice.rgb(0x381A20),Spice.rgb(0x593430),Spice.rgb(0x311C22),Spice.rgb(0x23121B)]),
            startPoint:.zero,endPoint:plan.bottom ? CGPoint(x:0,y:size.height) : CGPoint(x:size.width,y:0)))
        // Static, seeded mineral strata and grain do not change with the flames.
        var seed: UInt64 = 3487
        func noise() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat((seed >> 12) & 65535) / 65536
        }
        let length = plan.bottom ? size.width : size.height
        let breadth = plan.bottom ? size.height : size.width
        func point(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
            plan.bottom ? CGPoint(x:u,y:v) : CGPoint(x:v,y:u)
        }
        for n in 0..<Int(length/14)+1 {
            let p = point(noise()*length,noise()*breadth)
            pool(p,18+noise()*64,(n%3 == 0 ? Spice.orange : Color.black).opacity(0.19))
        }
        for i in 0..<Int(length/11)+1 {
            var vein = Path()
            let u = noise()*length, v = noise()*breadth
            var dy: CGFloat = 0
            for j in 0...15 {
                dy += noise()*4-2
                let p = point(u+CGFloat(j)*5, v+dy-CGFloat(j)*1.4)
                if j == 0 { vein.move(to:p) } else { vein.addLine(to:p) }
            }
            stroke(vein,with:.color((i%3 == 0 ? Spice.parchment : Color.black).opacity(0.058)),lineWidth:0.45+noise()*1.3)
        }
        for shade in 0..<4 {
            var dust = Path()
            for _ in 0..<Int(size.width*size.height/42) {
                let s = 0.35+noise()*0.85
                dust.addRect(CGRect(x:noise()*size.width,y:noise()*size.height,width:s,height:s*0.82))
            }
            fill(dust,with:.color([Spice.white.opacity(0.09),Color.black.opacity(0.2),Spice.orange.opacity(0.19),Spice.parchment.opacity(0.1)][shade]))
        }
        for l in plan.lamps { pool(l.wick, l.width*2.2, Spice.orange.opacity(0.68)) }
        for f in plan.flowers { pool(f.center,f.diameter,Spice.pink.opacity(0.3)) }
    }

    mutating func plate(_ r: CGRect, active: Bool, pressed: Bool) {
        let radius = min(9, min(r.width,r.height)*0.23)
        let shape = Path(roundedRect:r,cornerRadius:radius)
        fill(shape,with:.linearGradient(Gradient(colors:[Spice.rgb(0x21101A).opacity(0.50),Spice.rgb(0x170D15).opacity(0.66)]),
            startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
        if active {
            var light = self
            light.clip(to:shape)
            light.fill(shape, with:.linearGradient(Gradient(colors:[Spice.pink.opacity(0.23),Spice.orange.opacity(pressed ? 0.25 : 0.19),Spice.gold.opacity(0.17)]),startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))
            for k in [5.0,3.0,2.0] {
                light.stroke(shape,with:.color(Spice.gold.opacity(0.09)),lineWidth:k)
            }
        }
        stroke(shape,with:.color(active ? Spice.gold : Spice.parchment.opacity(0.26)),lineWidth:active ? 1.1 : 0.8)
    }

    mutating func dot(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat, _ c: Color) {
        fill(Path(ellipseIn:CGRect(x:x-d/2,y:y-d/2,width:d,height:d)),with:.color(c))
    }

    // A tapered powder stroke with a rounded heel, pointing along +x.
    mutating func petal(_ x: CGFloat, _ y: CGFloat, _ length: CGFloat, _ width: CGFloat,
                        _ angle: CGFloat, _ color: Color) {
        var g = self
        g.translateBy(x:x,y:y)
        g.rotate(by:.radians(angle))
        var p = Path()
        p.move(to:.zero)
        for sign: CGFloat in [1,-1] {
            let a = CGPoint(x:length*0.16,y:sign*width*0.74)
            let b = CGPoint(x:length*0.59,y:sign*width*0.54)
            p.addCurve(to:sign > 0 ? CGPoint(x:length,y:0) : .zero,
                       control1:sign > 0 ? a : b,control2:sign > 0 ? b : a)
        }
        g.fill(p,with:.color(color))
    }

    mutating func bloom(_ f: Blossom) {
        var g = self
        g.translateBy(x:f.center.x,y:f.center.y)
        let d = f.diameter
        let large = d >= 15
        let count = large ? 12 : 8
        let main = f.cool ? Spice.aqua : Spice.pink
        g.dot(0,0,d*0.85,Spice.rgb(0x651439))
        for i in 0..<count {
            let a = CGFloat(i) * 2 * .pi / CGFloat(count)
            let c = i%2 == 0 ? main : (large ? Spice.white : Spice.gold)
            g.petal(0,0,d*0.5,large ? d*0.149 : d*0.23,a,c)
            if large {
                let b = a + .pi/12
                g.dot(cos(b)*d*0.44,sin(b)*d*0.44,d*0.075,Spice.gold)
            }
        }
        if large {
            g.dot(0,0,d*0.48,Spice.rgb(0x651439))
            for i in 0..<6 { g.petal(0,0,d*0.28,d*0.14,CGFloat(i)*(.pi/3),f.cool ? Spice.pink : Spice.aqua) }
        }
        g.dot(0,0,d*0.24,Spice.white)
    }

    mutating func leaves(_ f: Blossom, progress: CGFloat?) {
        guard f.wings >= 5 else { return }
        var g = self
        g.translateBy(x:f.center.x,y:f.center.y)
        for sign: CGFloat in [-1,1] {
            let y = sign*f.diameter*0.57
            let a = sign*CGFloat.pi/2
            if let progress {
                for k in -1...1 {
                    let t = Garland.opening(progress,k == 0 ? 0.75 : 0.92)
                    let l = (k == 0 ? f.wings : f.wings*0.68)*t
                    let color = k == 0 ? Spice.white : (f.cool ? Spice.pink : Spice.aqua)
                    let angle = min(0.5,atan2(f.diameter*0.43,f.wings*0.68))
                    g.petal(0,y,l,3.3*t,a+CGFloat(k)*angle,color)
                }
            } else {
                g.petal(0,y,f.wings*0.84,4.5,a,f.cool ? Spice.pink : Spice.aqua)
            }
        }
    }

    mutating func bowl(_ l: Diya) {
        var g = self
        g.translateBy(x:l.base.x,y:l.base.y-l.bowl)
        g.scaleBy(x:l.width/20,y:l.bowl/8)
        var clay = Path()
        clay.move(to:CGPoint(x:-10,y:0.9))
        clay.addCurve(to:CGPoint(x:10,y:0.9),control1:CGPoint(x:-7,y:10.2),control2:CGPoint(x:7,y:10.2))
        clay.closeSubpath()
        g.fill(clay,with:.linearGradient(Gradient(colors:[Spice.gold,Spice.orange,Spice.rgb(0xAD261C)]),startPoint:.zero,endPoint:CGPoint(x:0,y:8)))
        g.stroke(clay,with:.color(Spice.rgb(0xFF9452)),lineWidth:0.6)
        g.fill(Path(ellipseIn:CGRect(x:-9.8,y:0.2,width:19.6,height:2.5)),with:.color(Spice.rgb(0x91200D)))
        var rim = Path()
        rim.move(to:CGPoint(x:-9.6,y:0.7))
        rim.addQuadCurve(to:CGPoint(x:9.6,y:0.7),control:CGPoint(x:0,y:4.6))
        g.stroke(rim,with:.color(Spice.cream),lineWidth:1.15)
        g.dot(0,5.1,2.4,Spice.gold)
        if l.width > 15 {
            g.dot(-4.1,4.5,1.6,Spice.gold)
            g.dot(4.1,4.5,1.6,Spice.gold)
        }
    }

    mutating func flame(_ l: Diya, time: Double, bright: Bool) {
        let wave = l.flicker(time)
        let h = l.height * wave.lift * (bright ? 1 : 0.79)
        let w = l.flameWidth * (bright ? 1 : 0.76)
        var g = self
        g.translateBy(x:l.wick.x,y:l.wick.y)
        let center = CGPoint(x:0,y:-h*0.45)
        g.pool(center,h*0.96,Spice.gold.opacity(bright ? 1 : 0.43))
        if bright { g.pool(center,h*0.54,Spice.cream.opacity(0.84)) }
        g.scaleBy(x:w,y:h)
        var p = Path()
        p.move(to:.zero)
        let tip = CGPoint(x:wave.lean,y:-1)
        p.addCurve(to:tip,control1:CGPoint(x:-0.89,y:-0.18),control2:CGPoint(x:-0.24,y:-0.55))
        p.addCurve(to:.zero,control1:CGPoint(x:0.18,y:-0.58),control2:CGPoint(x:0.93,y:-0.24))
        g.fill(p,with:.linearGradient(Gradient(colors:[Spice.orange,bright ? Spice.cream : Spice.gold,Spice.white]),startPoint:.zero,endPoint:tip))
        g.scaleBy(x:0.54,y:0.67)
        g.fill(p,with:.color(.white))
    }
}

enum Garland {
    static let duration = 0.88
    static func opening(_ progress: CGFloat, _ distance: CGFloat) -> CGFloat {
        let t = max(0,min(1,(progress-0.76*distance)/0.24))
        return t*t*(3-2*t)
    }
}

extension GraphicsContext {
    // Local y goes from the outside toward the plate. Adjacent fans
    // unfold in pairs, meeting at their tips.
    mutating func spray(_ length: CGFloat, _ depth: CGFloat, progress: CGFloat?) {
        guard length >= 12 && depth >= 2 else { return }
        let units = max(1,Int(length/(progress == nil ? 42 : 25)))
        let span = length/CGFloat(units)
        let center = depth/2
        for k in 0..<units {
            let x = span*(CGFloat(k)+0.5)
            let primary = min(k,units-1-k)%2 == 0 ? Spice.pink : Spice.aqua
            let other = primary == Spice.pink ? Spice.aqua : Spice.pink
            if let progress {
                let t = Garland.opening(progress,abs(2*x/length-1)*0.88)
                guard t > 0 else { continue }
                let height = min(depth,6)
                let count = depth < 4 ? 1 : 2
                for sign: CGFloat in [-1,1] {
                    let a: CGFloat = sign == 1 ? 0 : .pi
                    for row in 0..<count {
                        let pos = CGFloat(row+1)/CGFloat(count+1)
                        let offset = span*pos*0.49
                        let distance = abs((x+sign*offset)*2/length-1)
                        let open = Garland.opening(progress,distance)
                        let run = span * (row == 0 && count == 2 ? 0.28 : 0.465)
                        let rise = height * (row == 0 && count == 2 ? 0.70 : 0.20)
                        let color = row == 0 ? primary : other
                        petal(x+sign*1.5,depth*(count == 2 ? 0.73 : 0.6),hypot(run,rise)*open,
                              (count == 1 ? height*0.92 : height*0.54)*open,
                              a-sign*atan2(rise,run),color)
                    }
                }
                dot(x,center,min(depth,4.5)*t,Spice.white)
                if count == 2 && k < units-1 { dot(x+span/2,center,3.4*t,Spice.gold) }
            } else {
                for sign: CGFloat in [-1,1] {
                    let a: CGFloat = sign == 1 ? 0 : .pi
                    let l = min(9,span*0.32)
                    petal(x+sign*2,center,l,depth*0.93,a,primary)
                    if span > 27 {
                        petal(x+sign*(l+3),center,span*0.5-l-4,depth*0.48,a,Spice.gold)
                    }
                }
                dot(x,center,min(depth,4.2),Spice.cream)
            }
        }
    }

    mutating func border(_ r: CGRect, plan: FloorPlan, progress: CGFloat?, focus: CGRect?) {
        if progress == nil && focus == r { return }
        let bottom = plan.bottom
        for far in [true,false] {
            var g = self
            if bottom {
                let depth = min(7,far ? plan.size.height-r.maxY : r.minY)
                g.translateBy(x:r.minX+6,y:far ? r.maxY+depth : r.minY-depth)
                g.scaleBy(x:1,y:far ? -1 : 1)
                g.spray(r.width-12,depth,progress:progress)
            } else {
                let side = min(6,far ? plan.size.width-r.maxX : r.minX)
                g.translateBy(x:far ? r.maxX+side : r.minX-side,y:r.minY+1)
                g.rotate(by:.degrees(90))
                g.scaleBy(x:1,y:far ? 1 : -1)
                g.spray(r.height-2,side,progress:progress)
            }
        }
        if !bottom {
            for above in [true,false] {
                let y = above ? r.minY : r.maxY
                let obstacles = plan.blocked + plan.lamps.map(\.bodyFrame)
                let edge = above ? (obstacles.map(\.maxY).filter { $0 <= y }.max() ?? 0) :
                    (obstacles.map(\.minY).filter { $0 >= y }.min() ?? plan.size.height)
                let gap = min(6,abs(edge-y))
                if progress == nil {
                    if above && r.minY != plan.tiles.map(\.minY).min() { continue }
                    if !above && focus?.minY == edge { continue }
                }
                var g = self
                g.translateBy(x:r.minX+2,y:above ? y-gap : y+gap)
                g.scaleBy(x:1,y:above ? 1 : -1)
                g.spray(r.width-4,gap,progress:progress)
            }
        }

        if let progress {
            // A translucent scallop of lamplight echoes the powder just
            // inside the bevel. The bright particles stay on the outside.
            for edge in 0..<4 {
                var g = self
                let hor = edge%2 == 0
                let len = hor ? r.width : r.height
                let x = edge == 1 || edge == 2 ? r.maxX : r.minX
                let y = edge >= 2 ? r.maxY : r.minY
                g.translateBy(x:x,y:y)
                g.rotate(by:.degrees(Double(edge)*90))
                let n = max(1,Int((len-12)/11))
                let span = (len-12)/CGFloat(n)
                for i in 0..<n {
                    let u = 6+span*(CGFloat(i)+0.5)
                    let t = Garland.opening(progress,abs(2*u/len-1))
                    if t > 0 {
                        let color = [Spice.rose,Spice.gold,Spice.aqua][i%3]
                        g.petal(u,0,4*t,span*0.82,.pi/2,color.opacity(0.29))
                    }
                }
            }
        }
    }
}
