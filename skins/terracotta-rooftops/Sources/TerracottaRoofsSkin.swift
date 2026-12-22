import DockMagicKit
import SwiftUI

struct TerracottaRoofsSkin: DockSkin {
    let id = "terracotta-roofs"
    let name = "Terracotta Roofs"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors { SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .orange.opacity(0.09), text: ink(0xfff3d5), secondaryText: ink(0xffdfb7), separator: ink(0x6f3838)) }
    func background(_ c: SkinContext) -> some View { Town(c: c) }
}

func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct Town: View {
    let c: SkinContext
    var body: some View {
        let scene = Street(c)
        ZStack {
            Canvas { g,_ in scene.paint(&g) }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,_ in scene.motion(&g, Double(t)) }
            }
        }
    }
}

func lamp(_ t: Double, _ index: Int) -> Double {
    let x = (t + 20 - Double(index % 5)*2.5).truncatingRemainder(dividingBy: 20)
    let v = max(0,min(1,x/1.6,(10-x)/1.6))
    return v*v*(3-2*v)
}
func flick(_ t: Double) -> Double {
    let u = min(1,t.truncatingRemainder(dividingBy: 9)/1.8)
    return sin(u * .pi * 2)*sin(u * .pi)
}

extension GraphicsContext {
    mutating func box(_ r: CGRect,_ color: Int,_ radius: CGFloat = 0,_ alpha: Double = 1) {
        fill(Path(roundedRect:r,cornerRadius:radius),with:.color(ink(color).opacity(alpha)))
    }
    mutating func line(_ p: Path,_ color: Int,_ width: CGFloat,_ alpha: Double = 1) {
        stroke(p,with:.color(ink(color).opacity(alpha)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    mutating func wash(_ r:CGRect,_ a:Int,_ b:Int) {
        fill(Path(r),with:.linearGradient(Gradient(colors:[ink(a),ink(b)]),startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
    }
    // Rows of overlapping convex clay pans.
    mutating func roof(_ r:CGRect, rows:Int, bright:Bool) {
        let n = max(1,Int((r.width/9).rounded()))
        let w = r.width/CGFloat(n), h = r.height/CGFloat(rows)
        box(r,0x421e27)
        for j in (0..<rows).reversed() {
            for k in 0..<n {
                let x = r.minX + CGFloat(k)*w
                let y = r.minY + CGFloat(j)*h
                let pan = CGRect(x:x,y:y,width:w-0.35,height:h+1.8)
                let tone = (k*7+j*5+k/3)%4
                let paints = bright ? [0xd75d39,0xe97947,0xc94c32,0xf18a55] : [0x84382e,0x723031,0x913e32,0x80332b]
                box(pan.offsetBy(dx:0,dy:1.2),0x341922,2)
                box(pan,paints[tone],2)
                box(CGRect(x:x+1,y:y+0.4,width:w*0.28,height:h+0.6),bright ? 0xffb16b:0xaf563b,1,bright ? 0.95:0.56)
            }
        }
    }
}

struct Street {
    let c: SkinContext
    let bounds: CGRect
    let perches:[CGRect]
    let props: [CGRect]
    init(_ c: SkinContext) {
        self.c = c
        bounds = CGRect(origin:.zero,size:c.size)
        var obstacles = c.occupied
        if let d = c.separator { obstacles.append(d) }
        var gaps:[CGRect] = []
        if c.edge == .bottom {
            let controls = [c.addButton,c.settingsButton].compactMap{$0}
            let start = controls.map(\.minX).min() ?? bounds.maxX
            let end = controls.map(\.maxX).max() ?? bounds.maxX
            let left = obstacles.filter{$0.maxX <= start}.map(\.maxX).max() ?? 0
            for (a,b) in [(left,start),(end,bounds.maxX)] {
                gaps.append(CGRect(x:a+1,y:1,width:max(0,b-a-2),height:bounds.height-2))
            }
        } else if let p = c.pinButton {
            let h = c.tiles.map(\.minY).min() ?? p.maxY
            for (a,b) in [(CGFloat(0),p.minX),(p.maxX,bounds.maxX)] {
                gaps.append(CGRect(x:a+1,y:1,width:max(0,b-a-2),height:max(0,h-2)))
            }
        }
        let controls = [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap{$0}
        perches = Street.perches(c.tiles,c.edge == .bottom,bounds,controls)
        props = Street.fit(gaps,obstacles)
    }
    static func perches(_ tiles:[CGRect],_ bottom:Bool,_ bounds:CGRect,_ blocked:[CGRect]) -> [CGRect] {
        var result:[CGRect] = []
        for (a,b) in zip(tiles,tiles.dropFirst()) {
            let gap = bottom ? b.minX-a.maxX : b.minY-a.maxY
            // Centre on the seam, using only the outer padding of neighbouring faces.
            let h = bottom ? min(29,(gap+8)*1.6,bounds.height-8):min(23,gap+12)
            guard h >= 11 else { continue }
            let w = bottom ? h*0.625:h*0.96
            let x = bottom ? (a.maxX+b.minX)/2 : bounds.width*((result.count/2)%2 == 0 ? 0.24:0.76)
            let y = bottom ? h/2+1 : (a.maxY+b.minY)/2-2
            let r = CGRect(x:x-w/2,y:y-h/2,width:w,height:h)
            if bounds.insetBy(dx:1,dy:1).contains(r) && !blocked.contains(where:{$0.insetBy(dx:-12,dy:-7).intersects(r)}) {
                result.append(r)
            }
        }
        if result.count <= 3 { return result }
        return [result[0],result[result.count/2],result[result.count-1]]
    }
    static func fit(_ gaps:[CGRect],_ obstacles:[CGRect]) -> [CGRect] {
        return gaps.compactMap { gap in
            let scale = min(1.55,gap.width/16,gap.height/22)
            guard scale >= 0.78 else { return nil }
            let r = CGRect(x:gap.midX-8*scale,y:gap.minY+(gap.height-22*scale)*0.32,width:16*scale,height:22*scale)
            return obstacles.contains(where:{$0.intersects(r)}) ? nil:r
        }
    }
    var cottages:[CGRect] {
        var sites:[CGRect] = []
        if c.edge == .bottom {
            for r in props {
                let y = r.maxY-2
                sites.append(CGRect(x:r.minX+1,y:y,width:r.width-2,height:bounds.height-y-2))
            }
        } else if let a = c.addButton, let b = c.settingsButton {
            let w = min(a.minX,b.minX,bounds.width-max(a.maxX,b.maxX))-2
            let y = min(a.minY,b.minY)
            for x in [CGFloat(1),bounds.width-w-1] {
                sites.append(CGRect(x:x,y:y,width:w,height:min(a.height,b.height)))
            }
        }
        let blocked = c.occupied + [c.separator].compactMap{$0}
        return sites.filter { site in
            site.width >= 9 && site.height >= 14 && bounds.contains(site) &&
            !blocked.contains(where:{$0.intersects(site)})
        }
    }
    func pane(_ site:CGRect) -> CGRect {
        CGRect(x:site.midX-2.5,y:site.maxY-10,width:5,height:8)
    }
    func paint(_ g:inout GraphicsContext) {
        g.wash(bounds,0xffac89,0xffdda2)
        if c.edge == .bottom {
            let y = bounds.height*0.76
            g.wash(CGRect(x:0,y:y,width:bounds.width,height:bounds.height-y),0xdf8154,0xa74736)
        }
        for r in cottages {
            g.wash(r,0xffcf91,0xe68552)
            if c.edge != .bottom {
                g.roof(CGRect(x:r.minX,y:r.minY,width:r.width,height:3),rows:1,bright:true)
            }
            g.box(pane(r),0x482231,2)
        }
        var town = g
        for control in [c.separator,c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
            town.clip(to:Path(control.insetBy(dx:-1,dy:-1)),options:.inverse)
        }
        for (i,r) in c.tiles.enumerated() {
            street(&town,r,i)
        }
        for (i,r) in c.tiles.enumerated() {
            if c.hoveredIndex == i || c.pressedIndex == i {
                house(&g,r,c.pressedIndex == i)
            }
        }
        for (i,r) in perches.enumerated() {
            perch(&g,r,i == perches.count/2,nil)
        }
        for (button,state) in [(c.pinButton,SkinControl.pin),(c.addButton,.add),(c.settingsButton,.settings)] {
            if let r = button {
                g.box(r.insetBy(dx:-0.8,dy:-0.8),0xffc585,4)
                g.box(r,c.pressedControl == state ? 0x321823 : c.hoveredControl == state ? 0x94422c:0x54262a,4)
            }
        }
        for (i,r) in props.enumerated() {
            var p = g
            p.translateBy(x:r.minX,y:r.minY)
            let s = r.width/16
            p.scaleBy(x:s,y:s)
            if i > 0 && !perches.isEmpty {
                // Ochre bell tower with an arched opening.
                p.box(CGRect(x:3,y:7,width:10,height:11),0xb95c36)
                p.box(CGRect(x:3,y:7,width:7,height:11),0xffdf99)
                p.box(CGRect(x:4.5,y:8,width:4,height:7),0x552533,2)
                var cap = Path()
                cap.move(to:CGPoint(x:1,y:7))
                cap.addLine(to:CGPoint(x:8,y:1))
                cap.addLine(to:CGPoint(x:15,y:7))
                p.fill(cap,with:.color(ink(0x9c3728)))
            } else if i == 0 {
                p.box(CGRect(x:4,y:9,width:8,height:10),0x883931)
                p.box(CGRect(x:4,y:9,width:5,height:10),0xfff0bd)
                p.box(CGRect(x:2.5,y:8,width:11,height:3),0x86302a,0.7)
                p.box(CGRect(x:3,y:8,width:10,height:1),0xec7544)
            } else {
                let fur = 0x321e2d
                p.fill(Path(ellipseIn:CGRect(x:4,y:8,width:8,height:11)),with:.color(ink(fur)))
                p.fill(Path(ellipseIn:CGRect(x:3.5,y:4,width:8,height:7)),with:.color(ink(fur)))
                var ears = Path()
                ears.move(to:CGPoint(x:4,y:8))
                for (x,y) in [(3,2),(7,6),(11,2),(11,8)] { ears.addLine(to:CGPoint(x:x,y:y)) }
                p.fill(ears,with:.color(ink(fur)))
            }
            p.roof(CGRect(x:0,y:17,width:16,height:2.2),rows:1,bright:true)
        }
    }
    func perch(_ g:inout GraphicsContext,_ r:CGRect,_ cat:Bool,_ t:Double?) {
        var p = g
        p.translateBy(x:r.midX,y:r.maxY)
        let h = r.height
        let w = r.width
        let fur = 0x301929
        if let t {
            if cat {
                var tail = Path()
                tail.move(to:CGPoint(x:0,y:-2.5))
                tail.addCurve(to:CGPoint(x:w*0.34+flick(t),y:-h*0.48+flick(t)*2),control1:CGPoint(x:w*0.4,y:-1.5),control2:CGPoint(x:w*0.42,y:-4))
                p.line(tail,fur,1.45)
            } else {
                var smoke = Path()
                for j in 0...10 {
                    let u = Double(j)/10
                    let q = CGPoint(x:u*2+sin(6*u-t*1.8)*1.25,y:-h*(0.58+0.36*u))
                    if j == 0 { smoke.move(to:q) } else { smoke.addLine(to:q) }
                }
                p.line(smoke,0xfff9de,1.5)
            }
            return
        }
        let halo = CGRect(x:-w*0.85,y:-h-1,width:w*1.7,height:h+1)
        p.fill(Path(halo),with:.radialGradient(Gradient(colors:[ink(0xffca91),ink(0xffb77c).opacity(0.92),.clear]),center:CGPoint(x:0,y:-h*0.49),startRadius:1,endRadius:h*0.61))
        if cat {
            let s = min(h/13,w/11)
            var k = p
            k.scaleBy(x:s,y:s)
            k.fill(Path(ellipseIn:CGRect(x:-3.4,y:-8,width:6,height:7)),with:.color(ink(fur)))
            var head = Path()
            head.move(to:CGPoint(x:-4,y:-12.5))
            for (x,y) in [(-1,-10),(1.8,-12.5),(1.8,-7),(-1,-5),(-4,-7)] {
                head.addLine(to:CGPoint(x:x,y:y))
            }
            k.fill(head,with:.color(ink(fur)))
        } else {
            p.box(CGRect(x:-4,y:-h*0.54,width:8,height:h*0.54),0x78312b)
            p.box(CGRect(x:-4,y:-h*0.54,width:5,height:h*0.54),0xffe3ae)
            p.box(CGRect(x:-5.5,y:-h*0.56,width:11,height:3),0x7e3024,0.5)
        }
        let half = min(w/2+7,r.midX-1,bounds.width-r.midX-1)
        let ledge = CGRect(x:-half,y:-2,width:half*2,height:3.5)
        p.roof(ledge,rows:1,bright:true)
        p.fill(Path(CGRect(x:-half,y:-2,width:half*2,height:6)),with:.linearGradient(Gradient(colors:[ink(0x461929).opacity(0.7),.clear,ink(0x461929).opacity(0.7)]),startPoint:CGPoint(x:-half,y:0),endPoint:CGPoint(x:half,y:0)))
    }

    // Short and long faces share the same foreground street, with offset roof ridges.
    static func buildings(_ r:CGRect,_ i:Int) -> [CGRect] {
        let count = max(1,Int((r.width/64).rounded()))
        let width = r.width/CGFloat(count)
        return (0..<count).map { j in
            let h = min(r.height*0.8,[29.0,41,26,36,46][(i*3+j)%5])
            return CGRect(x:r.minX+width*CGFloat(j),y:r.maxY-h,width:width+(j+1 < count ? 6:0),height:h)
        }
    }
    static func window(_ b:CGRect,_ n:Int) -> CGRect {
        let h = min(b.height*0.31,[10.0,13,9,12][n%4])
        let w = min(h*0.78,b.width*0.35)
        return CGRect(x:b.midX-w/2,y:b.maxY-h-2,width:w,height:h)
    }
    func facade(_ g:inout GraphicsContext,_ b:CGRect,_ n:Int) {
        let x = b.minX, y = b.minY, w = b.width
        let rise = b.height*0.57
        let ridge = w * [0.28,0.58,0.38,0.7][n%4]
        let span = n%3 == 0 ? 0.02*w:0.22*w
        func peak(_ u:CGFloat) -> CGFloat {
            if u < ridge-span { return y+rise*(1-u/(ridge-span)) }
            if u > ridge+span { return y+rise*(u-ridge-span)/(w-ridge-span) }
            return y
        }
        g.box(CGRect(x:x,y:y+rise,width:w,height:b.height-rise),[0xd17345,0xe8844b,0xbc5c3d,0xcf6843][n%4])
        var roof = Path()
        roof.move(to:CGPoint(x:x,y:y+rise))
        roof.addLine(to:CGPoint(x:x+ridge-span,y:y))
        roof.addLine(to:CGPoint(x:x+ridge+span,y:y))
        roof.addLine(to:CGPoint(x:b.maxX,y:y+rise))
        roof.addLine(to:CGPoint(x:b.maxX,y:y+rise+2))
        roof.addLine(to:CGPoint(x:x,y:y+rise+2))
        var layer = g
        layer.clip(to:roof)
        layer.roof(CGRect(x:x,y:y,width:w,height:rise),rows:2,bright:true)
        var trim = Path()
        for u in [CGFloat(0),ridge-span,ridge+span,w] {
            let pt = CGPoint(x:x+u,y:peak(u))
            if u == 0 { trim.move(to:pt) } else { trim.addLine(to:pt) }
        }
        g.line(trim,0x562127,4)
        g.line(trim,0xffaf67,1.7)
        let pane = Street.window(b,n)
        g.box(pane.insetBy(dx:-1,dy:-1),0x49202a,2)
        g.box(pane,0x271927,2)
        let leaf = pane.width*0.56
        for left in [true,false] {
            let a = left ? pane.minX-leaf-1:pane.maxX+1
            g.box(CGRect(x:a,y:pane.minY,width:leaf,height:pane.height),0x462327,0.8)
            for dy in [CGFloat(2),pane.height-3] {
                g.box(CGRect(x:a,y:pane.minY+dy,width:leaf,height:1),0x995339)
            }
        }
        g.box(CGRect(x:pane.minX-2,y:pane.maxY,width:pane.width+4,height:1.6),0xa75939,0.6)
    }
    func block(_ r:CGRect) -> CGRect {
        let dx:CGFloat = c.edge == .bottom ? 5:4
        let end = c.edge == .bottom ? min(bounds.height,r.maxY+5):r.maxY+2
        return CGRect(x:r.minX-dx,y:r.minY,width:r.width+2*dx,height:end-r.minY)
    }
    func street(_ g:inout GraphicsContext,_ r:CGRect,_ i:Int) {
        if c.tiles.count == 1 {
            let rim = block(r)
            let crest = max(0,r.minY-4)
            let base = min(bounds.maxY,r.maxY+4)
            g.roof(CGRect(x:rim.minX,y:crest,width:rim.width,height:4),rows:1,bright:true)
            g.roof(CGRect(x:rim.minX,y:base-7,width:rim.width,height:4),rows:1,bright:true)
            g.wash(CGRect(x:rim.minX,y:crest+6,width:rim.width,height:base-13),0x833824,0x59241d)
            return
        }
        let area = block(r)
        var face = g
        face.clip(to:Path(area.insetBy(dx:0,dy:-3)))
        let y = r.minY - [3.0,0,2,1][i%4]
        let surface = CGRect(x:area.minX,y:y,width:area.width,height:area.maxY-y)
        let slope = min(9,r.height*0.17)
        let peak = area.minX+area.width*[0.32,0.54,0.61,0.41][i%4]
        var roof = Path()
        roof.move(to:CGPoint(x:area.minX,y:y+slope))
        roof.addLine(to:CGPoint(x:peak-area.width*0.18,y:y))
        roof.addLine(to:CGPoint(x:peak+area.width*0.18,y:y))
        roof.addLine(to:CGPoint(x:area.maxX,y:y+slope))
        roof.addLine(to:CGPoint(x:area.maxX,y:area.maxY))
        roof.addLine(to:CGPoint(x:area.minX,y:area.maxY))
        face.clip(to:roof)
        face.roof(surface,rows:max(3,Int(surface.height/9)),bright:true)
        for (j,b) in Street.buildings(area,i).enumerated() {
            facade(&face,b,i+j)
        }
        let shade = Gradient(stops:[
            .init(color:.clear,location:0),
            .init(color:ink(0x35121b).opacity(0.74),location:0.23),
            .init(color:ink(0x35121b).opacity(0.73),location:0.61),
            .init(color:.clear,location:0.91)
        ])
        face.fill(Path(surface),with:.linearGradient(shade,startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:area.maxY)))
    }
    func house(_ g:inout GraphicsContext,_ r:CGRect,_ down:Bool) {
        let frame = r
        g.wash(frame,0x793219,0x924523)
        let leaf = min(6,r.width*0.15)
        let glass = frame
        for x in [r.minX,r.maxX-leaf] {
            let y = r.minY+r.height*0.17
            g.box(CGRect(x:x,y:y,width:leaf,height:r.height*0.71),0x55221d,1)
            for f in [0.25,0.7] {
                g.box(CGRect(x:x,y:r.minY+r.height*f,width:leaf,height:2),0xd78244)
            }
        }
        do {
            let arch = CGRect(x:r.minX+leaf,y:glass.minY+1,width:r.width-2*leaf,height:glass.height-2)
            var p = Path()
            p.move(to:CGPoint(x:arch.minX,y:arch.maxY))
            p.addLine(to:CGPoint(x:arch.minX,y:arch.minY+10))
            p.addQuadCurve(to:CGPoint(x:arch.maxX,y:arch.minY+10),control:CGPoint(x:arch.midX,y:arch.minY-8))
            p.addLine(to:CGPoint(x:arch.maxX,y:arch.maxY))
            g.line(p,0xff922d,5,0.35)
            g.line(p,0xffcf68,1.6,0.85)
            g.line(Path(roundedRect:frame,cornerRadius:4),down ? 0xffffff:0xffe69b,2)
        }
        g.box(CGRect(x:r.minX-1,y:frame.maxY-1,width:r.width+2,height:2.6),0xffcd66,1)
    }
    func motion(_ g:inout GraphicsContext,_ t:Double) {
        for (i,site) in cottages.enumerated() {
            g.box(pane(site),0xffef83,2,lamp(t,i+1))
        }
        for (i,r) in perches.enumerated() {
            perch(&g,r,i == perches.count/2,t)
        }
        for (i,r) in c.tiles.prefix(5).enumerated() where c.tiles.count > 1 && c.hoveredIndex != i && c.pressedIndex != i {
            let b = Street.buildings(block(r),i)[0]
            g.box(Street.window(b,i),0xffb043,2,lamp(t,i)*0.59)
        }
        for (i,r) in props.enumerated() {
            var p = g
            p.translateBy(x:r.minX,y:r.minY)
            let s = r.width/16
            p.scaleBy(x:s,y:s)
            var path = Path()
            if i > 0 && !perches.isEmpty { continue }
            if i == 0 {
                for j in 0...12 {
                    let u = Double(j)/12
                    let q = CGPoint(x:8+u*3+sin(7*u-t*1.7)*1.65,y:7-u*6)
                    if j == 0 { path.move(to:q) } else { path.addLine(to:q) }
                }
                p.line(path,0xfff8de,1.6,0.92)
            } else {
                path.move(to:CGPoint(x:9,y:16))
                path.addCurve(to:CGPoint(x:13+flick(t)*2,y:10+flick(t)*5),control1:CGPoint(x:14,y:18),control2:CGPoint(x:15,y:14))
                p.line(path,0x321e2d,1.85)
            }
        }
    }
}
