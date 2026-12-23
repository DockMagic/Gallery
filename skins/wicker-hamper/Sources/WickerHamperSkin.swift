import SwiftUI
import DockMagicKit

private func dye(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

struct WickerHamperSkin: DockSkin {
    let id = "wicker-hamper"
    let name = "Wicker Hamper"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: dye(0x291306), secondaryText: dye(0x57321c), separator: dye(0x673315))
    }
    func background(_ c: SkinContext) -> some View { Hamper(c: c) }
}

private struct Hamper: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let unit = max(0.78, min(2.6, (side ? c.size.width : c.size.height)/50))
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let box = CGRect(origin: .zero, size: size)
                let radius = min(16*unit, min(size.width,size.height)/2)
                let outline = Path(roundedRect: box, cornerRadius: radius)
                g.clip(to: outline)
                g.fill(outline, with: .color(dye(0x72370e)))
                weave(&g, size, unit)
                braid(&g, box, radius, 4.3*unit)
                for rect in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    g.fill(Path(ellipseIn: rect), with: .color(dye(0xffdf96).opacity(0.77)))
                }
                if let control = c.pressedControl ?? c.hoveredControl {
                    let r = control == .pin ? c.pinButton : control == .add ? c.addButton : c.settingsButton
                    if let r { g.fill(Path(ellipseIn:r), with: .color(.white.opacity(c.pressedControl == nil ? 0.32 : 0.65))) }
                }
            }
            ForEach(0..<2, id: \.self) { layer in
                let hardware = layer == 1
                ForEach(c.tiles.indices, id: \.self) { i in
                    let r = c.tiles[i]
                    let down = c.pressedIndex == i
                    let open = (c.isPreview || c.dockVisible) && (c.hoveredIndex == i || down)
                    Lid(amount: open ? (c.isPreview ? 0.88 : 1) : 0, down: down, unit: unit, side: side, hardware: hardware, tileSize:r.size)
                        .frame(width:r.width + (hardware ? 2*Fastening.padding*unit : 0), height:r.height + (hardware ? 2*Fastening.padding*unit : 0))
                        .position(x:r.midX, y:r.midY)
                        .zIndex(hardware ? (open ? 2 : 1) : 0)
                        .animation(reduce || !c.dockVisible || c.isPreview ? nil : .easeInOut(duration: 0.82), value: open)
                }
            }
        }
    }
}

private func weave(_ g: inout GraphicsContext, _ size: CGSize, _ u: CGFloat) {
    let side = size.height > size.width
    let length = max(size.height,size.width)
    let depth = min(size.height,size.width)
    var a = g
    if side {
        a.translateBy(x:depth,y:0)
        a.rotate(by:.degrees(90))
    }
    a.scaleBy(x:u,y:u)
    let pitch: CGFloat = 8.2
    let count = Int(length/u/pitch)+3
    func stake(_ i: Int) -> CGFloat {
        CGFloat(i)*pitch + 0.42*sin(CGFloat(i)*1.76)
    }
    // Each stake runs the full depth behind the alternating willow passes.
    for i in 0...count {
        let x = stake(i)
        let strip = Path(CGRect(x:x-2.6,y:0,width:5.2,height:depth/u))
        a.fill(strip,with:.linearGradient(Gradient(colors:[0x874314,0xf2b455,0xffdb88,0xc2782d,0x70330a].map(dye)),startPoint:CGPoint(x:x-2.6,y:0),endPoint:CGPoint(x:x+2.6,y:0)))
    }
    let shades = [0xf4b44e,0xffcd74,0xfac065,0xeaa044]
    let rows = Int(ceil(depth/u/11.6))+1
    for row in -rows...rows {
        let y = depth/u/2 + CGFloat(row)*5.8
        var reed = Path()
        for i in stride(from:-2+abs(row%2),through:count,by:2) {
            let l = stake(i)+2.5, r = stake(i+2)-2.5
            let rise = 1.4+0.45*sin(CGFloat(i+row*9))
            reed.move(to:CGPoint(x:l,y:y+0.6))
            reed.addQuadCurve(to:CGPoint(x:r,y:y+0.6),control:CGPoint(x:(l+r)/2,y:y-rise))
        }
        let gold = dye(shades[abs(row)%4])
        a.stroke(reed,with:.color(dye(0x602603).opacity(0.78)),lineWidth:6.2)
        a.stroke(reed,with:.linearGradient(Gradient(colors:[dye(0xffdd88),gold,dye(0xab591a)]),startPoint:CGPoint(x:0,y:y-2.4),endPoint:CGPoint(x:0,y:y+2.6)),lineWidth:5.35)
        var shine = a
        shine.translateBy(x:0,y:-1.55)
        shine.stroke(reed,with:.color(dye(0xffedb0).opacity(0.8)),lineWidth:0.85)
        // The reed disappears into the shadow of each exposed upright.
        for i in stride(from:-2+abs(row%2),through:count,by:2) {
            let x = stake(i)
            let shadow = dye(0x541e02).opacity(0.84)
            for sign: CGFloat in [-1,1] {
                let edge = x + sign*2.55
                let end = edge + sign*2.9
                a.fill(Path(CGRect(x:min(edge,end),y:y-2.6,width:2.9,height:5.7)),with:.linearGradient(Gradient(colors:[shadow,.clear]),startPoint:CGPoint(x:edge,y:y),endPoint:CGPoint(x:end,y:y)))
            }
        }
    }
}

// Walk the rounded centreline by arc length so the plait turns continuously.
struct Rim {
    let w,h,r: CGFloat
    var length: CGFloat { 2*(w+h-4*r) + 2 * .pi*r }
    func point(_ distance: CGFloat) -> CGPoint {
        var d = distance.truncatingRemainder(dividingBy:length)
        if d < 0 { d += length }
        let arc = CGFloat.pi*r/2
        for k in 0..<4 {
            let run = (k%2 == 0 ? w : h)-2*r
            let x = (k == 0 || k == 3) ? r : w-r
            let y = k < 2 ? r : h-r
            let angle = CGFloat(k) * .pi/2
            if d <= run {
                return CGPoint(x:x+cos(angle)*d+sin(angle)*r,y:y+sin(angle)*d-cos(angle)*r)
            }
            d -= run
            if d <= arc {
                let t = angle + d/r
                return CGPoint(x:x+cos(angle)*run+sin(t)*r,y:y+sin(angle)*run-cos(t)*r)
            }
            d -= arc
        }
        return CGPoint(x:r,y:0)
    }
}

private func braid(_ g: inout GraphicsContext, _ box: CGRect, _ radius: CGFloat, _ thickness: CGFloat) {
    let b = box.insetBy(dx:thickness/2,dy:thickness/2)
    let rim = Rim(w:b.width,h:b.height,r:min(max(0.5,radius-thickness/2),min(b.width,b.height)/2))
    g.stroke(Path(roundedRect:b,cornerRadius:rim.r),with:.color(dye(0x73340c)),lineWidth:thickness)
    let count = max(4,Int((rim.length/(thickness*0.95)).rounded()))
    let step = rim.length/CGFloat(count)
    for i in 0..<count {
        let d = CGFloat(i)*step
        let p = rim.point(d), q = rim.point(d+step*0.48), s = rim.point(d-step*0.48)
        var a = g
        a.translateBy(x:b.minX+p.x,y:b.minY+p.y)
        a.rotate(by:.radians(atan2(q.y-s.y,q.x-s.x)))
        a.scaleBy(x:step,y:thickness)
        for sign: CGFloat in [-1,1] {
            var leaf = Path()
            leaf.move(to:CGPoint(x:-0.66,y:0.46*sign))
            leaf.addQuadCurve(to:CGPoint(x:0.15,y:0.46*sign),control:CGPoint(x:-0.2,y:0.6*sign))
            leaf.addLine(to:CGPoint(x:0.68,y:-0.025*sign))
            leaf.addQuadCurve(to:CGPoint(x:-0.66,y:0.46*sign),control:CGPoint(x:-0.23,y:-0.04*sign))
            let light = i%3 == 0 ? 0xffd176 : 0xffe29c
            a.fill(leaf,with:.linearGradient(Gradient(colors:[dye(0x9a4914),dye(0xe69939),dye(light),dye(0xc07824)]),startPoint:CGPoint(x:0,y:0),endPoint:CGPoint(x:0.16,y:0.56*sign)))
        }
    }
}

struct Opening {
    let t: CGFloat
    var release: CGFloat { min(1,t*4) }
    var fall: CGFloat { min(1,max(0,(t-0.25)/0.30)) }
    var lift: CGFloat { min(1,max(0,(t-0.55)/0.45)) }
}

private struct Lid: View, Animatable {
    var amount: CGFloat
    let down: Bool
    let unit: CGFloat
    let side: Bool
    let hardware: Bool
    let tileSize: CGSize
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        Canvas { g, size in
            let phase = Opening(t:amount)
            let span = side ? tileSize.height : tileSize.width
            let depth = side ? tileSize.width : tileSize.height
            guard span > 0, depth > 0 else { return }
            let u = min(unit,depth/39,span/35)
            let small = span < depth*1.3
            let inset = (small ? (side ? 3.8 : 1.5) : 5.3)*u
            let end = (side ? (small ? 2.15 : 3.8) : (small ? 1.1 : 0.4))*u
            let base = CGRect(x:end,y:inset,width:span-2*end,height:depth-2*inset)
            // The straight rails stop 9 pt short of each end. The curved
            // face continues under the fixed labels in the middle of the end.
            let radius = small || side ? 8*u : 9*u-end
            g.translateBy(x:size.width/2,y:size.height/2)
            if side { g.rotate(by:.degrees(90)) }
            g.translateBy(x:-span/2,y:-depth/2)
            let gap = phase.lift*(down ? 3.6 : (small && !side ? 5.2 : 6.4))*u
            let top = base.minY - (small ? 1.4 : 2.6)*u*phase.lift + (down ? 1.6*u : 0)
            let bottom = base.maxY - gap*(small ? 0.12 : 0.23)
            let board = CGRect(x:end,y:top,width:base.width,height:bottom-top)
            if !hardware {
                let bed = CGRect(x:end,y:base.minY,width:base.width,height:bottom+gap-base.minY)
                let foot = Path(roundedRect:bed.offsetBy(dx:0,dy:1.5*u),cornerRadius:radius)
                g.fill(foot,with:.color(dye(0x572607)))
                if gap > 0 {
                    var cloth = g
                    cloth.clip(to:Path(roundedRect:bed,cornerRadius:radius))
                    let cell = (small && !side ? 2.7 : 3.3)*u
                    for i in 0...Int(span/cell) {
                        for j in 0...1 {
                            let red = [0xfff6dc,0xf17366,0xb60915][i%2+j]
                            cloth.fill(Path(CGRect(x:CGFloat(i)*cell,y:bottom-0.1+CGFloat(j)*cell,width:cell+0.2,height:cell+0.2)),with:.color(dye(red)))
                        }
                    }
                }
                let lid = Path(roundedRect:board,cornerRadius:radius)
                let cream = down ? 0xffdc9c : 0xfff5da
                g.fill(lid,with:.linearGradient(Gradient(colors:[dye(0xe0a658),dye(cream),dye(cream),dye(cream),dye(0xf1cb88)]),startPoint:CGPoint(x:0,y:top),endPoint:CGPoint(x:0,y:bottom)))
                braid(&g,board,radius,(small ? 2.7 : (side ? 3.4 : 2.5))*u)
            } else {
                for far in [false,true] {
                    let fit = Fastening(span:span,depth:depth,unit:u,mid:board.midY,side:side,far:far,phase:phase)
                    var strap = g
                    strap.translateBy(x:fit.origin.x,y:fit.origin.y)
                    strap.scaleBy(x:far ? -u : u,y:u)
                    buckle(&strap,fit)
                }
            }
        }
    }
}

// Local x points into the board at either short end, y follows the rim.
struct Fastening {
    static let padding: CGFloat = 8
    let span,depth,unit,mid: CGFloat
    let side,far: Bool
    let phase: Opening
    var compact: Bool { span < depth*1.3 }
    var origin: CGPoint { CGPoint(x:far ? span : 0,y:mid) }
    var centre: CGFloat { side ? (compact ? 1.35 : 4.5) : (compact ? 0.75 : -1) }
    var width: CGFloat { side ? (compact ? 4.6 : 7) : (compact ? 5 : 4) }
    var height: CGFloat { compact ? 8.2 : 10.6 }
    var ring: CGRect { CGRect(x:centre-width/2,y:-height/2,width:width,height:height) }
    var bandHeight: CGFloat { height+(side ? 1.8 : (compact ? 3 : 6.2)) }
    var bandStart: CGFloat { side ? -0.6 : -2.65 }
    var bandEnd: CGFloat { ring.maxX+0.15 }
    var keeper: CGFloat { side ? 1 : -1.4 }
    var bend: CGPoint { CGPoint(x:keeper-0.95*phase.fall,y:tip.y*0.45) }
    var tailWidth: CGFloat { (compact ? 3.8 : 4.7)*phase.fall }
    var screenCentre: CGPoint {
        let x = origin.x + (far ? -1 : 1)*centre*unit
        return side ? CGPoint(x:depth-origin.y,y:x) : CGPoint(x:x,y:origin.y)
    }
    var tip: CGPoint {
        let f = phase.fall
        let drop: CGFloat = compact ? 14 : 17
        let loose: CGFloat = side ? (far ? -2.8 : (compact ? 1.3 : 1.9)) : -3.35
        return CGPoint(x:ring.maxX-0.4+(loose-ring.maxX+0.4)*f,y:drop*f)
    }
    var hinge: CGPoint { CGPoint(x:ring.maxX-1,y:0) }
    var tongue: CGPoint {
        CGPoint(x:ring.minX+1+phase.release*(width/2-1.8),y:-(height/2+7.5)*phase.release)
    }
}

private func buckle(_ g: inout GraphicsContext, _ fit: Fastening) {
    let brass = GraphicsContext.Shading.linearGradient(Gradient(colors:[0xffffcf,0xffbd32,0xfff089,0xdf8507].map(dye)),startPoint:CGPoint(x:-1,y:-5),endPoint:CGPoint(x:2,y:5))
    let dark = GraphicsContext.Shading.color(dye(0x351004))
    let leather = GraphicsContext.Shading.linearGradient(Gradient(colors:[0x361105,0x79250b,0x421202].map(dye)),startPoint:CGPoint(x:0,y:-4),endPoint:CGPoint(x:0,y:4))
    let start = fit.bandStart
    let h = fit.bandHeight
    let band = Path(roundedRect:CGRect(x:start,y:-h/2,width:fit.bandEnd-start,height:h),cornerRadius:1.3)
    g.fill(band,with:leather)
    g.stroke(band,with:dark,lineWidth:0.5)
    let f = fit.phase.fall
    if f > 0 {
        var tail = Path()
        tail.move(to:CGPoint(x:fit.keeper,y:0))
        tail.addQuadCurve(to:fit.tip,control:fit.bend)
        let style = StrokeStyle(lineWidth:fit.tailWidth,lineCap:.round)
        g.stroke(tail,with:dark,style:StrokeStyle(lineWidth:style.lineWidth+0.7,lineCap:.round))
        g.stroke(tail,with:.linearGradient(Gradient(colors:[0x2d0903,0xb74516,0x601602].map(dye)),startPoint:.zero,endPoint:fit.tip),style:style)
        if f > 0.55 {
            var stitch = g
            stitch.translateBy(x:fit.tailWidth*0.28,y:0)
            stitch.stroke(tail,with:.color(dye(0xffcc8a)),style:StrokeStyle(lineWidth:0.6,dash:[1.4,1.5]))
            g.fill(Path(ellipseIn:CGRect(x:fit.tip.x-0.8,y:fit.tip.y-1.5,width:1.6,height:1.6)),with:dark)
        }
    }
    for y in [-h/2+1,h/2-1] {
        var seam = Path()
        seam.move(to:CGPoint(x:start+0.3,y:y))
        seam.addLine(to:CGPoint(x:fit.ring.maxX-0.6,y:y))
        g.stroke(seam,with:.color(dye(0xffcd89)),style:StrokeStyle(lineWidth:0.65,dash:[1.2,1]))
    }
    if f > 0 {
        // An empty, dark aperture makes the raised tongue visible against the willow.
        g.fill(Path(roundedRect:fit.ring,cornerRadius:1.2),with:.color(dye(0x260e04).opacity(f)))
    }
    let loop = Path(roundedRect:fit.ring.insetBy(dx:0.95,dy:1),cornerRadius:1)
    g.stroke(loop,with:dark,lineWidth:2)
    g.stroke(loop,with:brass,lineWidth:1.3)
    var tongue = Path()
    tongue.move(to:fit.hinge)
    tongue.addLine(to:fit.tongue)
    g.stroke(tongue,with:dark,style:StrokeStyle(lineWidth:2,lineCap:.round))
    g.stroke(tongue,with:.color(dye(0xfff48c)),style:StrokeStyle(lineWidth:1.45,lineCap:.round))
}
