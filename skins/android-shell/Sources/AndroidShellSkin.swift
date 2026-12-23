import DockMagicKit
import SwiftUI

struct AndroidShellSkin: DockSkin {
    let id = "android-shell"
    let name = "Android Shell"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: aqua.opacity(0.09),
                   text: tone(0x202932), secondaryText: tone(0x414e59), separator: tone(0x627580))
    }
    func background(_ c: SkinContext) -> some View { Shell(c: c) }
}

private func tone(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
private let aqua = tone(0x00eaff)

// Work in axial coordinates so the sweep follows the long dimension.
private func panel(_ r: CGRect, _ side: Bool, _ radius: CGFloat, _ lean: CGFloat) -> Path {
    let w = side ? r.height : r.width
    let h = side ? r.width : r.height
    let a = min(w*0.62, radius*(1+lean)), b = min(w*0.62, radius*(1-lean))
    let d = min(h*0.48,radius)
    func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
        CGPoint(x:r.minX+(side ? y:x),y:r.minY+(side ? x:y))
    }
    var p = Path()
    p.move(to:pt(a,0))
    p.addLine(to:pt(w-b,0))
    p.addCurve(to:pt(w,d),control1:pt(w-b*0.22,0),control2:pt(w,d*0.28))
    p.addLine(to:pt(w,h-d))
    p.addCurve(to:pt(w-a,h),control1:pt(w,h-d*0.32),control2:pt(w-a*0.38,h))
    p.addLine(to:pt(b,h))
    p.addCurve(to:pt(0,h-d),control1:pt(b*0.22,h),control2:pt(0,h-d*0.28))
    p.addLine(to:pt(0,d))
    p.addCurve(to:pt(a,0),control1:pt(0,d*0.32),control2:pt(a*0.38,0))
    p.closeSubpath()
    return p
}

func breath(_ t: Double) -> Double {
    t.truncatingRemainder(dividingBy: 18)/7
}

struct BodyLines {
    let length: CGFloat
    let span: CGFloat
    let side: Bool
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x:side ? y:x, y:side ? x:y)
    }
    var outline: Path {
        let run = min(39,length*0.46)
        let depth = span * (side ? 0.20:0.195)
        var path = Path()
        path.move(to:pt(run,0))
        for reverse in [false,true] {
            func end(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                pt(reverse ? x:length-x, reverse ? span-y:y)
            }
            path.addLine(to:end(run,0))
            let nose = run * 0.16
            path.addCurve(to:end(nose,depth),control1:end(run*0.56,0),control2:end(run*0.38,depth*0.8))
            path.addCurve(to:end(0,span*0.38),control1:end(nose*0.26,depth*1.12),control2:end(0,span*0.29))
            path.addLine(to:end(0,span*0.62))
            path.addCurve(to:end(nose,span-depth),control1:end(0,span*0.71),control2:end(nose*0.26,span-depth*1.12))
            path.addCurve(to:end(run,span),control1:end(run*0.38,span-depth*0.8),control2:end(run*0.56,span))
        }
        path.closeSubpath()
        return path
    }

    func seam(_ frames: [CGRect]) -> Path {
        let rail = side ? 2.8:3.5
        var path = Path()
        path.move(to:pt(0,span*0.55))
        let entry = min(length*0.2,side ? 39:52)
        path.addCurve(to:pt(entry,rail),control1:pt(entry*0.53,span*0.54),control2:pt(entry*0.24,rail))
        var near = true
        var last = entry
        for i in frames.indices.dropFirst() where i >= 3 && i % 2 == 1 {
            let before = frames[i-1], after = frames[i]
            let x = side ? (before.maxY+after.minY)/2:(before.maxX+after.minX)/2
            let reach = min(span*0.54,(x-last)*0.8,(length-x)*0.46)
            guard reach > 8 else { continue }
            let y = near ? rail:span-rail
            path.addCurve(to:pt(x-reach,y),control1:pt(last+6,y),
                          control2:pt(x-reach-5,near ? -0.5:span+0.5))
            path.addCurve(to:pt(x+reach,span-y),control1:pt(x+reach*0.62,y),
                          control2:pt(x-reach*0.62,span-y))
            near.toggle()
            last = x+reach
        }
        let y = near ? rail:span-rail
        let tail = min(length-last,side ? 43:85)
        path.addCurve(to:pt(length-tail,y),control1:pt(last+5,y),
                      control2:pt(length-tail-8,near ? -0.5:span+0.5))
        path.addCurve(to:pt(length,span*0.53),control1:pt(length-tail*0.44,y),
                      control2:pt(length-tail*0.74,span*0.59))
        return path
    }
}

func plateBase(_ s: CGSize, side: Bool) -> CGRect {
    let axial: CGFloat = !side && s.width > 1.6*s.height ? 1.15:2.35
    return CGRect(origin:.zero,size:s).insetBy(dx:side ? 2.8:axial,dy:side ? axial:2.7)
}

private struct Shell: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var span: CGFloat { side ? c.size.width:c.size.height }
    var body: some View {
        let lines = BodyLines(length:side ? c.size.height:c.size.width,span:span,side:side)
        let outline = lines.outline
        let seam = lines.seam(c.tiles)
        ZStack {
            Canvas { g,s in
                let end = CGPoint(x:side ? span:0,y:side ? 0:span)
                g.fill(outline,with:.linearGradient(Gradient(colors:[
                    tone(0x92a3ac),.white,tone(0xe8eff2),tone(0xeff4f7),.white,
                    tone(0xd7dfe4),tone(0xb0c0c9),tone(0xe1e8ec),tone(0x85959e)
                ]),startPoint:.zero,endPoint:end))
                g.stroke(seam,with:.color(tone(0x7893a5).opacity(0.36)),lineWidth:6)
                g.stroke(seam,with:.color(.white),lineWidth:3.8)
                g.stroke(seam,with:.color(tone(0x284556)),lineWidth:1.85)
                g.stroke(outline,with:.color(.white.opacity(0.85)),lineWidth:2)
            }
            if !reduce && !c.isPreview {
                DMAnimation(c,fps:8) { t in
                    Canvas { g,s in
                        let u = breath(t)
                        guard u < 1 else { return }
                        let x = (side ? s.height:s.width)*(u*1.5-0.25)
                        let center = CGPoint(x:side ? span/2:x,y:side ? x:span/2)
                        let light = GraphicsContext.Shading.radialGradient(
                            Gradient(colors:[aqua.opacity(0.65),aqua.opacity(0)]),
                            center:center,startRadius:0,endRadius:max(span, (side ? s.height:s.width)*0.24))
                        g.stroke(seam,with:light,lineWidth:4)
                        g.stroke(seam,with:light,lineWidth:1.6)
                        for r in c.tiles {
                            g.stroke(panel(r,side,span*0.24,0.5),with:light,lineWidth:7)
                        }
                    }
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let down = c.pressedIndex == i
                let over = c.hoveredIndex == i
                let level: CGFloat = down ? -1 : (over ? (c.isPreview ? 0.84:1):0)
                Plate(side:side,scale:span/60,index:i,level:level)
                    .frame(width:c.tiles[i].width,height:c.tiles[i].height)
                    .position(x:c.tiles[i].midX,y:c.tiles[i].midY)
                    .animation(reduce || c.isPreview ? nil : .timingCurve(0.21,0.82,0.28,1,duration:down ? 0.11:0.29),value:level)
            }
            control(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
            control(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
            control(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        }.clipShape(outline)
    }
    @ViewBuilder func control(_ frame: CGRect?,_ hover: Bool,_ press: Bool) -> some View {
        if let r = frame {
            RoundedRectangle(cornerRadius:r.width*0.38,style:.continuous)
                .fill(LinearGradient(colors:[.white,press ? aqua:tone(0xdce6eb)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius:r.width*0.38,style:.continuous).stroke(hover ? aqua:tone(0x899aa4),lineWidth:hover ? 2:0.8))
                .frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
        }
    }
}

private struct Plate: View, Animatable {
    let side: Bool
    let scale: CGFloat
    let index: Int
    var level: CGFloat
    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let up = max(0,level), push = max(0,-level)
            let size = min(s.width,s.height)
            let radius = min(size*0.41,scale*(16+CGFloat(index%3)))
            let lean: CGFloat = [0.72,0.78,-0.48,-0.71,0.65][index%5]
            let base = plateBase(s,side:side)
            func shape(_ inset: CGFloat,_ y: CGFloat = 0) -> Path {
                panel(base.insetBy(dx:inset,dy:inset).offsetBy(dx:0,dy:y),side,radius-inset,lean)
            }
            func wash(_ colors: [Color],_ across: Bool = false) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors),startPoint:.zero,
                                endPoint:CGPoint(x:across ? s.width:0,y:across ? 0:s.height))
            }
            let socket = shape(-0.35-1.45*up)
            let light = Double(up+push*0.64)
            g.stroke(socket,with:.color(.white),lineWidth:2)
            if light > 0 {
                for width: CGFloat in [11,7,4] {
                    g.stroke(socket,with:.color(aqua.opacity(light*3.3/width)),lineWidth:width)
                }
            }
            g.fill(socket,with:wash([tone(0x354651),tone(0x536976),tone(0x495a66)]))
            if up > 0 {
                var well = g
                well.clip(to:socket)
                well.fill(socket,with:.color(tone(0x04111d).opacity(light)))
                var ribs = Path()
                for x in stride(from:CGFloat(5),to:s.width,by:7*scale) {
                    ribs.move(to:CGPoint(x:x,y:s.height))
                    ribs.addLine(to:CGPoint(x:x+4,y:s.height-9))
                }
                for y in stride(from:CGFloat(6),to:s.height-6,by:7*scale) {
                    ribs.move(to:CGPoint(x:0,y:y))
                    ribs.addLine(to:CGPoint(x:8,y:y+3))
                }
                well.stroke(ribs,with:.color(tone(0x7796a6).opacity(light)),lineWidth:2*scale)
                well.stroke(socket,with:.color(aqua.opacity(light)),lineWidth:3.3)
            }
            let offset = -3.65*up+push*0.85
            let inset = 0.95+push*0.6
            func raised(_ y: CGFloat) -> Path {
                let shift = up*(side ? 2.4:1.35)
                let r = base.insetBy(dx:inset,dy:inset).offsetBy(dx:shift,dy:offset+y)
                return panel(r,side,radius-inset,lean)
            }
            let lip = raised(1.05*scale)
            if up > 0 {
                var shadow = g
                shadow.addFilter(.shadow(color:.black.opacity(0.78*light),radius:1.6,x:-1.6,y:2.1))
                shadow.fill(lip,with:.color(.black))
            }
            g.fill(lip,with:wash([tone(0x788995),tone(0xcedae1),tone(0x617581)]))
            let face = raised(0)
            if light > 0 {
                g.stroke(face,with:.color(aqua.opacity(light*0.75)),lineWidth:1.9)
            }
            g.fill(face,with:wash([tone(0xf4f9fc),.white,tone(0xf9fbfd),tone(0xf2f6fa),tone(0xe6edf2),tone(0xc5d2db)]))
            g.clip(to:face)
            let edge = min(0.24,6*scale/s.width)
            let stops: [Gradient.Stop] = [
                .init(color:tone(0xc3d0da),location:0),.init(color:.white.opacity(0.1),location:edge),
                .init(color:.clear,location:0.5),.init(color:.clear,location:1-edge),
                .init(color:tone(0xc2d0da),location:1)]
            g.fill(face,with:.linearGradient(Gradient(stops:stops),startPoint:.zero,endPoint:CGPoint(x:s.width,y:0)))
            g.stroke(face,with:wash([.white,.white.opacity(0.55),tone(0x8395a3)]),lineWidth:2.5*scale)
            if light > 0 {
                g.stroke(face,with:.color(aqua.opacity(light*0.14)),lineWidth:8*scale)
                g.stroke(face,with:.color(.white.opacity(light)),lineWidth:2)
            }
        }
    }
}
