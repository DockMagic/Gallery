import DockMagicKit
import SwiftUI

struct SteamerTrunkSkin: DockSkin {
    let id = "steamer-trunk"
    let name = "Steamer Trunk"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: ink(0xffdc87, 0.06), text: ink(0xfff6df),
                   secondaryText: ink(0xeadcbf), separator: ink(0xcda666))
    }
    func background(_ c: SkinContext) -> some View { Trunk(c: c) }
}

private func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255,
          blue: Double(rgb&255)/255, opacity: alpha)
}

private struct Trunk: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let depth = side ? c.size.width : c.size.height
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                if side {
                    g.translateBy(x: depth, y: 0)
                    g.rotate(by: .degrees(90))
                }
                casing(&g, side ? size.height : size.width, depth, side)
            }
            if c.dockVisible {
                ForEach(c.tiles.indices, id: \.self) { i in
                    let r = c.tiles[i]
                    let down = c.pressedIndex == i
                    let progress: CGFloat = down ? 0.53 : (c.hoveredIndex == i ? 1 : 0)
                    Lid(open: progress, press: down ? 1 : 0, side: side,
                        reverse: c.edge == .left, tile: r.size)
                        .frame(width:r.width+12,height:r.height+12)
                        .animation(reduce ? nil : .easeInOut(duration: down ? 0.16 : 0.56), value: progress)
                        .position(x:r.midX,y:r.midY)
                }
            }
        }
        .frame(width:c.size.width,height:c.size.height)
        .clipped()
    }
}

private let brass = [0x75411c,0xffdf85,0xd19943,0x985722,0xf1be5d,0x69401d]
private func wash(_ g: inout GraphicsContext, _ p: Path, _ colors: [Int], _ slope: CGFloat = 0) {
    let b = p.boundingRect
    g.fill(p,with:.linearGradient(Gradient(colors:colors.map { ink($0) }),
        startPoint:CGPoint(x:b.minX,y:b.minY),endPoint:CGPoint(x:b.minX+b.width*slope,y:b.maxY)))
}
private func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat = 0) -> Path {
    Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
}
private func stud(_ g: inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
    let p = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
    g.stroke(p,with:.color(ink(0x381905)),lineWidth:1.4)
    g.fill(p,with:.radialGradient(Gradient(colors:[ink(0xfff6ba),ink(0xe7aa49),ink(0x693714)]),
        center:CGPoint(x:x-r*0.32,y:y-r*0.48),startRadius:0,endRadius:r*1.38))
}

private func casing(_ g: inout GraphicsContext,_ length:CGFloat,_ h:CGFloat,_ side:Bool) {
    let body = box(0,0,length,h,12)
    g.clip(to:body)
    wash(&g,body,[0x081811,0x214637,0x102d24,0x07140e])
    let rail:CGFloat = side ? 5 : 6
    for y in [0,h-rail] {
        wash(&g,box(0,y,length,rail),[0xffdf98,0xd38646,0x985027,0xc97c3c,0x542709])
        var grain = Path()
        for i in 0..<Int(length/19)+1 {
            let x = CGFloat(i)*19
            let a = y+rail*CGFloat(2+(i*7)%6)/10
            grain.move(to:CGPoint(x:x,y:a))
            grain.addQuadCurve(to:CGPoint(x:x+49,y:a-0.4),control:CGPoint(x:x+17,y:a+1.6))
        }
        g.stroke(grain,with:.color(ink(0x481c08,0.58)),lineWidth:0.62)
    }
    for end in [false,true] {
        var m = g
        if end { m.translateBy(x:length,y:0); m.scaleBy(x:-1,y:1) }
        let w:CGFloat = side ? 9 : 8
        // Leave a canvas recess behind the pin.
        let pinEnd = side && !end
        let plate = box(-4,-1,pinEnd ? 5 : w+4,h+2,4)
        m.stroke(plate,with:.color(ink(0x291607)),lineWidth:2)
        wash(&m,plate,brass)
        for y in [0,h-13] {
            wash(&m,box(0,y,19,13,4),brass,0.48)
        }
        for y in (pinEnd ? [7,h-7] : [7,h/2,h-7]) {
            stud(&m,y == h/2 ? w/2 : 10,y,2.75)
        }
    }
    g.stroke(body,with:.color(ink(0x381d0c)),lineWidth:1.6)
}

func stages(_ value:CGFloat) -> (flip:CGFloat,lift:CGFloat) {
    (min(1,max(0,value/0.44)),min(1,max(0,(value-0.32)/0.68)))
}

private struct Lid: View, Animatable {
    var open: CGFloat
    var press: CGFloat
    let side: Bool
    let reverse: Bool
    let tile: CGSize
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(open,press) }
        set { open = newValue.first; press = newValue.second }
    }
    var body: some View {
        Canvas { g,size in
            g.translateBy(x:size.width/2,y:size.height/2)
            if side { g.rotate(by:.degrees(reverse ? -90 : 90)) }
            let w = (side ? tile.height+2 : tile.width+5)
            let h = (side ? tile.width-4 : tile.height-1)
            g.translateBy(x:-w/2,y:-h/2)
            paint(&g,w,h)
        }
    }
    func paint(_ g:inout GraphicsContext,_ w:CGFloat,_ h:CGFloat) {
        let (flip,lift) = stages(open)
        let gap = lift * min(h*0.085, side ? 4.5 : 4.8)
        let top = -lift*1.25 + press*0.7
        let bottom = h-gap+press*0.7
        let base = box(0,0,w,h,6)
        g.stroke(base,with:.color(ink(0x080703)),lineWidth:2)
        wash(&g,base,[0x351d10,0x0c150e])
        if gap > 0 {
            g.fill(box(0,h-1,w,6,2),with:.linearGradient(
                Gradient(colors:[ink(0xffc343,0.87*lift),ink(0xff880d,0.38*lift),.clear]),
                startPoint:CGPoint(x:0,y:h-1),endPoint:CGPoint(x:0,y:h+5)))
            var lining = g
            lining.clip(to:base)
            wash(&lining,box(0,h-gap-1,w,gap+1),[0xaf5014,0xffd341,0xffffc2,0xffbd37,0xa5470c])
            var diamonds = Path()
            for x in stride(from:CGFloat(0),to:w,by:7) {
                diamonds.move(to:CGPoint(x:x,y:h-gap/2))
                diamonds.addLine(to:CGPoint(x:x+3,y:h-gap))
                diamonds.addLine(to:CGPoint(x:x+6,y:h-gap/2))
                diamonds.addLine(to:CGPoint(x:x+3,y:h))
                diamonds.closeSubpath()
            }
            lining.stroke(diamonds,with:.color(ink(0x922e0a,0.51)),lineWidth:1)
        }
        let rect = CGRect(x:0,y:top,width:w,height:bottom-top)
        let lid = Path(roundedRect:rect,cornerRadius:6)
        wash(&g,lid,[0xd29354,0x864225,0x542713,0x723c20,0x391b0d])
        let trim:CGFloat = (side ? 3.6 : 3.2) - 0.9*lift
        let face = Path(roundedRect:rect.insetBy(dx:trim,dy:trim),cornerRadius:3)
        g.stroke(face,with:.color(ink(0x231306)),lineWidth:1.8)
        wash(&g,face,[0x102b21,0x23503d,0x194431,0x113628,0x0b261e])
        var fabric = g
        fabric.clip(to:face)
        var weave = Path()
        for x in stride(from:CGFloat(0),to:w,by:2) { weave.addRect(CGRect(x:x,y:0,width:0.8,height:h)) }
        for y in stride(from:CGFloat(0),to:h,by:2) { weave.addRect(CGRect(x:0,y:y,width:w,height:0.8)) }
        fabric.fill(weave,with:.color(ink(0xb5d590,0.046)))
        if lift > 0 {
            fabric.fill(face,with:.linearGradient(Gradient(colors:[.clear,ink(0xffba39,0.38*lift)]),
                startPoint:CGPoint(x:0,y:bottom-13),endPoint:CGPoint(x:0,y:bottom)))
        }
        let thread = Path(roundedRect:rect.insetBy(dx:trim/2,dy:trim/2),cornerRadius:5)
        g.stroke(thread,with:.color(ink(0xf6c68b,0.88)),style:StrokeStyle(lineWidth:0.85,lineCap:.round,dash:[2.5,2.4]))
        let cap = min(w*0.235,h*0.235,side ? 14 : 13)
        for right in [false,true] {
            for lower in [false,true] {
                var m = g
                m.translateBy(x:right ? w : 0,y:lower ? bottom : top)
                m.scaleBy(x:(right ? -1 : 1)*cap/12,y:(lower ? -1 : 1)*cap/12)
                var p = Path()
                p.move(to:CGPoint(x:0,y:12))
                p.addLine(to:CGPoint(x:0,y:6))
                p.addQuadCurve(to:CGPoint(x:6,y:0),control:.zero)
                p.addLine(to:CGPoint(x:12,y:0))
                p.addLine(to:CGPoint(x:12,y:3.5))
                p.addQuadCurve(to:CGPoint(x:3.5,y:12),control:CGPoint(x:5,y:5))
                p.closeSubpath()
                m.stroke(p,with:.color(ink(0x281407)),lineWidth:1.8)
                wash(&m,p,brass,0.55)
                stud(&m,4.2,4.2,1.65)
            }
        }
        if press>0 { g.fill(lid,with:.color(ink(0x000b05,press*0.26))) }
        let span = min(w*0.33,side ? 17 : 15)
        let hinge = h - 2 - 0.35*lift
        let angle = flip * CGFloat.pi
        let tip = hinge + 4.8*cos(angle)
        let flap = box((w-span)/2,min(hinge,tip)-0.8,span,abs(tip-hinge)+1.6,1.6)
        g.stroke(flap,with:.color(ink(0x221305)),lineWidth:2)
        wash(&g,flap,flip>0.5 ? [0xffffde,0xffda64,0xb5671b] : brass,0.25)
        g.fill(box(w/2-2,(hinge+tip)/2-0.8,4,1.6,0.7),with:.color(ink(0x381c09)))
        wash(&g,box(w/2-span*0.62,hinge-1.4,span*1.24,2.8,1),[0x67370d,0xffefa0,0xa36322,0x4b220a])
    }
}
