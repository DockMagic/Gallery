import DockMagicKit
import SwiftUI

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct HardLightSkin: DockSkin {
    let id = "hard-light"
    let name = "Hard Light"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 17) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0x257dac).opacity(0.09),
                   text: ink(0x11293c), secondaryText: ink(0x233e52), separator: ink(0x8ea6b8))
    }
    func background(_ c: SkinContext) -> some View { Deck(c: c) }
}

struct Panel {
    let frame: CGRect
    let side: Bool
    var length: CGFloat { side ? frame.height : frame.width }
    var depth: CGFloat { side ? frame.width : frame.height }
    var radius: CGFloat { min(side ? 11 : 9.6, depth * 0.245, length * 0.235) }
    var face: CGRect {
        let margin: CGFloat = side ? 5.8 : 4.3
        return CGRect(x: 2.5, y: margin, width: max(1,length-5), height: max(1,depth-2*margin))
    }
    func reach(_ progress: CGFloat) -> CGFloat { length * 0.5 * min(1,max(0,progress)) }
    func orient(_ g: inout GraphicsContext) {
        g.translateBy(x: frame.minX, y: frame.minY)
        if side {
            g.translateBy(x: depth, y: 0)
            g.rotate(by: .degrees(90))
        }
    }
}

private struct Deck: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let panels = c.tiles.map { Panel(frame: $0, side: side) }
        let shell = RoundedRectangle(cornerRadius: 17, style: .continuous)
        ZStack(alignment: .topLeading) {
            shell.fill(LinearGradient(colors: [0xffffff,0xe9eff6,0xfefefd,0xf0f4fb,0xc5d2df].map(ink),
                                      startPoint: side ? .leading : .top, endPoint: side ? .trailing : .bottom))
            shell.strokeBorder(.white.opacity(0.9), lineWidth: 1)
            Canvas { g, _ in
                for (key, rect) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
                    if let r = rect, c.hoveredControl == key || c.pressedControl == key {
                        g.fill(Path(ellipseIn: r.insetBy(dx: 1, dy: 1)), with: .color(ink(c.pressedControl == key ? 0xffaa94 : 0x95ecff)))
                    }
                }
            }
            ForEach(panels.indices, id: \.self) { i in
                let down = c.pressedIndex == i
                let active = down || c.hoveredIndex == i
                let p = panels[i]
                Plate(panel: p, charge: active ? (c.isPreview ? 0.85 : 1) : 0, down: down)
                    .frame(width: p.frame.width+16, height: p.frame.height+16)
                    .position(x: p.frame.midX, y: p.frame.midY)
                    .animation(reduced ? nil : .easeInOut(duration: active ? 0.68 : 0.62), value: active)
            }
            Canvas { context, _ in
                for mount in Mount.make(panels) {
                    var g = context
                    if side {
                        g.translateBy(x:c.size.width,y:0)
                        g.rotate(by:.degrees(90))
                    }
                    g.translateBy(x:mount.x,y:side ? c.size.width-mount.y : mount.y)
                    mount.draw(&g, hovered:c.hoveredIndex, pressed:c.pressedIndex)
                }
            }
            DMAnimation(c, fps: 6) { time in
                Canvas { context, _ in
                    for (i,p) in panels.enumerated() {
                        var g = context
                        p.orient(&g)
                        let phase = (Double(time)/13 + Double(i)*0.23).truncatingRemainder(dividingBy: 1)
                        let x = CGFloat(phase)*(p.length+50)-25
                        let shine = GraphicsContext.Shading.linearGradient(
                            Gradient(colors: [.white.opacity(0),.white.opacity(0.65),.white.opacity(0)]),
                            startPoint: CGPoint(x:x-22,y:0), endPoint: CGPoint(x:x+22,y:0))
                        for y in [p.face.minY,p.face.maxY] {
                            g.fill(Path(CGRect(x:9,y:y-1.3,width:max(0,p.length-18),height:2.6)),with:shine)
                        }
                    }
                }
            }
        }.frame(width:c.size.width,height:c.size.height).clipShape(shell)
    }
}

private struct Plate: View, Animatable {
    let panel: Panel
    var charge: CGFloat
    let down: Bool
    var animatableData: CGFloat {
        get { charge }
        set { charge = newValue }
    }

    var body: some View {
        Canvas { g, _ in
            let p = panel
            g.translateBy(x:8-p.frame.minX,y:8-p.frame.minY)
            p.orient(&g)
            let r = p.face
            let sheet = Path(roundedRect:r,cornerRadius: min(4,r.height*0.11))
            let progress: CGFloat = down ? 1 : charge
            let width = p.reach(progress)
            func beam(_ ctx: inout GraphicsContext, hot: Bool) {
                let edge = ink(hot ? 0xff8469 : 0x00cbed)
                for (size,alpha) in [(9.0,0.09),(6.0,0.16),(3.5,0.34)] {
                    ctx.stroke(sheet,with:.color(edge.opacity(alpha)),lineWidth:size)
                }
                let tone = ink(hot ? (down ? 0x09cbe9 : 0x00d9f4) : 0x39ecff)
                ctx.fill(sheet,with:.color(tone.opacity(hot ? (down ? 0.97 : 0.81) : 0.38)))
                let band = Gradient(stops:[
                    .init(color:edge,location:0),.init(color:edge.opacity(0),location:0.14),
                    .init(color:edge.opacity(0),location:0.86),.init(color:edge,location:1)])
                ctx.fill(sheet,with:.linearGradient(band,startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
                ctx.stroke(sheet,with:.color(edge),lineWidth:2.3)
                ctx.stroke(sheet,with:.color(.white.opacity(0.97)),lineWidth:1.1)
            }
            beam(&g,hot:false)
            if progress > 0 {
                var h = g
                var mask = Path()
                for x in [CGFloat(-3),p.length-width] {
                    mask.addRect(CGRect(x:x,y:-2,width:width+3,height:p.depth+4))
                }
                h.clip(to:mask)
                beam(&h,hot:true)
            }
            g.clip(to:sheet)
            var bands = Path()
            for y in stride(from:r.minY+3,to:r.maxY-1,by:2.8) {
                bands.addRect(CGRect(x:r.minX,y:y,width:r.width,height:0.7))
            }
            g.fill(bands,with:.color(.white.opacity(0.34)))
            for end in [false,true] {
                var light = g
                if end {
                    light.translateBy(x:p.length,y:0)
                    light.scaleBy(x:-1,y:1)
                }
                let center = CGPoint(x:2,y:r.midY)
                light.fill(sheet,with:.radialGradient(Gradient(colors:[.white,ink(0x3cffff).opacity(0.53),ink(0x3cffff).opacity(0)]),center:center,startRadius:1,endRadius:min(24,p.length*0.43)))
                if progress > 0 && progress < 1 {
                    light.opacity = min(1,Double(1-progress)*10)
                    light.fill(Path(CGRect(x:width-12,y:0,width:17,height:p.depth)),with:.linearGradient(
                        Gradient(stops:[.init(color:Color.cyan.opacity(0),location:0),.init(color:.cyan.opacity(0.44),location:0.48),
                                        .init(color:.white,location:0.70),.init(color:Color.white.opacity(0),location:1)]),
                        startPoint:CGPoint(x:width-12,y:0),endPoint:CGPoint(x:width+5,y:0)))
                    light.fill(Path(CGRect(x:width-1,y:0,width:2,height:p.depth)),with:.color(.white))
                }
            }
        }
    }
}

struct Mount {
    let x, y, radius: CGFloat
    let side: Bool
    let before, after: Int?
    var halfWidth: CGFloat { min(radius*0.78, side ? 6.7 : 6.1) }

    static func make(_ panels: [Panel]) -> [Mount] {
        var result = [Mount]()
        for (i,p) in panels.enumerated() {
            let start = p.side ? p.frame.minY : p.frame.minX
            let mid = p.side ? p.frame.midX : p.frame.midY
            let last = result.last
            let gap = start - (last?.x ?? start)
            let shared = last != nil && gap < p.radius*2
            if shared { result.removeLast() }
            result.append(Mount(x:shared ? start-gap/2 : start + (p.side ? 2 : -1.6),y:mid,radius:p.radius,side:p.side,
                                before:shared ? i-1 : nil,after:i))
            result.append(Mount(x:start+p.length-(p.side && i == panels.count-1 ? 2.6 : 0),y:mid,radius:p.radius,side:p.side,before:i,after:nil))
        }
        return result
    }

    func draw(_ g: inout GraphicsContext, hovered: Int?, pressed: Int?) {
        let a = halfWidth
        let b = radius
        func oval(_ w: CGFloat, _ h: CGFloat, _ dy: CGFloat = 0) -> Path {
            Path(ellipseIn:CGRect(x:-w,y:dy-h,width:2*w,height:2*h))
        }
        func metal(_ colors: [Int], _ h: CGFloat) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors:colors.map(ink)),startPoint:CGPoint(x:-1,y:-h),endPoint:CGPoint(x:1,y:h))
        }
        func socket(_ ctx: inout GraphicsContext, _ size: CGFloat) {
            let ring = oval(size,size)
            ctx.fill(ring,with:metal([0x708da6,0xb2cadb,0xffffff],size))
            ctx.fill(oval(size*0.68,size*0.68),with:metal([0xc8d7e4,0xf3f8ff,0xffffff],size))
        }
        if before != nil && after != nil {
            for sign in [-1.0,1.0] {
                var recess = g
                recess.translateBy(x:0,y:sign*(b+6.2))
                recess.opacity = 0.95
                socket(&recess,side ? 4.5 : 3.9)
            }
        }
        var well = g
        if before == nil || after == nil { well.scaleBy(x:(a+1.6)/(b+1.7),y:1) }
        well.opacity = 0.67
        socket(&well,b+1.7)
        g.fill(oval(a+1.1,b+1.2),with:metal([0x829bb0,0xc2d1df,0xffffff],b+1))
        g.fill(oval(a+0.5,b+0.8,0.65),with:.color(ink(0x4a6178)))
        g.fill(oval(a,b),with:metal([0x647d95,0xffffff,0xd6e5f0,0x71879a,0x334b64,0xeaf8ff,0x8196aa],b))
        g.fill(oval(a*0.81,b*0.69),with:metal([0xeafaff,0x334e67,0x163b54,0x91adbd],b*0.78))
        for (index,sign) in [(before,CGFloat(-1)),(after,CGFloat(1))] {
            guard let index else { continue }
            var lens = g
            lens.translateBy(x:sign*a*0.51,y:0)
            let hue = pressed == index ? Color.white : ink(hovered == index ? 0xff997d : 0x00eaff)
            lens.fill(oval(a*0.37,b*0.54),with:.color(hue))
            lens.fill(oval(a*0.21,b*0.39),with:.color(.white.opacity(pressed == index ? 1 : 0.84)))
        }
    }
}
