import SwiftUI
import DockMagicKit

private func tone(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct ScallopRibsSkin: DockSkin {
    let id = "scallop-ribs"
    let name = "Scallop Ribs"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: tone(0x391c17), secondaryText: tone(0x603329), separator: .clear)
    }
    func background(_ c: SkinContext) -> some View { Mantle(c: c) }
}

enum Fan {
    static func lift(_ time: CGFloat, _ position: CGFloat) -> CGFloat {
        let t = min(1,max(0,(time - position*0.68)/0.32))
        return t*t*(3-2*t)
    }
    static func count(_ w: CGFloat, _ side: Bool) -> Int {
        let original = max(2,Int(((w-16)/(side ? 23 : 24)).rounded()))
        return side ? (original+1)/2 : original
    }

    static func rim(_ w: CGFloat, _ h: CGFloat, _ side: Bool) -> CGFloat {
        if side { return min(h*0.22,16.6) }
        return min(h*0.226,w < h*1.35 ? 12.9 : 17.2)
    }

    static func bow(_ a: CGPoint, _ b: CGPoint, _ index: Int) -> CGPoint {
        let sign: CGFloat = index < 4 ? -1 : (index == 4 ? 0 : 1)
        return CGPoint(x:(a.x+b.x)/2-7.5,y:(a.y+b.y)/2+sign*7)
    }

    struct Rib {
        let foot, tip: CGPoint
        let angle, swing, half, open: CGFloat
    }

    static func rib(_ i: Int, width w: CGFloat, depth d: CGFloat,
                    side: Bool, seed: Int, progress: CGFloat, pressed: Bool, lower: Bool = false) -> Rib {
        let n = count(w,side)
        let f: CGFloat = n == 1 ? 0 : CGFloat(i)/CGFloat(n-1)
        let pitch = (w-16)/CGFloat(n)
        let phase = CGFloat(seed)*2.1 + CGFloat(i)*1.54
        let t = lift(progress,n == 1 ? (lower ? 0.86 : 0.18) : f*0.88)
        let degrees: CGFloat = side ? (n == 1 ? 36 : 23+25*f) : 2+43*f
        let rest = (degrees+0.7*sin(phase))*CGFloat.pi/180
        let turn = (9+0.8*cos(phase))*CGFloat.pi/180*t
        let y = 5.45+0.14*sin(phase)
        let rise = max(4,d+1-y)
        let x = 16 + pitch*(CGFloat(i)+0.5)+0.45*sin(phase)
        let foot = CGPoint(x:x-rise*tan(rest),y:y+rise)
        let reach = rise+4.5*t-(pressed ? 2 : 0)
        let tip = CGPoint(x:foot.x+reach*tan(rest-turn),y:foot.y-reach)
        return Rib(foot:foot,tip:tip,angle:rest-turn,swing:turn,half:pitch/2,open:t)
    }

    static func clay(_ i: Int, open: CGFloat = 0) -> Gradient {
        let pale = i%3 == 1
        let base = pale ? [0xc57d59,0xffe6ba,0xffdfb2,0xe2a579] :
                          [0xb36146,0xffbd90,0xf8ab80,0xd98960]
        let warm = [0x94382b,0xff8967,0xff684e,0xcd4736]
        let colors: [Color] = zip(base,warm).map { (a: Int,b: Int) -> Color in
            func component(_ shift: Int) -> Double {
                let u = Double((a >> shift)&255), v = Double((b >> shift)&255)
                return (u+(v-u)*Double(open))/255
            }
            return Color(red:component(16),green:component(8),blue:component(0))
        }
        return Gradient(colors:colors)
    }
}

private struct Mantle: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var depth: CGFloat { side ? c.size.width : c.size.height }
    var length: CGFloat { side ? c.size.height : c.size.width }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    var body: some View {
        // Replacing the animated view cancels any in-flight interpolation.
        let still = reduce || !c.dockVisible || c.isPreview
        ZStack(alignment: .topLeading) {
            Canvas { g,_ in
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                let h = depth, l = length
                let bounds = CGRect(x:0.6,y:0.6,width:l-1.2,height:h-1.2)
                let shape = Path(roundedRect:bounds,cornerRadius:h*0.29)
                g.clip(to: shape)
                let tiles = c.tiles.map(local)
                let start = tiles.first?.minX ?? 0
                let end = tiles.last?.maxX ?? 0
                let base = Path(CGRect(x:start,y:8.2,width:max(0,end-start),height:h-16.4))
                g.fill(base,with:.color(tone(0xe4a176)))

                // A fan crosses each joint from the previous face to the next hinge.
                for (prev,next) in zip(tiles,tiles.dropFirst()) {
                    let gap = next.minX-prev.maxX
                    guard gap > 0 else { continue }
                    var joint = g
                    joint.translateBy(x:prev.maxX,y:h/2)
                    let m = h/2
                    let tips = [CGPoint(x:-8,y:7-m),CGPoint(x:gap+3,y:7-m),
                                CGPoint(x:gap+9,y:-m*0.49),CGPoint(x:gap+6,y:-m*0.12),
                                CGPoint(x:gap+8,y:m*0.37),CGPoint(x:gap+4,y:m-7),
                                CGPoint(x:-8,y:m-7)]
                    for i in 0..<6 {
                        let a = tips[i], b = tips[i+1]
                        let crest = CGPoint(x:(a.x+b.x)/2+(i==0 || i==5 ? 0 : 6),
                                            y:(a.y+b.y)/2+(i==0 ? -9 : (i==5 ? 9 : 0)))
                        let root = CGPoint(x:-14,y:CGFloat(i-3)*2)
                        var wedge = Path()
                        wedge.move(to:root)
                        wedge.addLine(to:a)
                        wedge.addQuadCurve(to:b,control:crest)
                        wedge.addLine(to:CGPoint(x:root.x,y:root.y+2))
                        wedge.closeSubpath()
                        joint.fill(wedge,with:.linearGradient(Fan.clay(i%2),startPoint:a,endPoint:b))
                        joint.stroke(wedge,with:.color(tone(0x92452c)),lineWidth:1.25)
                    }
                }
                for reverse in [false,true] {
                    let span = reverse ? start : l-end
                    if reverse && span < 16 && c.pinButton == nil {
                        let lip = Path(ellipseIn:CGRect(x:1,y:h*0.15,width:span*2,height:h*0.7))
                        g.fill(lip,with:.linearGradient(Fan.clay(0),startPoint:.zero,endPoint:CGPoint(x:span,y:h/2)))
                        continue
                    }
                    guard span > 1 else { continue }
                    var cap = g
                    cap.translateBy(x:reverse ? start : end,y:h/2)
                    if reverse { cap.scaleBy(x:-1,y:1) }
                    let m = h/2-1
                    let hinge = CGPoint(x:span-2,y:0)
                    let rootWidth = min(8,span*0.22)
                    let edges = [CGPoint(x:span-6,y:-m*0.73),CGPoint(x:span*0.62,y:5-m),
                                 CGPoint(x:span*0.29,y:6-m),CGPoint(x:2,y:8-m),
                                 CGPoint(x:-3,y:-m*0.27),CGPoint(x:-3,y:m*0.27),
                                 CGPoint(x:2,y:m-8),CGPoint(x:span*0.29,y:m-6),
                                 CGPoint(x:span*0.62,y:m-5),CGPoint(x:span-6,y:m*0.73)]
                    func bend(_ p: CGPoint) -> CGPoint {
                        CGPoint(x:(p.x+hinge.x)*0.5-abs(p.y)*0.15,y:p.y*0.28)
                    }
                    for i in 0..<9 {
                        let a = edges[i], b = edges[i+1]
                        let sign: CGFloat = i < 4 ? -1 : (i == 4 ? 0 : 1)
                        let crest = CGPoint(x:(a.x+b.x)/2-(abs(i-4)<2 ? 6 : 0),y:(a.y+b.y)/2+sign*8)
                        var fan = Path()
                        fan.move(to:CGPoint(x:hinge.x,y:rootWidth*(CGFloat(i)/4.5-1)))
                        fan.addQuadCurve(to:a,control:bend(a))
                        fan.addQuadCurve(to:b,control:crest)
                        fan.addQuadCurve(to:CGPoint(x:hinge.x,y:rootWidth*(CGFloat(i+1)/4.5-1)),control:bend(b))
                        fan.closeSubpath()
                        cap.fill(fan,with:.linearGradient(Fan.clay(i),startPoint:a,endPoint:b))
                        cap.stroke(fan,with:.color(tone(0x93442b)),lineWidth:1.25)
                        var growth = cap
                        growth.clip(to:fan)
                        for scale:CGFloat in [0.74,0.87] {
                            var band = Path()
                            band.move(to:a)
                            band.addQuadCurve(to:b,control:Fan.bow(a,b,i))
                            var ink = growth
                            ink.translateBy(x:hinge.x*(1-scale),y:0)
                            ink.scaleBy(x:scale,y:scale)
                            ink.stroke(band,with:.color(tone(0xa45739)),lineWidth:1.2)
                        }
                    }
                }

                if let divider = c.separator {
                    let r = local(divider)
                    var arc = Path()
                    arc.move(to:CGPoint(x:r.midX+3,y:r.minY))
                    arc.addQuadCurve(to:CGPoint(x:r.midX+3,y:r.maxY),
                                     control:CGPoint(x:r.midX-6,y:r.midY))
                    g.stroke(arc,with:.color(tone(0x89452b).opacity(0.75)),lineWidth:1.25)
                }
                for (rect,hot,down) in [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)] {
                    guard let rect else { continue }
                    let r = local(rect).insetBy(dx:0.3,dy:0.3)
                    let seat = Path(ellipseIn:r)
                    g.stroke(seat,with:.color(tone(0xad4932)),lineWidth:2.4)
                    g.fill(seat,with:.linearGradient(Gradient(colors:[tone(down ? 0xee9068 : 0xfff9dd),tone(hot ? 0xff9769 : 0xffdaab)]),startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = local(c.tiles[i])
                let hot = c.hoveredIndex == i && c.dockVisible
                let down = c.pressedIndex == i && c.dockVisible
                let progress: CGFloat = hot || down ? (c.isPreview ? 0.65 : 1) : 0
                Valve(side:side, seed:i, progress:progress, down:down)
                    .frame(width:side ? depth : r.width+8,height:side ? r.width+8 : depth)
                    .animation(still ? nil : .easeInOut(duration:hot ? 1.24 : 0.78),value:progress)
                    .id(still)
                    .offset(x:side ? 0 : r.minX-4,y:side ? r.minX-4 : 0)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

private struct Valve: View, Animatable {
    let side: Bool
    let seed: Int
    var progress: CGFloat
    let down: Bool
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,s in
            if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            let w = (side ? s.height : s.width)-8, h = side ? s.width : s.height
            g.translateBy(x:4,y:0)
            let compact = side || w < h*1.35
            let inset: CGFloat = compact ? 3.2 : -1.0
            let d = Fan.rim(w,h,side)
            let n = Fan.count(w,side)
            for lower in [false,true] {
                var ctx = g
                if lower { ctx.translateBy(x:0,y:h); ctx.scaleBy(x:1,y:-1) }
                var grooves = Path()
                for i in (0..<n).reversed() {
                    let r = Fan.rib(i,width:w,depth:d,side:side,seed:seed,progress:progress,pressed:down,lower:lower)
                    let a = r.half, t = r.open
                    let x = r.tip.x, y = r.tip.y
                    let tilt = min(1.85,a*sin(r.swing)*0.76)
                    let left = CGPoint(x:x-a-0.35,y:y+2.35+tilt)
                    let right = CGPoint(x:min(w+1.4,x+a+0.35),y:y+2.35-tilt)
                    let root = CGPoint(x:r.foot.x-a*0.82,y:r.foot.y)
                    var rib = Path()
                    rib.move(to:root)
                    rib.addLine(to:left)
                    rib.addQuadCurve(to:right,control:CGPoint(x:x,y:y-2.35))
                    rib.addLine(to:CGPoint(x:r.foot.x+a*0.82,y:r.foot.y))
                    rib.closeSubpath()
                    var shade = ctx
                    if t > 0 {
                        shade.addFilter(.shadow(color:tone(0x802a19).opacity(0.65*t),radius:1.15,x:0.25,y:2))
                    }
                    let axis = side ? r.angle : 0
                    let dx = a*cos(axis)*cos(axis)
                    let dy = a*sin(axis)*cos(axis)
                    let light = CGPoint(x:x-dx,y:y-dy)
                    let shadow = CGPoint(x:x+dx,y:y+dy)
                    shade.fill(rib,with:.linearGradient(Fan.clay(i+seed,open:t),startPoint:light,endPoint:shadow))
                    // The groove meets the valley of the scallop. Draw the seams
                    // after all fills so the next wedge cannot cover their ends.
                    let run = (r.foot.y-left.y)*tan(r.angle)
                    grooves.move(to:CGPoint(x:left.x-run,y:r.foot.y))
                    grooves.addLine(to:left)
                    var bands = ctx
                    bands.clip(to:rib)
                    for offset: CGFloat in (side ? [CGFloat(4)] : [3.1,6.3]) {
                        if offset > 5 && (i+seed)%3 == 0 { continue }
                        let drop = offset+1.15*cos(CGFloat(i)*2.24)
                        let drift = drop*tan(r.angle)
                        let trim = side ? a*0.3 : 3
                        var arc = Path()
                        arc.move(to:CGPoint(x:left.x+trim-drift,y:left.y+drop))
                        arc.addQuadCurve(to:CGPoint(x:right.x-trim-drift,y:right.y+drop),
                                         control:CGPoint(x:x-drift,y:y+drop-4.8))
                        bands.stroke(arc,with:.color(tone(0x98422a).opacity(0.51)),lineWidth:0.88)
                        var lit = bands
                        lit.translateBy(x:0,y:1)
                        lit.stroke(arc,with:.color(tone(0xffebc1).opacity(0.68)),lineWidth:0.85)
                    }
                }
                ctx.stroke(grooves,with:.color(tone(0x733322)),style:StrokeStyle(lineWidth:1.55,lineCap:.round))

                // Open inner edge joins the ear to the first flute.
                let heel = CGPoint(x:0,y:16)
                let join = CGPoint(x:17,y:7.6)
                var ear = Path()
                ear.move(to:heel)
                ear.addQuadCurve(to:CGPoint(x:-1.6,y:10),control:CGPoint(x:-3.8,y:13))
                ear.addCurve(to:CGPoint(x:5.6,y:3.7),control1:CGPoint(x:-3.5,y:3.8),
                             control2:CGPoint(x:1.5,y:0.6))
                ear.addQuadCurve(to:CGPoint(x:12,y:5),control:CGPoint(x:9,y:1.8))
                ear.addQuadCurve(to:join,control:CGPoint(x:16,y:4.6))
                var wing = ear
                wing.addLine(to:CGPoint(x:20,y:18))
                wing.closeSubpath()
                ctx.fill(wing,with:.linearGradient(Fan.clay(seed),startPoint:heel,endPoint:join))
                ctx.stroke(ear,with:.color(tone(0x733322)),style:StrokeStyle(lineWidth:1.55,lineCap:.round))
                for tip in [CGPoint(x:5.6,y:3.7),CGPoint(x:12,y:5)] {
                    var ridge = Path()
                    ridge.move(to:CGPoint(x:1,y:15.7))
                    ridge.addQuadCurve(to:tip,control:CGPoint(x:tip.x*0.38,y:9))
                    ctx.stroke(ridge,with:.color(tone(0xa65135)),lineWidth:1.3)
                }
                if compact {
                    for i in 0..<2 {
                        let y = h*(0.5-0.22*CGFloat(i))
                        let t = Fan.lift(progress,1)
                        let x = w+1.3-(down ? 2 : 0)
                        var blade = Path()
                        blade.move(to:CGPoint(x:w-14,y:h/2-9*CGFloat(i)))
                        blade.addLine(to:CGPoint(x:x-3,y:y-h*0.13))
                        blade.addQuadCurve(to:CGPoint(x:x-3,y:y+h*0.13),control:CGPoint(x:x+3,y:y-3*t))
                        blade.closeSubpath()
                        ctx.fill(blade,with:.linearGradient(Fan.clay(i,open:t),startPoint:CGPoint(x:x,y:y-h*0.13),endPoint:CGPoint(x:x,y:y+h*0.13)))
                    }
                    var seam = Path()
                    seam.move(to:CGPoint(x:w-1.5,y:h*0.38))
                    seam.addQuadCurve(to:CGPoint(x:w-15,y:h*0.46),control:CGPoint(x:w-7,y:h*0.39))
                    ctx.stroke(seam,with:.color(tone(0x924529)),lineWidth:1.3)
                    for inset:CGFloat in [2.5,6.5] {
                        var band = Path()
                        band.move(to:CGPoint(x:w-inset,y:h/2))
                        band.addQuadCurve(to:CGPoint(x:w-inset-16,y:d-2),control:CGPoint(x:w-inset,y:d+3))
                        ctx.stroke(band,with:.color(tone(0xb56345).opacity(0.72)),lineWidth:0.9)
                    }
                }
            }
            let face = CGRect(x:inset,y:d,width:w-2*inset,height:h-2*d)
            var p = Path(roundedRect:face,cornerRadius:face.height/2,style:.continuous)
            if side {
                // Preserve the deeper shoulder while widening the central reading area.
                let safe = min(13.1,d)
                let mid = h/2
                let half = w/2
                let radius = min(half-inset,mid-safe)
                let run = max(0,half-inset-radius)
                p = Path()
                p.move(to:CGPoint(x:inset,y:mid))
                p.addCurve(to:CGPoint(x:half,y:safe),
                           control1:CGPoint(x:inset,y:safe+radius*0.32),
                           control2:CGPoint(x:half-run-radius*0.5,y:(safe+d)/2))
                p.addCurve(to:CGPoint(x:w-inset,y:mid),
                           control1:CGPoint(x:half+run+radius*0.5,y:(safe+d)/2),
                           control2:CGPoint(x:w-inset,y:safe+radius*0.32))
                p.addCurve(to:CGPoint(x:half,y:h-safe),
                           control1:CGPoint(x:w-inset,y:h-safe-radius*0.32),
                           control2:CGPoint(x:half+run+radius*0.5,y:h-(safe+d)/2))
                p.addCurve(to:CGPoint(x:inset,y:mid),
                           control1:CGPoint(x:half-run-radius*0.5,y:h-(safe+d)/2),
                           control2:CGPoint(x:inset,y:h-safe-radius*0.32))
                p.closeSubpath()
            } else if !compact {
                let a = face.minX, z = face.maxX, m = h/2
                p = Path()
                p.move(to:CGPoint(x:a,y:m))
                p.addCurve(to:CGPoint(x:a+16,y:d-0.9),control1:CGPoint(x:a,y:d+4),control2:CGPoint(x:a+4,y:d-0.3))
                p.addQuadCurve(to:CGPoint(x:z-16,y:d-0.9),control:CGPoint(x:w/2,y:d+1.2))
                p.addCurve(to:CGPoint(x:z,y:m),control1:CGPoint(x:z-4,y:d-0.3),control2:CGPoint(x:z,y:d+4))
                p.addCurve(to:CGPoint(x:z-16,y:h-d+0.9),control1:CGPoint(x:z,y:h-d-4),control2:CGPoint(x:z-4,y:h-d+0.3))
                p.addQuadCurve(to:CGPoint(x:a+16,y:h-d+0.9),control:CGPoint(x:w/2,y:h-d-1.2))
                p.addCurve(to:CGPoint(x:a,y:m),control1:CGPoint(x:a+4,y:h-d+0.3),control2:CGPoint(x:a,y:h-d-4))
                p.closeSubpath()
            }
            g.stroke(p,with:.color(tone(0x9c4130).opacity(0.78)),lineWidth:2.6)
            g.stroke(p,with:.color(tone(0xffdfa6)),lineWidth:1.4)
            let colors = down ? [0xf3af81,0xffdbab,0xffedcb] : [0xffedce,0xfffae9,0xfff5de,0xffdfb9]
            g.fill(p,with:.linearGradient(Gradient(colors:colors.map(tone)),startPoint:CGPoint(x:0,y:d),endPoint:CGPoint(x:0,y:h-d)))
        }
    }
}
