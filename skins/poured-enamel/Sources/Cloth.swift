import SwiftUI
import DockMagicKit

enum Cloth {
    static let weave: Image? = {
        let n = 384
        var rng = Brush(3714)
        let yarn = (0..<n).map { _ in rng.pick(-6,6) }
        var bytes = [UInt8]()
        bytes.reserveCapacity(n*n*4)
        for y in 0..<n {
            for x in 0..<n {
                let warp = ((x/4+y/4)%2 == 0)
                let along = warp ? y : x
                let across = warp ? x : y
                let value = [1.0,9.0,3.0,-12.0][across%4]+yarn[across/4]+yarn[along/4+100]
                let t = Int(value+rng.pick(-6,6))
                bytes.append(UInt8(clamping:230+t))
                bytes.append(UInt8(clamping:211+t))
                bytes.append(UInt8(clamping:177+t))
                bytes.append(255)
            }
        }
        guard let data = CGDataProvider(data:Data(bytes) as CFData),
              let cg = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),provider:data,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else { return nil }
        return Image(decorative:cg,scale:2)
    }()

    static func ground(_ g: inout GraphicsContext,_ size: CGSize) {
        let rect = CGRect(origin:.zero,size:size)
        let path = Path(rect)
        if let weave { g.fill(path,with:.style(ImagePaint(image:weave))) }
        else { g.fill(path,with:.color(Color(red:0.9,green:0.83,blue:0.7))) }
        for i in 0..<5 {
            let inset = 0.5+CGFloat(i)
            let rim = Path(roundedRect:rect.insetBy(dx:inset,dy:inset),cornerRadius:10-inset)
            g.stroke(rim,with:.color(Color.brown.opacity(0.21/Double(i+1))),lineWidth:1.2)
        }
    }

    // A pooled drop with soft lobes. Larger impacts pull out into one or
    // two tapering tails. The map sets the landing angle and direction.
    static func drop(_ g: inout GraphicsContext, _ u: CGFloat, _ v: CGFloat,
                     _ radius: CGFloat, _ pigment: Enamel, _ rng: inout Brush,
                     _ map: (CGFloat,CGFloat)->CGPoint) {
        let stretch = rng.pick(0.92,1.64)
        let angle = rng.pick(-0.17,0.17)
        let phase = rng.pick(0,6.28)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            map(u+x*radius*stretch,v+(y+x*angle)*radius)
        }
        var body = Path()
        let points = (0..<20).map { j -> CGPoint in
            let t = CGFloat(j)*CGFloat.pi/10
            let d = 0.97 + 0.098*sin(t*3+phase) + rng.pick(-0.09,0.09)
            return p(cos(t)*d, sin(t)*d)
        }
        body.move(to:(points[19]+points[0])*0.5)
        for j in points.indices {
            body.addQuadCurve(to:(points[j]+points[(j+1)%20])*0.5,control:points[j])
        }
        body.closeSubpath()
        if radius > 2.25 {
            let run = rng.pick(1.55,3.3)
            let slant = rng.pick(-0.43,0.37)
            var tail = Pour()
            tail.line(p(0.38,0),radius*0.56)
            tail.curve(p(1,0.17),p(1.07,slant),p(run,slant),0.09)
            tail.paint(&g,pigment,wet:0)
            if rng.pick(0,1)>0.4 {
                var flick = Pour()
                flick.line(p(-0.45,-0.24),radius*0.45)
                flick.curve(p(-0.9,-0.15),p(-1.15,-0.75),p(-1.87,-0.88),0.12)
                flick.paint(&g,pigment,wet:0)
            }
        }
        let center = p(0,0)
        let light = center - CGPoint(x:0.35,y:0.6)*radius
        g.fill(body.offsetBy(dx:0.15,dy:min(radius*0.3,0.87)),with:.color(pigment.edge.opacity(0.73)))
        g.fill(body,with:.radialGradient(Gradient(colors:[
            pigment.body, pigment.body, pigment.edge
        ]),center:light,startRadius:0,endRadius:radius*1.7))
        if radius > 1.6 {
            g.fill(body,with:.radialGradient(Gradient(colors:[.white.opacity(0.29),.clear]),
                                             center:light,startRadius:0,endRadius:radius*0.85))
        }
    }

    static func splash(_ g: inout GraphicsContext,_ u: CGFloat,_ v: CGFloat,_ scale: CGFloat,
                       _ pigment: Enamel,_ rng: inout Brush,_ map: (CGFloat,CGFloat)->CGPoint) {
        drop(&g,u,v,rng.pick(2.45,3.94)*scale,pigment,&rng,map)
        for _ in 0..<Int(rng.pick(2,6)) {
            let dx = rng.pick(-12,14), dy = rng.pick(-3.2,3.1)
            let radius = rng.pick(0.55,1.73)*scale
            drop(&g,u+dx*scale,v+dy*scale,radius,pigment,&rng,map)
        }
    }

    // Short turns at the end caps and pin.
    static func fling(_ g: inout GraphicsContext,_ start: CGFloat,_ span: CGFloat,_ depth: CGFloat,
                      _ pigment: Enamel,_ rng: inout Brush,_ map: (CGFloat,CGFloat)->CGPoint) {
        var flick = Pour()
        flick.line(map(start,2.2),0.12)
        flick.curve(map(start+span*0.36,depth*1.48),map(start+span*0.71,depth+2),
                    map(start+span,2),rng.pick(0.61,1.35))
        flick.paint(&g,pigment,wet:0.28)
        drop(&g,start+span*0.54,depth,rng.pick(1.5,2.8),pigment,&rng,map)
    }

    // Plan loose groups of gestures. A second, opposing stroke can cross
    // the main throw. The empty intervals belong to the whole group.
    struct Sweep {
        let start, span, depth, bend, radius: CGFloat
        let pigment: Enamel
        let trail: Bool
        func offset(_ t: CGFloat) -> CGFloat {
            let skew = sin(start*0.4)*0.84
            let a = 2*t-1 + skew*t*(1-t)
            return depth + bend*(a*a-0.47) + 1.5*a
        }
    }
    static func sweeps(from start: CGFloat, to end: CGFloat, seed: Int) -> [Sweep] {
        var rng = Brush(seed)
        var result = [Sweep]()
        var u = start+rng.pick(0,min(46,max(0,end-start)*0.1))
        while end-u > 40 {
            let span = min(end-u,rng.pick(150,300))
            let bend: CGFloat = rng.pick(0,1)>0.5 ? 8.1 : -7.4
            let w = rng.pick(1.54,2.32)
            result.append(Sweep(start:u,span:span,depth:6.1,bend:bend,radius:w,pigment:.black,trail:true))
            var last = u+span
            if rng.pick(0,1)>0.27 {
                let x = u+span*rng.pick(0.08,0.52)
                let extra = min(end-x,rng.pick(150,282))
                if extra>70 {
                    let t = rng.pick(0,1)
                    let color: Enamel = t<0.35 ? .black : (t<0.68 ? .red : .yellow)
                    result.append(Sweep(start:x,span:extra,depth:6.15,bend:-bend,radius:rng.pick(1.23,1.88),pigment:color,trail:false))
                    last = max(last,x+extra)
                }
            }
            u = last + rng.pick(22,92)
        }
        return result
    }

    static func throwsAlongEdge(_ g: inout GraphicsContext,_ c: SkinContext,_ side: Bool) {
        let long = side ? c.size.height : c.size.width
        let short = side ? c.size.width : c.size.height
        let compact = c.tiles.filter { Pour.isCompact($0,side:side) }
        let scale = min(side ? 0.61 : 1,short/76)
        for edge in 0...1 {
            func map(_ u: CGFloat,_ d: CGFloat) -> CGPoint {
                let v = edge == 0 ? d : short-d
                return side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
            }
            let seed = 762+edge*197+(c.edge == .right ? 173 : 0)
            var rng = Brush(71+seed)
            let list = sweeps(from:side ? 21 : 7,to:long-(side ? 48 : 12),seed:seed)
            for sweep in list {
                var arc = Pour()
                let n = Int(sweep.span)
                let reverse = rng.pick(0,1)>0.5
                let exponent = rng.pick(0.8,2.6)
                for i in 0...n {
                    let t = CGFloat(i)/CGFloat(n)
                    let u = sweep.start+sweep.span*t
                    var d = sweep.offset(t)*scale
                    let tail = reverse ? 1-t : t
                    let weight = min(1,4.1*tail*pow(1-tail,exponent))
                    var width = 0.09 + sweep.radius*weight
                    if !side {
                        // Skim the outer margin over a round gauge.
                        for r in compact {
                            let f = min(1,abs(u-r.midX)/(0.5*r.width))
                            let ease = f*f*(3-2*f)
                            d = 1.5+(d-1.5)*ease
                            width *= 0.22+0.78*ease
                        }
                    }
                    arc.line(map(u,d),min(width,d*0.7))
                }
                arc.paint(&g,sweep.pigment,wet:0.29)
                guard sweep.trail else { continue }
                var t = rng.pick(0.18,0.68)
                let big = rng.pick(2.45,4.27)
                let count = Int(rng.pick(4,10))
                for j in 0..<count {
                    let u = sweep.start+sweep.span*t
                    let clear = !compact.contains { abs((side ? $0.midY : $0.midX)-u)<(side ? $0.height : $0.width)*0.50 }
                    let radius = j==0 ? big : rng.pick(0.53,2.14)
                    if clear && t<0.98 {
                        let d = min(7.9,max(radius+1.2,sweep.offset(t)+rng.pick(-1.7,1.7)))
                        drop(&g,u,d*scale,radius*(side ? 0.72 : 1),sweep.pigment,&rng) { x,y in
                            map(x,y)
                        }
                    }
                    t += rng.pick(3,13)/sweep.span
                }
            }
        }
    }

    // Broad, domed paint left where a throw landed. The reflection follows
    // the top of the meniscus instead of marking the center of the drop.
    static func pool(_ g: inout GraphicsContext, _ center: CGPoint, _ radius: CGFloat, _ pigment: Enamel) {
        let rect = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
        let body = Path(ellipseIn:rect)
        let light = center - CGPoint(x:0.22,y:0.4)*radius
        g.fill(body.offsetBy(dx:0.22,dy:0.85),with:.color(.black.opacity(0.42)))
        g.fill(body,with:.radialGradient(Gradient(colors:[pigment.body,pigment.body,pigment.edge]),
                                        center:light,startRadius:0,endRadius:1.43*radius))
        var reflection = Path()
        reflection.addArc(center:center,radius:0.69*radius,startAngle:.degrees(205),
                          endAngle:.degrees(274),clockwise:false)
        g.stroke(reflection,with:.color(.white.opacity(0.82)),style:StrokeStyle(lineWidth:0.98,lineCap:.round))
    }

    // One continuous sweep doubles back across itself, with the center of
    // the eye offset from the axis of the throw.
    static func sling(_ g: inout GraphicsContext, span: CGFloat, depth: CGFloat,
                      rng: inout Brush, map: (CGFloat,CGFloat)->CGPoint) {
        let k = rng.pick(0.31,0.67)
        let loop = rng.pick(0.12,0.27)
        let w = rng.pick(0.55,1.1)
        func p(_ t: CGFloat,_ d: CGFloat) -> CGPoint { map(span*t,depth*d) }
        var line = Pour()
        line.line(p(0,0.37),0.09)
        line.curve(p(k*0.59,-0.16),p(k-0.075,0.44),p(k,0.52),w*0.7)
        line.curve(p(k+loop*1.42,1.46),p(k+loop,-0.17),p(k+loop*0.34,0.075),w)
        line.curve(p(k-loop*0.23,0.26),p(k-loop*0.44,1.18),p(k+0.05,0.84),0.48)
        line.curve(p(k+0.22,0.78),p(0.82,0.13),p(1,0.12),0.12)
        line.paint(&g,.black,wet:0.25)
        let n = Int(rng.pick(13,22))
        for j in 0..<n {
            let t = rng.pick(0.06,0.96)
            let y = rng.pick(0.055,0.8)
            let radius = j % 4 == 0 ? rng.pick(1.45,2.12) : rng.pick(0.48,1.15)
            drop(&g,t*span,y*depth,radius,.black,&rng,map)
        }
    }

    // A damp strand running along every seam, turning into the margin.
    // Near a dial, shift its loop and the larger drops out to one shoulder.
    static func seam(_ g: inout GraphicsContext, _ a: CGRect, _ b: CGRect,
                     _ side: Bool, _ size: CGSize, _ i: Int, _ rng: inout Brush) {
        let gap = side ? b.minY-a.maxY : b.minX-a.maxX
        guard gap > 0 else { return }
        let mid = side ? a.maxY+gap*0.5 : a.maxX+gap*0.5
        let w = side ? size.width : size.height
        let reverse = rng.pick(0,1)>0.5
        let sign: CGFloat = rng.pick(0,1)>0.5 ? -1 : 1
        func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            let v = reverse ? w-x : x
            return side ? CGPoint(x:v,y:mid+y*sign) : CGPoint(x:mid+y*sign,y:v)
        }
        let aShort = side && a.height < a.width*0.91
        let bShort = side && b.height < b.width*0.91
        let narrow = aShort || bShort
        let breadth = min(gap*0.43,2.55)
        let end = narrow ? w*0.39 : w-rng.pick(3.5,11)
        let shoulder = min(w*0.18,13) + sin(CGFloat(i)*2.3)*2.3
        var throwLine = Pour()
        throwLine.line(point(2, rng.pick(12,23)),0.16)
        throwLine.curve(point(3,5),point(shoulder-3,-breadth*2.6),point(shoulder,0),0.79)
        throwLine.curve(point(shoulder+4,8.3),point(3,3.6),point(8,-0.7),0.56)
        throwLine.curve(point(13,-breadth*1.45),point(end*0.54,breadth),point(end,-0.26),narrow ? 0.54 : 0.23)
        throwLine.paint(&g,.black,wet:0.26)
        if narrow {
            // Bow away from the dial where its clearance meets the seam.
            let rise: CGFloat = (aShort ? 1 : -1)*sign
            var other = Pour()
            other.line(point(w-2,-17),0.1)
            other.curve(point(w-6,4),point(w-15,-2),point(w*0.63,0.65),0.68)
            other.curve(point(0.56*w,rise),point(0.45*w,rise),point(end,-0.26),0.54)
            other.paint(&g,.black,wet:0.22)
        }
        let n = Int(rng.pick(6,13))
        for j in 0..<n {
            let u = rng.pick(5,end-1)
            let d = rng.pick(-breadth,breadth)
            let x = narrow && j%2 == 0 ? w-u : u
            let radius = j%4==0 ? rng.pick(1.1,1.83) : rng.pick(0.46,1.04)
            drop(&g,x,d,radius,.black,&rng,point)
        }
        if side && (narrow || i%3 != 0) {
            let x = narrow ? rng.pick(5.5,9.5) : rng.pick(w*0.27,w*0.76)
            pool(&g,point(x,0),rng.pick(3.2,4.32),i%2==0 ? .red : .yellow)
        }
    }

    static func impacts(_ g: inout GraphicsContext,_ c: SkinContext,_ side: Bool) {
        var rng = Brush(c.edge == .right ? 786 : 526)
        let w = side ? c.size.width : c.size.height
        for (i,pair) in zip(c.tiles,c.tiles.dropFirst()).enumerated() {
            seam(&g,pair.0,pair.1,side,c.size,i,&rng)
        }
        for (i,r) in c.tiles.enumerated() {
            let compact = Pour.isCompact(r,side:side)
            let long = side ? r.height : r.width
            let start = side ? r.minY : r.minX
            let near = rng.pick(0,1)>0.5
            let depth = min(side ? 9.5 : 14.2,w*(side ? 0.125 : 0.186))
            for edge in 0...1 {
                let top = edge==0
                let reverse = rng.pick(0,1)>0.5
                if compact && !side { continue }
                let span = min(long*0.94, rng.pick(81,176))
                let origin = start+rng.pick(0,long-span)
                func map(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
                    let along = origin+(reverse ? span-u : u)
                    let d = (compact ? 2.55+v*0.29 : 2.32+v)
                    let across = top ? d : w-d
                    return side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
                }
                if !compact || (near==top && r.height>0.91*r.width) {
                    var spray = Brush(1529+71*i+edge*391+(c.edge == .right ? 30 : 0))
                    sling(&g,span:span,depth:depth,rng:&spray,map:map)
                }
                if near==top && !compact {
                    let radius = rng.pick(3.92,4.48)
                    let pos = map(span*rng.pick(0.12,0.91),radius-0.8)
                    pool(&g,pos,radius,i%2==0 ? .yellow : .red)
                }
            }
        }
        if !side, let first = c.tiles.first {
            fling(&g,7,w-14,5,.black,&rng) { u,v in CGPoint(x:v,y:u) }
            pool(&g,CGPoint(x:min(5.3,first.minX*0.45),y:w*0.64),3.65,.red)
        }
    }

    static func controls(_ g: inout GraphicsContext,_ c: SkinContext,_ side: Bool) {
        var rng = Brush(863)
        for (i,rect) in [c.pinButton,c.addButton,c.settingsButton].enumerated() {
            guard let r = rect else { continue }
            let active = [c.hoveredControl == .pin,c.hoveredControl == .add,c.hoveredControl == .settings][i]
            let down = [c.pressedControl == .pin,c.pressedControl == .add,c.pressedControl == .settings][i]
            let mid = CGPoint(x:r.midX,y:r.midY)
            let direction: CGFloat = i==2 ? -1 : 1
            let a = r.width*0.5+0.15, b = r.height*0.5+0.15
            var loop = Pour()
            let tail = side ? CGPoint(x:i==2 ? c.size.width-6 : 6,y:r.midY+5*direction) :
                CGPoint(x:c.size.width-4,y:r.midY-direction*9)
            loop.line(tail,0.55)
            let begin: CGFloat = side ? (i==2 ? 0.51 : 3.42) : -0.4
            let entry = mid + CGPoint(x:cos(begin)*a,y:sin(begin)*b)
            loop.curve(CGPoint(x:tail.x,y:entry.y-(side ? direction*6 : 8)),entry+CGPoint(x:side ? -5*direction : 5,y:side ? -direction*5 : 4),entry,1.3)
            for j in 0...90 {
                let t = begin+CGFloat(j)*2*CGFloat.pi/90
                let d = 0.68*cos(3*t+CGFloat(i))
                loop.line(mid + CGPoint(x:cos(t)*(a+d),y:sin(t)*(b+d)),(down ? 2.28 : 1.56)+0.52*sin(t*4))
            }
            loop.paint(&g,active || down ? .red : .black,wet:active ? 0.88 : 0.42)
            if i != 0 {
                let tone: Enamel = i==2 ? .yellow : .red
                if side {
                    let dx = i==2 ? c.size.width-6.5 : 6.5
                    splash(&g,r.midY,dx,0.82,tone,&rng) { u,v in CGPoint(x:v,y:u) }
                } else {
                    splash(&g,r.midY,c.size.width-6.5,1.03,tone,&rng) { u,v in CGPoint(x:v,y:u) }
                }
            }
            if side && i==0 {
                let x: CGFloat = 5
                let width = max(1,c.size.width/2-16)
                fling(&g,0,width,9,.yellow,&rng) { u,v in
                    CGPoint(x:x+u*direction,y:r.midY+v-6)
                }
                fling(&g,0,width,9,.black,&rng) { u,v in
                    CGPoint(x:c.size.width-x-u,y:r.midY+v-6)
                }
            }
        }
    }
}
