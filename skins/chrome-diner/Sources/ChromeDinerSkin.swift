import DockMagicKit
import SwiftUI

private func paint(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct ChromeDinerSkin: DockSkin {
    let id = "chrome-diner"
    let name = "Chrome Diner"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.white.opacity(0.14),
                   text: paint(0x071e24), secondaryText: paint(0x22383b), separator: paint(0x346766))
    }
    func background(_ c: SkinContext) -> some View { Counter(c: c) }
}

struct Trim {
    let side: Bool
    let length, width, rail, cap, check: CGFloat
    init(_ size: CGSize, side: Bool) {
        self.side = side
        length = side ? size.height : size.width
        width = side ? size.width : size.height
        rail = min(6, (width * 0.105).rounded(), length/10)
        check = min(4, width * 0.065)
        cap = min(length/6, side ? min(6, rail * 1.4) : min(10, rail * 2))
    }
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        side ? CGRect(x:y,y:x,width:h,height:w) : CGRect(x:x,y:y,width:w,height:h)
    }
    var count: Int { max(1, Int(((length - 2*cap)/max(check,1)).rounded())) }
    var span: CGFloat { max(width, length/18) }
    func shine(_ time: Double) -> CGFloat? {
        let phase = time.truncatingRemainder(dividingBy: 17)
        guard phase < 4.5 else { return nil }
        return (length + 4*span)*phase/4.5 - 2*span
    }
}

private struct Counter: View {
    let c: SkinContext
    var body: some View {
        let t = Trim(c.size, side: c.edge != .bottom)
        ZStack {
            Canvas { g, _ in
                drawCounter(&g, t)
                for (i, frame) in c.tiles.enumerated() {
                    if i == (c.pressedIndex ?? c.hoveredIndex) {
                        cushion(&g, frame, c.pressedIndex == i)
                    } else {
                        g.fill(Path(roundedRect: frame, cornerRadius: t.width*0.17), with: .color(.white.opacity(0.19)))
                    }
                }
                for control in [SkinControl.add, .settings, .pin] {
                    let frame = control == .add ? c.addButton : control == .settings ? c.settingsButton : c.pinButton
                    if let frame, control == (c.pressedControl ?? c.hoveredControl) {
                        cushion(&g, frame, control == c.pressedControl)
                    }
                }
            }
            DMAnimation(c, fps: 10) { time in
                Canvas { g, _ in
                    if let x = t.shine(time) {
                        let w = t.width
                        for y in [CGFloat.zero, w-t.rail] {
                            let r = t.rect(x-t.span,y,2*t.span,t.rail)
                            g.fill(Path(r), with: .linearGradient(Gradient(stops: [
                                .init(color:.clear,location:0), .init(color:.white.opacity(0.42),location:0.39),
                                .init(color:.white,location:0.5), .init(color:.clear,location:0.64),
                                .init(color:.white.opacity(0.56),location:0.72), .init(color:.clear,location:1)
                            ]), startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))
                        }
                    }
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius: t.cap*1.6, style: .circular))
    }

    func drawCounter(_ g: inout GraphicsContext, _ t: Trim) {
        let l = t.length, w = t.width, b = t.rail, a = t.cap
        func stripe(_ path: Path, _ r: CGRect, _ colors: [Int]) {
            let end = !t.side ? CGPoint(x:r.minX,y:r.maxY) : CGPoint(x:r.maxX,y:r.minY)
            g.fill(path,with:.linearGradient(Gradient(colors:colors.map(paint)),startPoint:r.origin,endPoint:end))
        }
        let full = t.rect(0,0,l,w)
        stripe(Path(full),full,[0x389d90,0x9af1d5,0xbcffe5,0x97eace,0x80dfc3,0x55bca8])
        // Each rolled rib has its own white crest, steel flank and dark groove.
        let rib = [0xffffff,0xf2fcff,0xa0bacc,0x394757,0x101e2e]
        for y in [CGFloat.zero,w-b] {
            let split = b < 4 ? b/2 : (b/2).rounded()
            for (offset, height) in [(CGFloat.zero,split),(split,b-split)] {
                let r = t.rect(0,y+offset,l,height)
                stripe(Path(r),r,rib)
                let groove = min(1,height/2)
                g.fill(Path(t.rect(0,y+offset+height-groove,l,groove)),with:.color(paint(0x243142)))
            }
        }
        let y = c.edge == .left ? b : w-b-t.check
        let step = (l-2*a)/CGFloat(t.count)
        g.fill(Path(t.rect(a,y,l-2*a,t.check)),with:.color(.white))
        for i in stride(from:0,to:t.count,by:2) {
            g.fill(Path(t.rect(a+CGFloat(i)*step,y,step,t.check)),with:.color(paint(0x101820)))
        }
        for x in [CGFloat.zero,l-a] {
            let r = t.rect(x,0,a,w)
            stripe(Path(r),r,[0x102237,0xffffff,0xe3f4ff,0x91afc2,0x304155,0x132335,0xd5efff,0xffffff,0x394654])
            let end = t.side ? CGPoint(x:r.minX,y:r.maxY) : CGPoint(x:r.maxX,y:r.minY)
            let silver = [0x142337,0x7c99af,0xffffff,0xffffff,0x9db8ce,0x203045,0xf8ffff,0x162438]
            g.fill(Path(r),with:.linearGradient(Gradient(colors:silver.map { paint($0).opacity(0.68) }),
                                                startPoint:r.origin,endPoint:end))
        }
    }

    func cushion(_ g: inout GraphicsContext, _ r: CGRect, _ pressed: Bool) {
        let d = min(r.width,r.height)
        let wide = max(r.width,r.height) > 1.3*d
        let radius = wide ? 0.39 : 0.5
        func pad(_ inset: CGFloat, _ colors: [Int]) {
            let box = r.insetBy(dx:d*inset,dy:d*inset)
            g.fill(Path(roundedRect:box,cornerRadius:d*(radius-inset)),with:.linearGradient(
                Gradient(colors:colors.map(paint)),startPoint:box.origin,endPoint:CGPoint(x:box.minX,y:box.maxY)))
        }
        pad(0,[0xb00825,0xff1939,0x95021c,0x590d1e])
        pad(0.035,[0xffcfbc,0xff3545,0xea0026,0xff4655])
        pad(0.065,[0xff263d,0xe70026,0xa60722])
        pad(pressed ? 0.105 : 0.085,[0xff8990,0xffd7c6,0xffb8b1,0xff9395])
    }
}
