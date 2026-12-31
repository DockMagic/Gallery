import SwiftUI

struct CapGeometry {
    let side: Bool
    let far: Bool
    let box: CGRect
    let safe: CGRect
    let face: CGRect
    let outside: CGRect
    let curve: CGFloat
    let fillet: CGFloat
    let unit: CGFloat
    let sink: CGFloat
    let travel: CGFloat
    let pressure: CGFloat
    let brightness: CGFloat

    init(_ layout: GrapeLayout, rect: CGRect, box: CGRect, travel: CGFloat, pressure: CGFloat) {
        self.box = box
        side = layout.side
        far = layout.far
        let scale = min(1.5,max(0.62,layout.span/77))
        unit = scale
        self.travel = travel
        self.pressure = pressure
        brightness = grapeCurve(travel/0.31)
        sink = 1.5 * grapeCurve(travel * 3.5) + pressure
        let tight = rect.width < rect.height * (layout.side ? 1.06 : 1.24)
        let ringRadius = min(rect.width,rect.height)*0.375
        let clearance = min(8.28, (box.width-2*ringRadius)/2 - 0.08)
        let margin = layout.side ? (tight ? 8.55 : 8.3) : (tight ? 4.9 : 13.1)
        let shoulder = min(rect.minY + (layout.side ? 6.2 : 7.3), margin*scale)
        let inset = tight ? min(shoulder,layout.span*0.5-ringRadius-clearance) : shoulder
        let ends: CGFloat = tight ? min(-1,rect.width*0.5-ringRadius-clearance) : (layout.side ? 1.4 : -1)
        let half = min(box.width/2-0.08,rect.width/2-ends)
        safe = CGRect(x:rect.midX-half, y:inset, width:half*2, height:layout.span-2*inset)
        // The whole moving face contains the protected rectangle, even
        // at full depression. Shorter skirts surrender less travel.
        let lift = min(2.5,max(0,inset-(tight ? 4.25 : 6.4)*scale))
        face = CGRect(x:safe.minX, y:safe.minY-lift*(1-sink/2.5),
                      width:safe.width, height:safe.height+lift)
        outside = box.insetBy(dx:0.55,dy:1.55*scale)
        curve = min((tight ? 14 : 16)*scale,box.width*0.28)
        fillet = tight ? min(safe.width,safe.height)*0.408 : (layout.side ? 16 : 12.5)*scale
    }

    var window: Path { rounded(face,fillet) }
    var rim: Path { rounded(outside,curve) }

    func draw(_ g: inout GraphicsContext, index: Int) {
        let socket = rounded(box.insetBy(dx:0.06,dy:0.55*unit),curve+1)
        g.fill(socket,with:wash(box,[plum(0x200445,0.96),plum(0x5729AA,0.65),plum(0x160430),plum(0x30075C)]))
        g.fill(rim,with:wash(outside,[plum(0x9855F5,0.81),plum(0x502190,0.34),
                                     plum(0x471395,0.32),plum(0x7938DB,0.77)]))
        var lens = g
        var aperture = socket
        aperture.addPath(window)
        lens.clip(to:aperture,style:FillStyle(eoFill:true))

        for upper in [true,false] {
            var h = lens
            if !upper {
                h.translateBy(x:0,y:box.height)
                h.scaleBy(x:1,y:-1)
            }
            let lime = (upper == far)
            let wiring = Loom(cap:self, index:index, top:upper, lime:lime)
            wiring.draw(&h)
        }

        if fillet >= curve {
            for flip in [false,true] {
                for lower in [false,true] {
                    var h = lens
                    h.translateBy(x:flip ? box.maxX : box.minX,y:lower ? box.maxY : box.minY)
                    h.scaleBy(x:flip ? -1 : 1,y:lower ? -1 : 1)
                    let forward = (flip == lower) != (index % 2 == 0)
                    joint(&h, lime:lower != far, forward:forward)
                }
            }
        }

        // Short returns in the transparent flanges, crossing the bend
        // where a stiffening rib meets the curved mould wall.
        for flip in [false,true] {
            var h = lens
            h.translateBy(x:flip ? box.maxX : box.minX,y:0)
            if flip { h.scaleBy(x:-1,y:1) }
            let extent = face.minX-box.minX
            let slot = CGRect(x:0.24,y:fillet,width:max(0.1,extent-0.24),height:box.height-fillet*2)
            let recess = rounded(slot,2.5)
            h.fill(recess,with:wash(slot,[plum(0x31135C,0.6),plum(0xC09AFF,0.56),plum(0x380868,0.73)],along:true))
        }

        // Sloping skirt. As the cap descends more of the dark socket
        // appears at its back and the front bevel becomes shorter.
        let skirt = outside.insetBy(dx:0.72,dy:1.85).offsetBy(dx:0,dy:sink-1.25)
        let crown = rounded(skirt,curve-1.4)
        lens.stroke(crown, with:wash(skirt,[plum(0xF6DAFF,side ? 0.32 : 0.48),plum(0xD8BCFF,0.25),
                                          plum(0x6924BE,0.12),plum(0x25054A,0.38-0.3*brightness)]),lineWidth:2.9*unit)
        lens.stroke(window,with:.color(plum(0x1B0739,0.41-0.32*brightness)),lineWidth:3.8*unit)
        let bevel = face.insetBy(dx:-1.25,dy:-2.6).offsetBy(dx:0,dy:(sink-1.25)*(1-(face.height-safe.height)/2.5))
        let roll = rounded(bevel,fillet+1.7*unit)
        lens.stroke(roll,with:wash(bevel,[plum(0xF3DEFF,side ? 0.32 : 0.44),plum(0xCEAFFF,0.18),
                                           plum(0x6836CD,0.11),plum(0xC09CFF,0.48)]),lineWidth:2.3*unit)
        // Specular reflections taper away from the shoulders.
        for right in [true,false] {
            var h = lens
            h.translateBy(x:right ? box.maxX : box.minX,y:0)
            if right { h.scaleBy(x:-1,y:1) }
            let r = curve
            let y = 2*unit + sink
            var flare = Path()
            flare.move(to:pt(2.5,r+4))
            flare.addCurve(to:pt(r,y),control1:pt(2.4,r*0.34),control2:pt(r*0.32,y))
            flare.addLine(to:pt(min(box.width*0.4,r+29*unit),y+0.45))
            flare.addCurve(to:pt(2.5,r+4),control1:pt(0.92*r,y+3.4*unit),control2:pt(5.5,y+2*unit))
            h.fill(flare,with:.color(plum(0xFFF8FF,right ? 0.48 : 0.74)))
            pool(&h,pt(r*0.74,y+2*unit),plum(0xF0CDFF,0.38),9*unit)
            pool(&h,pt(r*0.66,box.height-4*unit),plum(0xAC83FF,0.51),13*unit)
        }
        if brightness > 0 {
            for upper in [true,false] {
                var h = lens
                h.translateBy(x:box.midX,y:upper ? 0 : box.height)
                if !upper { h.scaleBy(x:1,y:-1) }
                lamp(&h,upper:upper,lime:upper == far)
            }
        }
        g.fill(window,with:wash(face,[plum(0x42256C),plum(0x311954),plum(0x2B164B),plum(0x321956)]))
    }

    // A swept gusset joins the clear sidewall to the back of the button.
    func joint(_ g: inout GraphicsContext, lime: Bool, forward: Bool) {
        let guide = LightGuide(self)
        let s = guide.run + guide.radius * (forward ? 0.65 : 0.90)
        let p = guide.point(s)
        let lit = brightness * grapeCurve((guide.reach-s+9)/16)
        let w = min((forward ? 10.5 : 8.5)*unit,fillet*0.62)
        g.translateBy(x:box.width/2-p.x,y:p.y)
        g.rotate(by:.degrees(forward ? -31 : -53))
        let strip = CGRect(x:-w/2,y:-w*1.5,width:w,height:3*w)
        let rib = rounded(strip,1.6)
        g.fill(rib,with:wash(strip,[plum(0x210747,0.81),plum(0x5F28C3,0.86),plum(0xD3A8FF),
                                     plum(0x9355F8,0.92),plum(0x240646,0.76)],along:true))
        if lit > 0 {
            g.opacity = lit
            let light = lime ? plum(0xB6FF28) : plum(0xD892FF)
            g.fill(rib,with:wash(strip,[plum(0x320D64),light,plum(0xF6EDFF),light,plum(0x400A65)],along:true))
        }
    }

    // Raised light pipe over the conductors. The emitting aperture opens
    // from the centre, with a softer spill inside the adjacent plastic.
    func lamp(_ g: inout GraphicsContext, upper: Bool, lime: Bool) {
        let guide = LightGuide(self)
        let y = (upper ? face.minY : box.height-face.maxY) * 0.52
        let u = unit
        let lampLength = min(box.width*0.35,(side ? 23 : 26)*u) * (0.32 + 0.68*grapeCurve(travel/0.43))
        let bulb = CGRect(x:-lampLength/2,y:y*0.34,width:lampLength,height:y*1.32)
        let glow = lime ? plum(0xB4FF0A) : plum(0xB376FF)
        let hot = lime ? plum(0xDCFF6A) : plum(0xEFCBFF)
        g.opacity = brightness
        let lensColour = side && !lime ? plum(0xB5FF29) : glow
        pool(&g,pt(0,y),glow.opacity(0.88),lampLength*1.14)
        if side && !lime {
            pool(&g,pt(0,y),lensColour,lampLength*0.74)
        }
        let glass = rounded(bulb,bulb.height*0.49)
        g.fill(glass,with:wash(bulb,[glow,lensColour,side ? plum(0xE2FF83) : hot,lensColour,glow]))
        for sign: CGFloat in [-1,1] {
            var h = g
            h.scaleBy(x:sign,y:1)
            let front = guide.point(guide.reach)
            // A little light scatters forward through the next bend.
            if side {
                let next = guide.point(guide.reach+6*u)
                pool(&h,next,glow.opacity(0.60),u*11)
            }
            pool(&h,front,glow.opacity(0.86),u*14)
            pool(&h,front,hot,u*5.2)
        }
    }
}

// A light guide starts halfway along a lip, takes the bend and
// follows the end wall. Distances are arc lengths in points.
struct LightGuide {
    let run: CGFloat
    let radius: CGFloat
    let depth: CGFloat
    let reach: CGFloat

    init(_ cap: CapGeometry) {
        depth = (cap.safe.minY + cap.outside.minY)/2
        radius = max(2,(cap.curve+cap.fillet)/2 - 0.36*depth)
        run = max(0,(cap.face.width + cap.outside.width)/4 - radius)
        let bend = run + radius * .pi / 2
        let room = max(0,cap.box.midY - depth - radius)
        let tail = min(10,room * 0.51)
        let extra = min(10,room-tail)
        let t = cap.travel
        let phase = 1 - (1-t)*(1-t)*(1+0.5*t)
        reach = (bend + tail)*phase + extra * cap.pressure
    }

    func point(_ s: CGFloat) -> CGPoint {
        if s <= run { return pt(s,depth) }
        let a = min(CGFloat.pi/2,(s-run)/radius)
        let wall = max(0,s-run-radius * CGFloat.pi/2)
        return pt(run+radius*sin(a), depth+radius*(1-cos(a))+wall)
    }

    func path() -> Path {
        var p = Path()
        p.move(to:point(0))
        p.addLine(to:point(min(run,reach)))
        if reach > run {
            let angle = min(CGFloat.pi/2,(reach-run)/radius)
            p.addArc(center:pt(run,depth+radius), radius:radius,
                     startAngle:.degrees(-90),endAngle:.radians(angle - .pi/2),clockwise:false)
            p.addLine(to:point(reach))
        }
        return p
    }
}

struct Loom {
    let cap: CapGeometry
    let index: Int
    let top: Bool
    let lime: Bool

    func draw(_ g: inout GraphicsContext) {
        let guide = LightGuide(cap)
        let strength = cap.brightness
        let tinted = lime ? plum(0xAEFF0A) : plum(0xC789FF)
        let bright = lime ? plum(0xE6FF86) : plum(0xF4C6FF)
        let deep = lime ? plum(0xA4FF05) : plum(0xA440FF)
        let d = guide.depth
        let a = cap.box.width/2
        let u = cap.unit
        g.translateBy(x:cap.box.midX,y:0)
        if strength > 0 {
            for sign: CGFloat in [-1,1] {
                var h = g
                h.scaleBy(x:sign,y:1)
                let light = guide.path()
                beam(&h,light,tinted.opacity(0.28*strength),21*u)
                beam(&h,light,deep.opacity(0.67*strength),12*u)
                beam(&h,light,tinted.opacity(0.98*strength),9.5*u)
                pool(&h,guide.point(guide.reach),tinted.opacity(strength),15*u)
            }
        }

        let seed = index*17 + (top ? 3 : 8) + (cap.far ? 13 : 0)
        let groups = max(1,Int((2*a+18)/(103*u)))
        let length = (2*a - 1.18*cap.curve)/CGFloat(groups)
        for k in 0..<groups {
            let code = seed + 29*k
            let mirror: CGFloat = code % 3 == 1 ? -1 : 1
            let x = -a+0.59*cap.curve+(CGFloat(k)+0.5)*length
            var h = g
            h.translateBy(x:x,y:0)
            h.scaleBy(x:mirror,y:1)
            let wide = length > 54*u
            let shift = CGFloat(code%5-2)*0.037
            let boss = length * (0.22 + shift)
            let width = min(length*0.32,(cap.side ? 16.0 : 13.5)*u + CGFloat(code%4)*1.1)
            let slant = (code%2 == 0 ? -1.0 : 1.0) * (0.18 + CGFloat(code%5)*0.092)
            let span = cap.safe.minY+1.5*u
            let exposure = strength*grapeCurve((guide.reach-abs(x+mirror*boss)+9)/15)
            var web = h
            web.translateBy(x:boss,y:d)
            web.rotate(by:.radians(slant))
            let blade = CGRect(x:-width/2,y:-span,width:width,height:span*2)
            let post = rounded(blade,1.6)
            web.fill(post,with:wash(blade,[plum(0x23074F,0.94),plum(0x48118D,0.6),plum(0xE6C6FF,0.93),
                                           plum(0x854BE8,0.79),plum(0x311060,0.93)],along:true))
            if exposure > 0 {
                web.fill(post,with:wash(blade,[plum(0x321052,0.72*exposure),deep.opacity(exposure),
                                                bright.opacity(exposure),deep.opacity(0.8*exposure),
                                                plum(0x220646,0.68*exposure)],along:true))
            }

            let start = -length*(0.43+shift/2)
            let end = boss-width*0.67
            let delta = min(2.6*u,d*0.32)
            let elbow = start+(end-start)*(wide ? 0.36+shift : 0.44)
            var wire = Path()
            wire.move(to:pt(start,d+delta))
            wire.addLine(to:pt(elbow,d+delta))
            wire.addLine(to:pt(elbow+delta*2,d-delta))
            wire.addLine(to:pt(end,d-delta))
            beam(&h,wire,plum(0x1F054D,0.7-0.3*strength),6*u)
            beam(&h,wire,plum(0xAC83EA,0.6),3*u)
            let on = strength*grapeCurve((guide.reach-abs(x+mirror*elbow)+13)/22)
            if on > 0 { beam(&h,wire,bright.opacity(on),3.2*u) }
            if wide && code%3 == 0 && abs(x+mirror*start) > 19*u {
                let hole = min(5.3*u,0.42*span)
                let terminal = CGRect(x:start-hole,y:d-hole,width:2*hole,height:2*hole)
                h.fill(Path(ellipseIn:terminal),with:.color(plum(0x2A0759)))
                h.stroke(Path(ellipseIn:terminal.insetBy(dx:hole*0.35,dy:hole*0.35)),
                         with:.color(plum(0xC59BFE,0.75)),lineWidth:hole*0.41)
                if on > 0 {
                    h.stroke(Path(ellipseIn:terminal.insetBy(dx:hole*0.35,dy:hole*0.35)),
                             with:.color(bright.opacity(on)),lineWidth:hole*0.5)
                }
            }
        }

        if strength > 0 {
            for sign: CGFloat in [-1,1] {
                var h = g
                h.scaleBy(x:sign,y:1)
                let head = guide.point(guide.reach)
                pool(&h,head,bright.opacity(strength*0.96),8.6*u)
                pool(&h,pt(0,d),bright.opacity(strength*0.55),8*u)
            }
        }
    }
}
