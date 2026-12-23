import DockMagicKit
import SwiftUI

struct NeonBenderSkin: DockSkin {
    let id = "neon-bender"
    let name = "Neon Bender"
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white.opacity(0.88), separator: .white.opacity(0.45))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in wall(&g, size, c.edge != .bottom) }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                Lamp(c: c, index: i, rect: r)
                    .frame(width: r.width + 36, height: r.height + 36)
                    .position(x: r.midX, y: r.midY)
            }
        }.frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }
}

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

private func wall(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool) {
    g.fill(Path(CGRect(origin: .zero,size: size)), with: .color(ink(0x201022)))
    let h = max(8,min(18,(side ? size.width : size.height) / 4.4))
    var seed = 719
    func jitter() -> CGFloat {
        seed = (seed * 48271) % 2147483647
        return CGFloat(seed)/2147483647
    }
    var y = -h*0.18
    var row = 0
    while y < size.height {
        let height = h*(0.94 + jitter()*0.12)
        var x = -h*(row.isMultiple(of: 2) ? 0.4 : 1.78) - jitter()*h*0.42
        while x < size.width {
            let w = h*(2.05 + jitter()*0.85)
            let r = CGRect(x:x,y:y,width:w-1.4-jitter()*0.6,height:height-1.6)
            let p = Path(roundedRect:r,cornerRadius:1+jitter()*1.3)
            var brick = g
            brick.translateBy(x:r.midX,y:r.midY)
            brick.rotate(by:.degrees(Double(jitter()*2-1)))
            brick.translateBy(x:-r.midX,y:-r.midY)
            brick.fill(p,with:.linearGradient(Gradient(colors:[ink(0x80516c),ink(0x593450),ink(0x472841),ink(0x341a35)]),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x+0.45,y:r.maxY)))
            brick.fill(p,with:.color(ink(0x270f2b).opacity(Double(jitter()*0.32))))
            x += w
        }
        y += height
        row += 1
    }
}

enum Voltage {
    static func ignition(_ t: Double) -> Double {
        if t < 0.12 { return 0.76 }
        if t < 0.25 { return 0.04 }
        if t < 0.39 { return 1 }
        if t < 0.53 { return 0.09 }
        return min(0.94 + 0.06*cos((t-0.8)*2.1),0.09+(t-0.53)*3.5)
    }
    static func fade(_ t: Double) -> Double { pow(max(0,1-t/0.95),2) }
}

private struct Lamp: View {
    let c: SkinContext
    let index: Int
    let rect: CGRect
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var changed = Date.distantPast
    @State private var residual = 0.0
    private var active: Bool { c.hoveredIndex == index || c.pressedIndex == index }
    var body: some View {
        Group {
            if c.isPreview || reduce || (!active && residual == 0) {
                paint(active ? 1 : 0)
            } else {
                DMAnimation(c, fps: 12) { _ in
                    let t = Date().timeIntervalSince(changed)
                    paint(active ? Voltage.ignition(t) : residual * Voltage.fade(t))
                }
            }
        }
        .onChange(of: active) { _, on in
            residual = on || reduce ? 0 : Voltage.ignition(Date().timeIntervalSince(changed))
            changed = Date()
        }
        .task(id: changed) {
            guard !active && residual > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { residual = 0 }
        }
    }

    func paint(_ level: Double) -> some View {
        let pressed = c.pressedIndex == index
        let power = pressed ? 1.0 : level
        let tint = ink(index.isMultiple(of: 2) ? 0x00ffe1 : 0xff1688)
        let side = c.edge != .bottom
        return Canvas { g, size in
            let s = min(1.65,max(0.8,(side ? rect.width : rect.height)/40))
            let d = 3.5*s
            let r = CGRect(x:18,y:18,width:rect.width,height:rect.height)
                .insetBy(dx:side ? 3.15*s : -1.05, dy:side ? 2.65*s : 3.35*s)
            let bend = min(8.8*s,min(r.width,r.height)*0.24)
            let gap = 6.6*s
            func bent(_ inset: CGFloat) -> Path {
                let r = r.insetBy(dx:inset,dy:inset)
                var tube = Path()
                tube.move(to:CGPoint(x:r.midX-gap,y:r.maxY))
                for point in [CGPoint(x:r.minX,y:r.maxY),CGPoint(x:r.minX,y:r.minY),
                              CGPoint(x:r.maxX,y:r.minY),CGPoint(x:r.maxX,y:r.maxY)] {
                    let next = CGPoint(x:point.y == r.minY ? r.maxX : r.minX,
                                       y:point.x == r.minX ? r.minY : r.maxY)
                    tube.addArc(tangent1End:point,tangent2End:next,radius:bend-inset)
                }
                tube.addLine(to:CGPoint(x:r.midX+gap,y:r.maxY))
                return tube
            }
            let tube = bent(0)
            func line(_ width: CGFloat,_ color: Color,_ dy: CGFloat = 0) {
                var layer = g
                layer.translateBy(x:0,y:dy*s)
                layer.stroke(tube,with:.color(color),style:StrokeStyle(lineWidth:width*s,lineCap:.round))
            }
            line(6,.black.opacity(0.3),1.6)
            line(4.5,.black.opacity(0.72),1.2)
            if power > 0 {
                let original = g
                let bounds = CGRect(origin:.zero,size:size)
                var mask = Path(bounds)
                for other in c.occupied where other != rect {
                    let local = other.offsetBy(dx:18-rect.minX,dy:18-rect.minY)
                    if bounds.intersects(local) { mask.addRect(local) }
                }
                if let separator = c.separator {
                    mask.addRect(separator.offsetBy(dx:18-rect.minX,dy:18-rect.minY))
                }
                g.clip(to:mask,style:FillStyle(eoFill:true))
                for w in stride(from: 26, through: 6, by: -2) {
                    line(CGFloat(w),tint.opacity(power*(pressed ? 0.19 : 0.13)*Double(30-w)/22))
                }
                g = original
            }
            let face = Path(roundedRect:r,cornerRadius:bend)
            g.fill(face,with:.color(ink(0x160d1e).opacity(0.96)))
            g.stroke(face,with:.color(tint.opacity(power*0.24)),lineWidth:6*s)
            line(4,ink(0x352637))
            line(3.55,ink(0x887989))
            line(2.75,ink(0xc7bcc9),-0.23)
            g.stroke(bent(0.62*s),with:.color(ink(0x9d909f)),lineWidth:0.66*s)
            g.stroke(bent(-0.48*s),with:.color(ink(0xfff9fc)),lineWidth:1.28*s)
            line(3.8,tint.opacity(power))
            line(pressed ? 2.85 : 1.7,Color.white.opacity(power*(pressed ? 1 : 0.89)))
            for sign: CGFloat in [-1,1] {
                let x = r.midX + sign*(gap-1.35*s)
                let cap = CGRect(x:x-2.55*s,y:r.maxY-d*0.71,width:5.1*s,height:d*1.42)
                g.fill(Path(roundedRect:cap,cornerRadius:s),with:.linearGradient(Gradient(colors:[.black,ink(0x554455),.black,.black]),startPoint:cap.origin,endPoint:CGPoint(x:cap.minX,y:cap.maxY)))
                let cx = r.midX + sign*(r.width/2-bend-4*s)
                let clip = CGRect(x:cx-2.2*s,y:r.minY-3.5*s,width:4.4*s,height:7*s)
                g.fill(Path(roundedRect:clip.insetBy(dx:-0.65*s,dy:-0.45*s),cornerRadius:s),with:.color(.black))
                g.fill(Path(roundedRect:clip,cornerRadius:s),with:.linearGradient(Gradient(colors:[.black,ink(0x988294),ink(0xf1dfd6),ink(0xb29b99),.black,.black]),startPoint:clip.origin,endPoint:CGPoint(x:clip.minX,y:clip.maxY)))
            }
        }
    }
}
