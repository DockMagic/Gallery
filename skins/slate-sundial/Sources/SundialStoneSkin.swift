import DockMagicKit
import SwiftUI

func stone(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8) & 255)/255, blue: Double(n & 255)/255)
}

struct SundialStoneSkin: DockSkin {
    let id = "sundial-stone"
    let name = "Sundial Stone"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: stone(0x321c10), secondaryText: stone(0x50301c), separator: stone(0x89613a))
    }
    func background(_ c: SkinContext) -> some View { Quarry(c: c) }
}

func sweep(_ elapsed: Double) -> CGFloat {
    (1 - cos(min(1,max(0,elapsed / 5.4)) * 2 * .pi))/2
}

struct Rim {
    let w,h: CGFloat
    let side: Bool
    var endInset: CGFloat { side ? 3.2 : 1.1 }
    var outer: CGRect { CGRect(x:side ? -1.15 : -1.9,y:-2,width:w+(side ? 2.3 : 3.8),height:h+4) }
    var inner: CGRect { CGRect(x:endInset,y:3.35,width:w-2*endInset,height:h-6.7) }
    var center: CGPoint { CGPoint(x:w/2,y:h/2) }
    var radius: CGFloat { 5.5 }
    var endX: CGFloat { (outer.maxX+inner.maxX)/2 }
    var run: CGFloat { endX-radius-5 }
    var bend: CGFloat { radius * .pi/2 }
    var distance: CGFloat { run+bend+h-6-radius-0.675 }
    var length: CGFloat { min(30,max(24,w*0.54)) }

    // Distance along the centre of the raised band, with a normal offset.
    func point(_ s: CGFloat,_ offset: CGFloat = 0) -> CGPoint {
        let cy = radius+0.675
        if s <= run { return CGPoint(x:5+s,y:0.675-offset) }
        if s >= run+bend { return CGPoint(x:endX+offset,y:cy+s-run-bend) }
        let angle = (s-run)/radius
        return CGPoint(x:endX-radius+(radius+offset)*sin(angle),y:cy-(radius+offset)*cos(angle))
    }
    func segment(_ t: CGFloat, returning: Bool) -> (start: CGFloat, step: CGFloat) {
        let tail = (distance-length)*t
        return returning ? (tail+length,-length) : (tail,length)
    }
    func groove(_ start: CGPoint,_ major: Bool) -> CGPoint {
        let x = start.x-center.x, y = start.y-center.y
        let bound = min(outer.width/2/max(0.01,abs(x)),outer.height/2/max(0.01,abs(y)))
        let scale = min((major ? 6.5 : 4.4)/hypot(x,y),(bound-1)*(major ? 0.96 : 0.76))
        return CGPoint(x:start.x+x*scale,y:start.y+y*scale)
    }
}

struct Quarry: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start: Date?
    var body: some View {
        ZStack {
            Canvas { g, size in
                slab(&g, size)
                for (i,r) in c.tiles.enumerated() {
                    plaque(&g, r, i)
                    dial(&g,r,0,false)
                }
                seat(&g,c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                seat(&g,c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                seat(&g,c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                if let start, !reduce, !c.isPreview {
                    DMAnimation(c, fps: 30) { _ in
                        frame(c.tiles[i], Date().timeIntervalSince(start))
                    }
                } else {
                    frame(c.tiles[i], c.isPreview || reduce ? 1.49 : 0)
                }
            }
        }.task(id: c.hoveredIndex) {
            start = nil
            guard c.hoveredIndex != nil, !reduce, !c.isPreview else { return }
            start = Date()
            do { try await Task.sleep(for: .seconds(5.45)) } catch { return }
            start = nil
        }
    }
    func frame(_ r: CGRect,_ t: CGFloat) -> some View {
        Canvas { g,_ in dial(&g,r,t,true) }
    }
    var side: Bool { c.edge != .bottom }

    func cut(_ r: CGRect,_ d: CGFloat) -> Path {
        let x = r.minX, y = r.minY, a = r.maxX, b = r.maxY
        return poly([(x+d,y),(a-d,y),(a,y+d),(a,b-d),(a-d,b),(x+d,b),(x,b-d),(x,y+d)])
    }
    func poly(_ points: [(CGFloat,CGFloat)]) -> Path {
        Path { p in
            p.addLines(points.map { CGPoint(x:$0.0,y:$0.1) })
            p.closeSubpath()
        }
    }
    func wash(_ g: inout GraphicsContext,_ p: Path,_ colors: [Int]) {
        let r = p.boundingRect
        g.fill(p,with:.linearGradient(Gradient(colors:colors.map(stone)),startPoint:r.origin,endPoint:CGPoint(x:r.minX+r.height*0.18,y:r.maxY)))
    }
    func slab(_ g: inout GraphicsContext,_ size: CGSize) {
        let r = CGRect(origin:.zero,size:size)
        let w = size.width, h = size.height
        let shell = cut(r,6)
        g.fill(shell,with:.color(stone(0xb29769)))
        g.fill(poly([(0,6),(6,0),(w-6,0),(w,6),(w-5,8),(w-8,4.5),(8,4.5),(4.5,8)]),with:.color(stone(0xffedbe)))
        g.fill(poly([(w-6,0),(w,6),(w,h-6),(w-5,h-8),(w-5,8)]),with:.color(stone(0x94754e)))
        g.fill(poly([(0,h-6),(5,h-8),(8,h-4.5),(w-8,h-4.5),(w-5,h-8),(w,h-6),(w-6,h),(6,h)]),with:.color(stone(0x74563a)))
        g.fill(poly([(0,6),(6,0),(4.5,8),(4.5,h-8),(0,h-6)]),with:.color(stone(0xe7d4a8)))
        wash(&g,cut(r.insetBy(dx:4.5,dy:4.5),3.5),[0xaca28c,0xd6cfb9,0xbeb49e,0x948775])
        mineral(g,r,shell,true)
        for k in 0..<4 {
            var v = g
            switch k {
            case 1: v.translateBy(x:w,y:h); v.rotate(by:.degrees(180))
            case 2: v.translateBy(x:w,y:0); v.rotate(by:.degrees(90))
            case 3: v.translateBy(x:0,y:h); v.rotate(by:.degrees(-90))
            default: break
            }
            let length = k < 2 ? w : h
            let x = k%2 == 0 ? length-19 : 13
            v.fill(poly([(x,0),(x+8,0),(x+5,2.8),(x+2,2)]),with:.color(stone(0x765a39)))
            v.fill(poly([(x+2,2),(x+5,2.8),(x+8,0),(x+6,3.9)]),with:.color(stone(0xd6bd90)))
        }
    }
    func mineral(_ ctx: GraphicsContext,_ r: CGRect,_ mask: Path,_ rough: Bool) {
        var g = ctx
        g.clip(to:mask)
        g.translateBy(x:r.minX,y:r.minY)
        let w = r.width, h = r.height
        var seed = UInt64(abs(r.minX+r.minY)*73)+7981
        func noise() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 48)/65536
        }
        for _ in 0..<Int(w*h/95) {
            let x = noise()*w, y = noise()*h, a = 4+noise()*13
            let patch = poly([(x-a,y),(x-a*0.5,y-a*noise()),(x+a*0.3,y-a*0.65),
                              (x+a,y),(x+a*noise(),y+a*0.75),(x-a*0.6,y+a*0.5)])
            let tint = stone(noise()>0.5 ? 0xfff5dc : 0x73644c)
            g.fill(patch,with:.radialGradient(Gradient(colors:[tint.opacity(rough ? 0.13 : 0.033),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:a))
        }
        var grain = Path()
        for _ in 0..<Int(w*h/6) {
            grain.addRect(CGRect(x:noise()*w,y:noise()*h,width:0.4+noise(),height:0.4+noise()*0.5))
        }
        g.fill(grain,with:.color(stone(0x604b2c).opacity(rough ? 0.18 : 0.10)))

        for _ in 0..<Int(w*h/33) {
            let x = noise()*w, y = noise()*h
            if !rough && min(x,y,w-x,h-y)>2.5 { continue }
            let a = 1+noise()*(rough ? 3.6 : 1.35), b = a*(0.32+noise()*0.43)
            let hole = poly([(x,y),(x+a*0.65,y-b*0.25),(x+a,y+b*0.31),(x+a*noise(),y+b),(x+0.2,y+b*0.6)])
            g.fill(hole,with:.color(stone(0x62482e).opacity(rough ? 0.28+noise()*0.41 : 0.24)))
        }
    }
    func seat(_ g: inout GraphicsContext,_ rect: CGRect?,_ hot: Bool,_ down: Bool) {
        guard let r = rect else { return }
        let p = Path(ellipseIn:r)
        wash(&g,p,[0x926030,0xffebba])
        wash(&g,Path(ellipseIn:r.insetBy(dx:1.4,dy:1.4)),down ? [0xca995b,0xeec987] : hot ? [0xffedaf,0xffc453] : [0xe6b976,0xf7dca3])
    }
    func plaque(_ g: inout GraphicsContext,_ r: CGRect,_ i: Int) {
        let down = c.pressedIndex == i, hot = c.hoveredIndex == i
        let a = r.insetBy(dx:side ? 0 : 0.7,dy:side ? 0.6 : 0)
        let d = min(6,min(a.width,a.height)*0.14)
        // Cut joints continue from the chamfers to the lip of the block.
        for sign: CGFloat in [-1,1] {
            let x = sign < 0 ? a.minX : a.maxX
            let y = sign < 0 ? a.minY : a.maxY
            var joint = Path()
            joint.move(to:CGPoint(x:x-sign*d,y:y))
            joint.addLine(to:CGPoint(x:x+sign*1.5,y:y+sign*1.5))
            g.stroke(joint,with:.color(stone(0x966633)),lineWidth:1.4)
        }
        g.fill(cut(a.offsetBy(dx:0.6,dy:down ? 0.4 : 2),d),with:.color(stone(0x77431c).opacity(0.75)))
        wash(&g,cut(a,d),down ? [0x825027,0xffdf93] : [0xfff1c3,0xe1b478,0xa36a32])
        let face = a.insetBy(dx:1.6,dy:2)
        wash(&g,cut(face,d-1),down ? [0xe4b577,0xf1cd8d] : hot ? [0xffda78,0xffebac,0xffcf68] : [0xebd29f,0xf6e5bf,0xe7ca96])
        mineral(g,face,cut(face,d-1),false)
    }
    func dial(_ ctx: inout GraphicsContext,_ r: CGRect,_ t: CGFloat,_ hot: Bool) {
        var g = ctx
        g.translateBy(x:c.edge == .right ? r.maxX : r.minX,y:r.minY)
        if side {
            g.rotate(by:.degrees(90))
            if c.edge == .left { g.scaleBy(x:1,y:-1) }
        }
        let w = side ? r.height : r.width, h = side ? r.width : r.height
        let rim = Rim(w:w,h:h,side:side)
        let outside = Path(roundedRect:rim.outer,cornerRadius:7)
        let inside = Path(roundedRect:rim.inner,cornerRadius:3)
        var band = outside
        band.addPath(inside)
        var v = g
        v.clip(to:band,style:FillStyle(eoFill:true))
        if !hot {
            let active = c.hoveredIndex.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil } == r
            let down = c.pressedIndex.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil } == r
            wash(&v,outside,down ? [0xb29465,0xe3ca97] : active ? [0xffde85,0xffc365,0xe99e40] : [0xe2c38c,0xf3dca5,0xc5a06a])
            v.stroke(outside,with:.color(stone(down ? 0x82603b : 0xffedbc)),lineWidth:2.3)
            v.stroke(inside,with:.color(stone(down ? 0xffe4ac : 0x866440)),lineWidth:2)
            let ring = rim.inner.insetBy(dx:-0.95,dy:-1.28)
            v.stroke(Path(roundedRect:ring,cornerRadius:4.3),with:.color(stone(0x937043)),lineWidth:0.65)
            func carve(_ start: CGPoint,_ index: Int) {
                let major = index%3 == 0
                let end = rim.groove(start,major)
                var line = Path()
                line.move(to:start)
                line.addLine(to:end)
                v.stroke(line,with:.color(stone(major ? 0x654423 : 0x785329)),lineWidth:major ? 2.1 : 1.55)
                if major {
                    let dot = CGRect(x:start.x-1.24,y:start.y-1.24,width:2.48,height:2.48)
                    wash(&v,Path(ellipseIn:dot),[0x422b17,0x946738])
                }
            }
            let n = max(1,Int((w-12)/29))
            for i in -n...n {
                let x = w/2+CGFloat(i)*(w/2-10)/CGFloat(n)
                if x>13 { carve(CGPoint(x:x,y:ring.minY),abs(i)) }
                carve(CGPoint(x:x,y:ring.maxY),abs(i))
            }
            for i in -1...1 {
                let y = h/2+CGFloat(i)*(h/2-10)
                if y>12 { carve(CGPoint(x:ring.minX,y:y),abs(i)) }
                carve(CGPoint(x:ring.maxX,y:y),abs(i))
            }
            if active { return }
        }
        if hot {
            let progress = sweep(t)
            let pass = rim.segment(progress,returning:false)
            let tail = pass.start, head = tail+pass.step
            let incoming = rim.segment(progress,returning:true)
            let blend = min(1,max(0,(t-2.53)/0.34))
            for (position, strength) in [(head+3,1-blend),(incoming.start+incoming.step-3,blend)] where strength>0 {
            let light = rim.point(position)
            var sun = v
            sun.opacity = strength
            sun.fill(outside,with:.radialGradient(Gradient(colors:[stone(0xffe577).opacity(0.92),stone(0xffaf23).opacity(0.5),.clear]),center:light,startRadius:0,endRadius:9))
            }
            var wedge = Path()
            for i in 0...60 {
                let u = CGFloat(i<=30 ? i : 60-i)/30
                let p = rim.point(tail+u*rim.length,(i<=30 ? 1 : -1)*(1-u*u)*2.64)
                if i==0 { wedge.move(to:p) } else { wedge.addLine(to:p) }
            }
            wedge.closeSubpath()
            let umber = stone(0x592b10)
            v.fill(wedge,with:.linearGradient(Gradient(stops:[
                .init(color:umber.opacity(0.45),location:0),
                .init(color:umber.opacity(0.40),location:0.82),
                .init(color:umber.opacity(0),location:1)
            ]),startPoint:rim.point(tail),endPoint:rim.point(head)))
        }
        // Keep the blade upright in screen space, including both side Docks.
        var b = ctx
        b.translateBy(x:c.edge == .right ? r.maxX-3.2 : r.minX+3.2,y:r.minY+(side ? 5.6 : 4.2))
        if c.edge == .right { b.scaleBy(x:-1,y:1) }
        b.fill(poly([(-3,1),(10,-2),(5,2.8),(-2,3.6)]),with:.color(stone(0x552b0c).opacity(0.36)))
        let foot = CGRect(x:-5,y:-3,width:10,height:6.5)
        wash(&b,Path(ellipseIn:foot.offsetBy(dx:0,dy:1)),[0xb0793e,0x532b0e])
        wash(&b,Path(ellipseIn:foot),[0xffcd6c,0x99521b,0xe7a548])
        wash(&b,poly([(-3,0.6),(-1.2,-7.4),(4,0.6)]),[0xffd375,0xb56819,0x73330e])
        b.fill(poly([(-3,0.6),(-1.2,-7.4),(-0.6,1)]),with:.color(stone(0x603513)))
        b.fill(poly([(-1.2,-7.4),(-0.6,1),(1.25,0.8)]),with:.color(stone(0xffe288)))
    }
}
