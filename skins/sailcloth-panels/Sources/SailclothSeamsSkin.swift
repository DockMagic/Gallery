import DockMagicKit
import SwiftUI

private func dye(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
private let ink = dye(0x102848)

struct SailclothSeamsSkin: DockSkin {
    let id = "sailcloth-seams"
    let name = "Sailcloth Seams"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: ink.opacity(0.06),
                   text: ink, secondaryText: dye(0x294261), separator: ink.opacity(0.6))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    func background(_ c: SkinContext) -> some View { Sail(c: c) }
}

struct Cut {
    let size: CGSize
    var scale: CGFloat { min(1.5, max(0.65, min(size.width,size.height)/40)) }
    var radius: CGFloat { 2.95 * scale }
    var inset: CGFloat { 3.45 * scale }
    func bow(_ wind: CGFloat) -> CGFloat { (1.25 - max(0,wind)*1.18) * scale }
}

private struct Sail: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let width = side ? c.size.width : c.size.height
        let count = max(1,Int((length/(width*4.4)).rounded()))
        let last = length - width * (side ? 0.84 : 0.6)
        let spacing = length / CGFloat(count)
        let seams = (0..<count).map { last - CGFloat($0)*spacing }
        ZStack(alignment: .topLeading) {
            Canvas { g, s in
                let side = c.edge != .bottom
                let length = side ? s.height : s.width
                let width = side ? s.width : s.height
                if side {
                    g.translateBy(x: width, y: 0)
                    g.rotate(by: .degrees(90))
                }
                let r = CGRect(x:0,y:0,width:length,height:width)
                g.fill(Path(r), with: .color(dye(0xe6d3aa)))
                weave(g,r,0.14)
                for x in seams {
                    var panel = g
                    panel.translateBy(x:x,y:width/2)
                    panel.rotate(by:.degrees(-33))
                    seam(panel,width)
                }
                let hem = min(8,width*0.095)
                rope(g,length,hem)
                g.translateBy(x:0,y:width)
                g.scaleBy(x:1,y:-1)
                rope(g,length,hem)
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                let wind: CGFloat = c.pressedIndex == i ? -1 : c.hoveredIndex == i ? 1 : 0
                Patch(wind: wind, rect:r, side:side, width:width, seams:seams)
                    .frame(width:r.width,height:r.height)
                    .position(x:r.midX,y:r.midY)
                    .animation(reduced || !c.dockVisible ? nil : .easeInOut(duration:wind < 0 ? 0.12 : wind > 0 ? 0.65 : 1.15), value:wind)
            }
        }
        .id(c.dockVisible && !reduced)
    }
}

private func wash(_ r: CGRect, _ colors: [Color]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY))
}

private func weave(_ g: GraphicsContext,_ r: CGRect,_ strength: Double) {
    var threads = Path()
    for x in stride(from:r.minX, to:r.maxX, by:1.5) {
        threads.move(to:CGPoint(x:x,y:r.minY))
        threads.addLine(to:CGPoint(x:x,y:r.maxY))
    }
    for y in stride(from:r.minY,to:r.maxY,by:2) {
        threads.move(to:CGPoint(x:r.minX,y:y))
        threads.addLine(to:CGPoint(x:r.maxX,y:y))
    }
    g.stroke(threads,with:.color(dye(0x67451e).opacity(strength)),lineWidth:0.5)
    g.stroke(threads.offsetBy(dx:0.6,dy:0.6),with:.color(.white.opacity(strength*1.6)),lineWidth:0.5)
}

private func seam(_ g: GraphicsContext,_ w: CGFloat) {
    var line = Path()
    line.move(to:CGPoint(x:-w*1.4,y:0))
    line.addLine(to:CGPoint(x:w*1.4,y:0))
    g.stroke(line.offsetBy(dx:0,dy:1),with:.color(.brown.opacity(0.4)),lineWidth:10)
    g.stroke(line,with:.color(dye(0xf9eccb)),lineWidth:9)
    var zig = Path()
    var y: CGFloat = 3
    zig.move(to:CGPoint(x:-w*1.4,y:y))
    for x in stride(from:-w*1.4+3,to:w*1.4,by:3) {
        y = -y
        zig.addLine(to:CGPoint(x:x,y:y))
    }
    g.stroke(zig,with:.color(ink.opacity(0.68)),style:StrokeStyle(lineWidth:1,lineJoin:.round))
}

private func rope(_ g: GraphicsContext,_ length: CGFloat,_ h: CGFloat) {
    let r = CGRect(x:0,y:0,width:length,height:h)
    g.fill(Path(r),with:wash(r,[0x87602f,0xfff7d7,0xe7c589,0x785025].map(dye)))
    var twist = Path()
    for x in stride(from:-h,to:length+h,by:h*0.91) {
        twist.move(to:CGPoint(x:x,y:0))
        twist.addCurve(to:CGPoint(x:x+h*0.7,y:h),control1:CGPoint(x:x+h*0.52,y:h*0.2),control2:CGPoint(x:x+h*0.28,y:h*0.8))
    }
    g.stroke(twist.offsetBy(dx:1,dy:0),with:.color(.white.opacity(0.66)),lineWidth:h*0.23)
    g.stroke(twist,with:.color(dye(0x765023).opacity(0.8)),lineWidth:h*0.21)
}

private struct Patch: View, Animatable {
    var wind: CGFloat
    let rect: CGRect
    let side: Bool
    let width: CGFloat
    let seams: [CGFloat]
    var animatableData: CGFloat {
        get { wind }
        set { wind = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let cut = Cut(size:s)
            let k = cut.scale
            let r = CGRect(origin:.zero,size:s)
            let full = max(0,wind)
            let press = max(0,-wind)
            let base = Path(roundedRect:r,cornerRadius:cut.inset)
            g.fill(base.offsetBy(dx:0,dy:1),with:.color(dye(0x674321).opacity(0.72)))
            g.fill(base,with:wash(r,[0xfff7d9,0xc1a675,0x997242].map(dye)))
            // Keep the four corners fixed while the canvas lifts between them.
            let t = cut.inset
            let w = s.width, h = s.height
            let lift = (1.35 - 2.25*full + press)*k
            var face = Path()
            face.move(to:CGPoint(x:t,y:0.8))
            face.addQuadCurve(to:CGPoint(x:w-t,y:0.8),control:CGPoint(x:w/2,y:0.8+lift))
            face.addQuadCurve(to:CGPoint(x:w-0.5,y:t),control:CGPoint(x:w-0.5,y:0.8))
            face.addQuadCurve(to:CGPoint(x:w-0.5,y:h-t),control:CGPoint(x:w-0.5-lift,y:h/2))
            face.addQuadCurve(to:CGPoint(x:w-t,y:h-0.8),control:CGPoint(x:w-0.5,y:h-0.8))
            face.addQuadCurve(to:CGPoint(x:t,y:h-0.8),control:CGPoint(x:w/2,y:h-0.8-lift))
            face.addQuadCurve(to:CGPoint(x:0.5,y:h-t),control:CGPoint(x:0.5,y:h-0.8))
            face.addQuadCurve(to:CGPoint(x:0.5,y:t),control:CGPoint(x:0.5+lift,y:h/2))
            face.addQuadCurve(to:CGPoint(x:t,y:0.8),control:CGPoint(x:0.5,y:0.8))
            face.closeSubpath()
            g.fill(face,with:wash(r,[0xd6bd91,0xfff5d9,0xf8eed6,0xf4e6c6,0xc3a878].map(dye)))
            var cloth = g
            cloth.clip(to:face)
            cloth.translateBy(x:r.midX,y:r.midY)
            cloth.scaleBy(x:r.width/2,y:r.height/2)
            let light = Gradient(colors:[.white,.white.opacity(0.91),dye(0xfff9e7),dye(0xe3cea5),dye(0x987348)])
            cloth.opacity = full
            cloth.fill(Path(CGRect(x:-1,y:-1,width:2,height:2)),with:.radialGradient(light,center:CGPoint(x:-0.06,y:-0.18),startRadius:0.18,endRadius:1.4))
            cloth.opacity = press
            cloth.fill(Path(CGRect(x:-1,y:-1,width:2,height:2)),with:.radialGradient(Gradient(colors:[dye(0xd7bd91),dye(0xfff4d7)]),center:.zero,startRadius:0,endRadius:1.2))
            var fabric = g
            fabric.clip(to:face)
            weave(fabric,r,0.098)
            fabric.translateBy(x:-rect.minX,y:-rect.minY)
            if side {
                fabric.translateBy(x:width,y:0)
                fabric.rotate(by:.degrees(90))
            }
            fabric.opacity = 0.15 - full*0.08
            for x in seams where abs(x - (side ? rect.midY : rect.midX)) < width + max(s.width,s.height)/2 {
                var panel = fabric
                panel.translateBy(x:x,y:width/2)
                panel.rotate(by:.degrees(-33))
                seam(panel,width)
            }
            let d = cut.inset
            let corners = [CGPoint(x:d,y:d),CGPoint(x:s.width-d,y:d),CGPoint(x:s.width-d,y:s.height-d),CGPoint(x:d,y:s.height-d)]
            for i in corners.indices {
                let a = corners[i], b = corners[(i+1)%4]
                let mid = CGPoint(x:(a.x+b.x)/2,y:(a.y+b.y)/2)
                let v = 2*cut.bow(wind) - 3.1*k
                let control = CGPoint(x:mid.x+(i == 1 ? -v : i == 3 ? v : 0),y:mid.y+(i == 0 ? v : i == 2 ? -v : 0))
                var line = Path()
                line.move(to:a)
                line.addQuadCurve(to:b,control:control)
                let style = StrokeStyle(lineWidth:k*(1.05+0.28*full),lineCap:.round,dash:[k*(2.5+full),k*(2.3-full)])
                g.stroke(line.offsetBy(dx:0,dy:0.7),with:.color(.white),style:style)
                g.stroke(line,with:.color(ink),style:style)
            }
            for p in corners {
                var fold = g
                fold.clip(to:face)
                fold.translateBy(x:p.x,y:p.y)
                fold.scaleBy(x:p.x < r.midX ? k : -k,y:p.y < r.midY ? k : -k)
                var tab = Path()
                tab.move(to:CGPoint(x:-4,y:-4))
                tab.addLine(to:CGPoint(x:10,y:-4))
                tab.addLine(to:CGPoint(x:-4,y:10))
                tab.closeSubpath()
                fold.fill(tab,with:.color(dye(0xa46e23).opacity(0.26)))
                if full > 0 {
                    fold.opacity = full
                    var crease = Path()
                    crease.move(to:CGPoint(x:0,y:0))
                    crease.addLine(to:CGPoint(x:17,y:9))
                    crease.addLine(to:CGPoint(x:4,y:5))
                    crease.closeSubpath()
                    fold.fill(crease,with:.linearGradient(Gradient(colors:[dye(0x875316).opacity(0.55),.clear]),startPoint:.zero,endPoint:CGPoint(x:13,y:7)))
                }
                eyelet(g,p,cut.radius)
            }
        }
    }
}

private func eyelet(_ g: GraphicsContext,_ p: CGPoint,_ radius: CGFloat) {
    let r = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
    let ring = Path(ellipseIn:r)
    g.fill(ring.offsetBy(dx:0,dy:0.7),with:.color(.black.opacity(0.52)))
    g.fill(ring,with:wash(r,[0xad6816,0xffef91,0xd99721,0x865017,0xffd351].map(dye)))
    g.stroke(ring,with:.color(dye(0x77430d)),lineWidth:0.55)
    let hole = Path(ellipseIn:r.insetBy(dx:radius*0.52,dy:radius*0.52))
    g.fill(hole.offsetBy(dx:0,dy:0.5),with:.color(dye(0xffec96)))
    g.fill(hole,with:.color(dye(0x39271b)))
}
