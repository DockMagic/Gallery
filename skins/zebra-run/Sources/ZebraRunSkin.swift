import DockMagicKit
import SwiftUI

struct ZebraRunSkin: DockSkin {
    let id = "zebra-run"
    let name = "Zebra Run"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .black,
                   secondaryText: .black, separator: Color(red: 0.8, green: 0.49, blue: 0.08))
    }
    func background(_ c: SkinContext) -> some View {
        if c.hoveredIndex != nil && c.pressedIndex == nil && !c.isPreview {
            DMAnimation(c, fps: 30) { t in HideView(c: c, time: t) }
        } else {
            HideView(c: c, time: 1.6)
        }
    }
}

// Arc length around a rounded rectangle, starting on the upper tangent.
struct Track {
    let box: CGRect
    let r: CGFloat
    static func panel(_ b: CGRect,_ h: CGFloat,_ side: Bool) -> Track {
        let compact = b.width <= h*(side ? 0.96 : 1.1)
        if compact {
            let diameter = min(side ? h-10 : h-2.5, b.width+5.5)
            let width = max(diameter,b.width-6)
            let face = CGRect(x:b.midX-width/2,y:b.midY-diameter/2,width:width,height:diameter)
            return Track(box:face,r:side && b.width > 44 ? diameter*0.36 : diameter*0.47)
        }
        let end: CGFloat = side ? min(14,b.width*0.15) : -0.5
        let height = side ? b.height-8 : h*0.69
        let face = CGRect(x:b.minX+end,y:b.midY-height/2,width:b.width-2*end,height:height)
        return Track(box:face,r:min(height*0.48,face.width*0.45,side ? 18 : 14))
    }

    func bands(_ f: CGFloat,_ time: Double,_ down: Bool,_ scale: CGFloat) -> [CGFloat] {
        // A broad travelling pressure front moves all offsets together.
        let phase = 2*CGFloat.pi*f - time*0.85
        let lift = down ? 3.5 : 1.25*(1+cos(phase))
        let inner = 2.95+lift
        return [inner,inner+1.7,inner+4.4,inner+6.4].map { $0*scale }
    }

    var x: CGFloat { box.width - 2*r }
    var y: CGFloat { box.height - 2*r }
    var arc: CGFloat { .pi*r/2 }
    var length: CGFloat { 2*(x+y)+4*arc }
    func point(_ s: CGFloat, _ d: CGFloat) -> CGPoint {
        let half = length/2
        let back = s >= half
        let u = back ? s-half : s
        let a = min(.pi/2, max(0,(u-x)/r)) + min(.pi/2,max(0,(u-x-arc-y)/r))
        let dx = min(x,u)-x/2 + (r+d)*sin(a)
        let dy = min(y,max(0,u-x-arc))-y/2 - (r+d)*cos(a)
        return CGPoint(x: box.midX + (back ? -dx : dx), y: box.midY + (back ? -dy : dy))
    }
}

struct HideView: View {
    let c: SkinContext
    let time: Double
    let gold = Color(red: 0.78, green: 0.48, blue: 0.09)
    var body: some View {
        Canvas { g, size in
            let side = c.edge != .bottom
            let w = side ? size.height : size.width
            let h = side ? size.width : size.height
            func map(_ p: CGRect) -> CGRect {
                if !side { return p }
                return CGRect(x: p.minY, y: c.edge == .left ? h-p.maxX : p.minX,
                              width: p.height, height: p.width)
            }
            if side {
                g.concatenate(CGAffineTransform(a: 0,b: 1,c: c.edge == .left ? -1 : 1,d: 0,
                                                tx: c.edge == .left ? h : 0,ty: 0))
            }
            let unit = min(1.8,max(0.8,h/48))
            let bounds = CGRect(x: 0,y: 0,width: w,height: h)
            let rim = Path(roundedRect: bounds, cornerRadius: h*0.24)
            g.clip(to: rim)
            // One clipping path keeps each hair continuous with the hide at its root.
            var silhouette = Path()
            silhouette.move(to: CGPoint(x: -5,y: h))
            var x: CGFloat = -5
            var i: CGFloat = 0
            while x < w {
                let span = unit*(1.95+0.48*sin(i*2.69))
                let root = unit*(3.25+0.5*cos(i*1.7))
                let tip = unit*(0.83+0.55*sin(i*3.82)+0.27*cos(i*0.6))
                let lean = unit*(1.25+0.35*sin(i*0.41))
                silhouette.addLine(to: CGPoint(x:x,y:root))
                silhouette.addQuadCurve(to:CGPoint(x:x+span/2+lean,y:tip),
                                        control:CGPoint(x:x+lean*0.38,y:root*0.53))
                silhouette.addQuadCurve(to:CGPoint(x:x+span,y:root),
                                        control:CGPoint(x:x+span+lean*0.32,y:root*0.65))
                x += span
                i += 1
            }
            silhouette.addLine(to: CGPoint(x:x,y:h))
            silhouette.closeSubpath()
            let shell = g
            g.clip(to: silhouette)
            g.fill(Path(bounds),with:.color(.white))
            let tracks = c.tiles.map { Track.panel(map($0),h,side) }
            if side || tracks.isEmpty {
                stripes(&g,w,h,unit)
            } else {
                bottomHide(&g,tracks,w,h,unit)
            }
            let active = c.pressedIndex ?? c.hoveredIndex
            // Paint by distance so two adjoining panels share their white channel.
            for d: CGFloat in [3.65,2.05] {
                var outlines = Path()
                for (n,t) in tracks.enumerated() where n != active {
                    let offset = unit*d*(t.box.width < 1.3*h ? 0.75 : (side ? 1 : 0.84))
                    outlines.addRoundedRect(in:t.box.insetBy(dx:-offset,dy:-offset),
                                            cornerSize:CGSize(width:t.r+offset,height:t.r+offset))
                }
                g.fill(outlines,with:.color(d > 3 ? .white : .black))
            }
            if let n = active, tracks.indices.contains(n) {
                plate(&g,tracks[n],c.pressedIndex == n,unit)
            }

            let shade = Gradient(stops: [
                .init(color:.black.opacity(0.32),location:0),
                .init(color:.white.opacity(0.1),location:0.08),
                .init(color:.clear,location:0.16),
                .init(color:.clear,location:0.88),
                .init(color:.black.opacity(0.38),location:1)])
            g.fill(Path(bounds),with:.linearGradient(shade,startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            g = shell
            for t in tracks { finish(&g,t) }
            func button(_ rect: CGRect?, _ hover: Bool, _ down: Bool) {
                guard let rect else { return }
                let b = map(rect)
                let radius = min(b.width,b.height)/2
                let p = Path(ellipseIn: b.insetBy(dx: -0.4,dy: -0.4))
                g.stroke(p,with:.color(.black),lineWidth: hover ? 6 : 4)
                g.fill(p,with:.color(.white))
                g.stroke(p,with:.color(gold),lineWidth: down ? radius*0.38 : hover ? 2 : 1)
            }
            button(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            button(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
            button(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
            g.stroke(rim,with:.color(.black.opacity(0.45)),lineWidth: 1.5)
        }
    }

    // Each gap has one continuous dark stem. Its four arms sweep along
    // the adjacent capsule tangents and taper into the outer edge.
    func bottomHide(_ g: inout GraphicsContext,_ tracks: [Track],_ w: CGFloat,_ h: CGFloat,_ unit: CGFloat) {
        guard let last = tracks.last else { return }
        var end = g
        let start = last.box.midX
        end.clip(to:Path(CGRect(x:start,y:0,width:w-start,height:h)))
        stripes(&end,w,h,unit)
        for (n,t) in tracks.enumerated() {
            let right = t.box.minX+t.r
            let previous = n > 0 ? tracks[n-1] : t
            let left = n > 0 ? previous.box.maxX-previous.r : -h/2
            let gap = n > 0 ? (previous.box.maxX+t.box.minX)/2 : 0
            let bias = sin(CGFloat(n)*2.48+0.3)
            for flip in [false,true] {
                func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                    CGPoint(x:x,y:flip ? h-y : y)
                }
                let direction: CGFloat = flip ? -1 : 1
                let reach = (0.28+0.14*direction*bias)
                let l = left-previous.x*reach
                let r = right+t.x*(0.54-reach)
                let ridge = unit*(flip ? 5.6 : 6.0)
                let mid = h/2
                var z = Path()
                z.move(to:p(l,0))
                z.addCurve(to:p(left,ridge),control1:p(l+previous.x*0.19,ridge),control2:p(left-9,ridge))
                z.addCurve(to:p(gap-4,mid+0.1),control1:p(left+10,ridge),control2:p(gap-4,mid-12))
                z.addLine(to:p(gap+4,mid+0.1))
                z.addCurve(to:p(right,ridge),control1:p(gap+4,mid-12),control2:p(right-10,ridge))
                z.addCurve(to:p(r,0),control1:p(right+10,ridge),control2:p(r-t.x*0.16,ridge))
                let split = gap+direction*bias*5
                z.addLine(to:p(split+8,0))
                z.addCurve(to:p(gap,mid-4),control1:p(split+2,3),control2:p(gap,mid-11))
                z.addCurve(to:p(split-8,0),control1:p(gap-1,mid-11),control2:p(split-5,3))
                z.closeSubpath()
                g.fill(z,with:.color(.black))
                if t.x > 35 {
                    // A fine split in the longer arm opens towards the bar edge.
                    let span = t.x
                    let base = right+span*(0.48+0.12*bias*direction)
                    var fork = Path()
                    fork.move(to:p(base-span*0.31,0))
                    fork.addCurve(to:p(base+span*0.24,ridge*0.87),
                                  control1:p(base-span*0.14,ridge*1.53),
                                  control2:p(base+span*0.06,ridge*0.62))
                    fork.addCurve(to:p(base+span*0.01,0),
                                  control1:p(base+span*0.16,ridge*0.52),
                                  control2:p(base+span*0.07,1))
                    fork.closeSubpath()
                    g.fill(fork,with:.color(.black))
                }
            }
        }
    }

    func stripes(_ g: inout GraphicsContext,_ w: CGFloat,_ h: CGFloat,_ unit: CGFloat) {
        // Neighbouring ribbons share a bend field so their edges stay ordered.
        var x = -h
        var i: CGFloat = 0
        while x < w+h {
            let pitch = unit*(17.8+3.6*sin(i*1.76))
            let tilt = 0.25*sin(x/91)+0.12
            func p(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
                let sweep = h*(tilt*(v-0.5)+0.115*sin(4.8*v+x/96))
                let bend = h*(0.41+0.24*cos(x/65))
                let curl = v == 0 ? -bend : v == 1 ? bend : 0
                return CGPoint(x:x+pitch*u+sweep+curl,y:h*v)
            }
            let branch = Int(i)%4
            let start: CGFloat = branch == 1 ? 0.81 : 0.46+0.19*sin(i*2.07)
            let end: CGFloat = branch == 3 ? 0.82 : 0.45-0.19*sin(i*2.07)
            let left = [p(0,0),p(-0.14,0.13),p(0.14,0.87),p(0,1)]
            let right = [p(start,0),p(0.32,0.13),p(0.65,0.87),p(end,1)]
            var z = Path()
            z.move(to:left[0])
            z.addCurve(to:left[3],control1:left[1],control2:left[2])
            z.addLine(to:right[3])
            z.addCurve(to:right[0],control1:right[2],control2:right[1])
            z.closeSubpath()
            // Split a broad stripe along its own centre curve, tapering to a single stem.
            if branch == 1 || branch == 3 {
                let indices = branch == 1 ? [0,1,2,3] : [3,2,1,0]
                func mix(_ a: CGPoint,_ b: CGPoint,_ f: CGFloat) -> CGPoint {
                    CGPoint(x:a.x+(b.x-a.x)*f,y:a.y+(b.y-a.y)*f)
                }
                let m = indices.map { mix(left[$0],right[$0],0.48) }
                let f: CGFloat = 0.23+0.06*sin(i)
                let a = mix(m[0],m[1],f)
                let b = mix(a,mix(m[1],m[2],f),f)
                let c = mix(mix(m[1],m[2],f),mix(m[2],m[3],f),f)
                let tip = mix(b,c,f)
                let d = pitch*0.145
                z.move(to:CGPoint(x:m[0].x-d,y:m[0].y))
                z.addCurve(to:tip,control1:CGPoint(x:a.x-d,y:a.y),control2:b)
                z.addCurve(to:CGPoint(x:m[0].x+d,y:m[0].y),control1:b,control2:CGPoint(x:a.x+d,y:a.y))
                z.closeSubpath()
            }
            g.fill(z,with:.color(.black),style:FillStyle(eoFill:true))
            x += pitch
            i += 1
        }
    }

    func plate(_ g: inout GraphicsContext,_ t: Track,_ down: Bool,_ scale: CGFloat) {
        let count = Int(ceil(t.length/1.4))
        var rings = Array(repeating:Path(),count:4)
        for j in 0...count {
            let f = CGFloat(j)/CGFloat(count)
            let offsets = t.bands(f,time,down,scale)
            for k in rings.indices {
                let p = t.point(f*t.length,offsets[k])
                if j == 0 { rings[k].move(to:p) }
                else { rings[k].addLine(to:p) }
            }
        }
        for k in rings.indices.reversed() {
            rings[k].closeSubpath()
            g.fill(rings[k],with:.color(k.isMultiple(of:2) ? .black : .white))
        }
    }

    func finish(_ g: inout GraphicsContext,_ t: Track) {
        let face = Path(roundedRect: t.box,cornerRadius: t.r)
        g.stroke(face,with:.color(.black.opacity(0.4)),lineWidth:2.5)
        g.fill(face,with:.color(.white))
        let top = CGPoint(x:t.box.midX,y:t.box.minY)
        let bottom = CGPoint(x:t.box.midX,y:t.box.maxY)
        g.stroke(face,with:.linearGradient(Gradient(colors:[Color(red:0.95,green:0.69,blue:0.22),gold,Color(red:0.52,green:0.28,blue:0.03)]),startPoint:top,endPoint:bottom),lineWidth:1.35)
    }
}
