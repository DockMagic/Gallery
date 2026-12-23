import DockMagicKit
import SwiftUI

private func ink(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255,
          blue: Double(hex&255)/255, opacity: alpha)
}

struct TweedAmplifierSkin: DockSkin {
    let id = "tweed-amplifier"
    let name = "Tweed Amplifier"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(palette: .rosewood, hover: .clear, pressed: .clear,
                   selected: ink(0xffb454,0.09), text: ink(0xfff8df),
                   secondaryText: ink(0xffe9c3), separator: ink(0x51230e))
    }
    func background(_ c: SkinContext) -> some View { Cabinet(c: c) }
}

func excursion(_ seconds: Double) -> Double {
    guard seconds > 0, seconds < 1.35 else { return 0 }
    let first = seconds < 0.65
    let phase = first ? seconds/0.65 : (seconds-0.65)/0.70
    return (first ? 1 : 0.52) * pow(sin(.pi * phase), 2)
}

private func ramp(_ colors: [Color], _ r: CGRect) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x:r.midX,y:r.minY),
                    endPoint: CGPoint(x:r.midX,y:r.maxY))
}

private func tweed(_ g: inout GraphicsContext, _ r: CGRect, _ s: CGFloat) {
    let shell = Path(roundedRect:r,cornerRadius:13)
    g.clip(to:shell)
    g.fill(shell, with:.color(ink(0xd88a30)))
    // Broken twill ribs with paired light and dark strands.
    for (offset,width,color) in [(0.0,4.4,0x9a501c),(1.5,1.8,0x763912),(5,2.8,0xffca61)] {
        var ribs = Path()
        for x in stride(from: -r.height, through:r.width+16*s, by:12*s) {
            ribs.move(to:CGPoint(x:x+offset*s,y:r.height))
            ribs.addLine(to:CGPoint(x:x+offset*s+r.height,y:0))
        }
        g.stroke(ribs,with:.color(ink(color,0.82)),lineWidth:width*s)
    }
    var seed: UInt32 = 721
    func unit() -> CGFloat {
        seed = seed &* 1664525 &+ 1013904223
        return CGFloat(seed >> 16)/65536
    }
    for color in [ink(0xffeda3,0.44),ink(0x521e05,0.38)] {
        var fibres = Path()
        for _ in 0..<Int(r.width*r.height/(4*s*s)) {
            let x = unit()*r.width, y = unit()*r.height
            fibres.addRect(CGRect(x:x,y:y,width:(0.5+unit()*2.4)*s,height:0.65*s))
        }
        g.fill(fibres,with:.color(color))
    }
    for i in 0..<Int((r.width+r.height)/24) {
        let x = unit()*r.width, y = unit()*r.height
        var scratch = Path()
        scratch.move(to:CGPoint(x:x,y:y))
        scratch.addLine(to:CGPoint(x:x+3+unit()*9,y:y-unit()*4))
        g.stroke(scratch,with:.color(ink(i%2==0 ? 0xffeda3 : 0x612403,0.56)),lineWidth:1)
    }
    for (d,w,col) in [(1.0,2.0,ink(0x4a1906,0.68)),(2.8,2.4,ink(0xffdf82,0.38))] {
        g.stroke(Path(roundedRect:r.insetBy(dx:d,dy:d),cornerRadius:13-d),
                 with:ramp([col,col,ink(0x4b1704,0.58)],r),lineWidth:w)
    }
    g.fill(shell,with:.linearGradient(Gradient(colors:[ink(0xffefae,0.28),.clear,ink(0x521500,0.18)]),
        startPoint:.zero,endPoint:CGPoint(x:min(r.width,8),y:min(r.height,8)),
        options:.mirror))
}

private func fabric(_ g: inout GraphicsContext, _ r: CGRect, _ s: CGFloat, _ beat: Double) {
    let pitch = 4.6*s*(1+0.135*beat)
    let half = pitch/2
    var warp = Path(), weft = Path(), shine = Path()
    let nx = Int(r.width/pitch/2)+2, ny = Int(r.height/pitch/2)+2
    for i in -nx...nx {
        let x = r.midX + CGFloat(i)*pitch
        for j in -ny...ny {
            let y = r.midY + CGFloat(j)*pitch + (i.isMultiple(of: 2) ? 0 : half)
            warp.addRoundedRect(in:CGRect(x:x-half*0.61,y:y-half,width:half*1.22,height:pitch*0.86),
                                cornerSize:CGSize(width:s,height:s))
            weft.addRect(CGRect(x:x+half*0.25,y:y+half*0.57,width:pitch*0.78,height:half*0.65))
            shine.addRect(CGRect(x:x-half*0.36,y:y-half*0.82,width:half*0.45,height:half))
        }
    }
    g.fill(warp,with:.color(ink(0x97423c,0.24)))
    g.fill(weft,with:.color(ink(0x130609,0.35)))
    g.fill(shine,with:.color(ink(0xf79765,0.115)))
}

private func panel(_ g: inout GraphicsContext, _ r: CGRect, _ s: CGFloat,
                   _ hot: Bool, _ down: Bool, _ side: Bool, _ beat: Double = 0) {
    let radius = min(8*s,min(r.width,r.height)*0.18)
    func outline(_ d: CGFloat) -> Path {
        Path(roundedRect:r.insetBy(dx:-d*(side ? 0.80 : 0.83),dy:-d*(side ? 0.63 : 0.77)),cornerRadius:radius+d)
    }
    g.fill(outline(2.9),with:.color(ink(0x481b09)))
    g.fill(outline(2.5),with:ramp(hot ?
        [ink(0xfffefa),ink(0xff971d),ink(0xfff6ad)] :
        [ink(0xfffeed),ink(0xffedc5),ink(0xffe3ab)],r))
    g.stroke(outline(1.46),with:.color(ink(0xfffdec,hot ? 1 : 0.92)),lineWidth:0.78)
    let face = outline(0)
    g.fill(face,with:ramp([ink(0x270a0c),ink(0x481319),ink(0x320b11)],r))
    var cloth = g
    cloth.clip(to:face)
    fabric(&cloth,r,s,beat)
    cloth.stroke(face,with:.color(ink(0x150304,0.48)),lineWidth:4*s)
    if hot {
        for (w,a) in [(14.0,0.12),(7.0,0.24),(3.0,0.55)] {
            cloth.stroke(face,with:.color(ink(0xff8e24,a+beat*0.11)),lineWidth:w*s)
        }
    }
    if beat > 0 {
        let d = (1-beat)*min(r.width,r.height)*0.36
        cloth.stroke(Path(roundedRect:r.insetBy(dx:d,dy:d),cornerRadius:radius),
                     with:.color(ink(0xff9962,0.22*beat)),lineWidth:7*s)
        cloth.fill(face,with:.color(ink(0xfa5734,0.16*beat)))
    }
    if down {
        cloth.fill(face,with:.color(ink(0x120103,0.46)))
        cloth.stroke(face,with:.color(ink(0xff5931)),lineWidth:3)
    }
}

private struct Cabinet: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var scale: CGFloat { max(1,min(1.65,(side ? c.size.width*1.12 : c.size.height)/50)) }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                tweed(&g,CGRect(origin:.zero,size:size),scale)
                for (i,r) in c.tiles.enumerated() {
                    panel(&g,r,scale,c.hoveredIndex==i,c.pressedIndex==i,side)
                }
                let controls: [(CGRect?,Bool,Bool)] = [
                    (c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin),
                    (c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                    (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)]
                for (rect,hot,down) in controls {
                    if let r = rect {
                        g.fill(Path(roundedRect:r,cornerRadius:5),with:.color(ink(down ? 0x160405 : hot ? 0x812d16 : 0x401610,0.91)))
                    }
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i), c.pressedIndex == nil {
                Strike(c:c,r:c.tiles[i],scale:scale).id(i)
            }
            if let p = pilot {
                DMAnimation(c,fps:6) { t in
                    let power = 0.78 + 0.20*sin(t*1.25)
                    Circle().fill(ink(0x40150b)).frame(width:9,height:9)
                        .overlay(Circle().fill(ink(0xff1b0b,power)).frame(width:6,height:6)
                            .shadow(color:ink(0xff1500,power),radius:3))
                        .overlay(Circle().fill(ink(0xffceb0,power)).frame(width:2.5,height:2.5).offset(x:-0.6,y:-0.7))
                }.frame(width:10,height:10).position(p)
            }
        }
    }
    var pilot: CGPoint? {
        guard let anchor = side ? c.pinButton : c.addButton else { return nil }
        let p = side ? CGPoint(x:anchor.maxX+9,y:anchor.midY+2) :
                       CGPoint(x:anchor.minX-9,y:c.size.height/2)
        let box = CGRect(x:p.x-5,y:p.y-5,width:10,height:10)
        guard CGRect(origin:.zero,size:c.size).contains(box),
              !c.occupied.contains(where: { $0.intersects(box) }),
              c.separator?.intersects(box) != true else { return nil }
        return p
    }
}

private struct Strike: View {
    let c: SkinContext
    let r: CGRect
    let scale: CGFloat
    @State private var start = Date()
    @State private var active = true
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        if active && !reduced {
            DMAnimation(c,fps:12) { _ in
                let beat = excursion(Date().timeIntervalSince(start))
                Canvas { g,size in
                    if beat > 0 {
                        panel(&g,CGRect(origin:.zero,size:size).insetBy(dx:3,dy:3),scale,true,false,c.edge != .bottom,beat)
                    }
                }
            }
            .frame(width:r.width+6,height:r.height+6)
            .position(x:r.midX,y:r.midY)
            .task {
                try? await Task.sleep(for:.milliseconds(1360))
                active = false
            }
        }
    }
}
