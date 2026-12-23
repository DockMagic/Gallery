import DockMagicKit
import SwiftUI

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct MixtapeSkin: DockSkin {
    let id = "mixtape"
    let name = "Mixtape"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: ink(0x191c29),
                   secondaryText: ink(0x493d38), separator: ink(0xd3d6d4))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    func background(_ c: SkinContext) -> some View { Deck(c: c) }
}

private extension GraphicsContext {
    func box(_ r: CGRect, _ radius: CGFloat, _ colors: Color...) {
        guard r.width > 0, r.height > 0 else { return }
        let path = Path(roundedRect: r, cornerRadius: radius)
        fill(path, with: colors.count == 1 ? .color(colors[0]) :
            .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x:r.midX,y:r.minY),
                            endPoint: CGPoint(x:r.midX,y:r.maxY)))
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x:x-d/2,y:y-d/2,width:d,height:d)),with:.color(color))
    }
    func screw(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat, _ angle: Double) {
        dot(x,y+0.4,d+0.7,ink(0x777b80))
        dot(x,y,d+0.4,.black)
        dot(x,y,d-0.9,ink(0x93989e))
        dot(x,y-0.48,d-1.6,ink(0xe1ded2))
        var a = self
        a.translateBy(x:x,y:y)
        a.rotate(by:.degrees(angle))
        for _ in 0..<2 {
            a.box(CGRect(x:-d*0.3,y:-0.49,width:d*0.6,height:0.98),0.3,ink(0x282427))
            a.rotate(by:.degrees(90))
        }
    }
}

private struct Deck: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g, s in
                let b = CGRect(origin:.zero,size:s)
                g.box(b,6, .white,ink(0x727980),ink(0xf5f1e9),ink(0x656871),ink(0xd7dcdf))
                g.box(b.insetBy(dx:1.6,dy:1.6),4.5,ink(0x34373b),ink(0x383a40),ink(0x1f2126))
                var holes = Path()
                var rims = Path()
                let side = c.edge != .bottom
                let pitch: CGFloat = side ? 5.8 : 5
                let rows = max(1,Int(((side ? s.width : s.height)-5)/pitch))
                let across = ((side ? s.width : s.height)-5)/CGFloat(rows)
                for j in 0..<rows {
                    let v = 2.5 + (CGFloat(j)+0.5)*across
                    let length = side ? s.height : s.width
                    for u in stride(from:CGFloat(5)+(j%2==0 ? 0 : pitch/2),through:length-5,by:pitch) {
                        let d = pitch*0.72
                        let r = CGRect(x:(side ? v:u)-d/2,y:(side ? u:v)-d/2,width:d,height:d)
                        holes.addEllipse(in:r)
                        rims.addEllipse(in:r.offsetBy(dx:0,dy:1.05))
                    }
                }
                g.fill(rims,with:.color(ink(0x878b92)))
                g.fill(holes,with:.color(ink(0x050609)))
                for (i, rect) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
                    guard let r = rect else { continue }
                    let key: SkinControl = i == 0 ? .add : i == 1 ? .settings : .pin
                    let d = min(r.width,r.height)+1
                    let seat = CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d)
                    let down = c.pressedControl == key
                    let keycap = seat.insetBy(dx:-0.3,dy:0.25)
                    g.box(keycap,3,.black,ink(0x676970))
                    let face = keycap.insetBy(dx:1.4,dy:1.5)
                    g.box(face,2,ink(0x858990),ink(0x373940),ink(0x808589))
                    let top = face.offsetBy(dx:0,dy:down ? 2 : 0).insetBy(dx:0,dy:1.5).offsetBy(dx:0,dy:-1.5)
                    g.box(top,2,.white,ink(0xb6bdc2),ink(0xf2ede4),ink(0x969ea4))
                    g.box(CGRect(x:top.minX+2,y:top.maxY-1.6,width:top.width-4,height:1.4),0.6,
                          c.hoveredControl == key ? ink(0x00ead8) : ink(0x485158))
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let side = c.edge != .bottom
                let hover = c.hoveredIndex == i && c.dockVisible
                let press = c.pressedIndex == i && c.dockVisible
                let run = hover && !reduced && !c.isPreview && !press
                let lift: CGFloat = press ? -0.18 : hover ? 1 : 0
                let w = r.width + (side ? 0 : 2)
                let h = side ? r.height+4 : c.size.height-3
                let originY = side ? r.minY-2 : 1.5
                Cassette(lift:lift,side:side,index:i,tileBottom:r.maxY-originY,c:c,run:run,active:hover)
                    .frame(width:w,height:h)
                    .scaleEffect(x:1+max(0,lift)*(side ? 3 : 4)/max(1,w),y:1)
                    .offset(x:r.midX-w/2,y:originY)
                    .animation(reduced || !c.dockVisible || c.isPreview ? nil :
                        (press ? .easeOut(duration:0.12) : hover ? .spring(duration:0.4,bounce:0.22) : .easeIn(duration:0.2)),value:lift)
            }
        }
    }
}

func travelDistance(height: CGFloat, tight: Bool, tall: Bool) -> CGFloat {
    min(tight ? 3 : (tall ? 10 : 8),height*0.12)
}

// All coordinates here are local to the cassette. Reserve the paper first,
// then spend the remaining strip on the window, head and exposed slot.
struct LowerFace {
    let base, head, windowHeight, windowTop, paperBottom: CGFloat

    init(tileBottom: CGFloat, height: CGFloat, lift: CGFloat, small: Bool) {
        let limit = tileBottom - 8 + 0.35
        let seated = height - 0.4
        let strip = seated - limit
        head = min(small ? 1.5 : 2.4, strip * 0.24)
        windowTop = max(limit, seated - head - (small ? 8.5 : 10))
        let rise = max(0, seated - head - windowTop - (small ? 7 : 8.5))
        base = seated - rise * min(1,max(0,lift))
        windowHeight = base - head - windowTop
        paperBottom = max(windowTop, base - 8)
    }
}

struct Transport {
    let time: Double
    var transfer: Double { (1-cos(time * .pi/4))/2 }
    func pack(_ right: Bool) -> Double {
        sqrt(0.20+0.76*(right ? transfer : 1-transfer))
    }
    var angle: Double { time*120 }
    var splice: Double { (time/2).truncatingRemainder(dividingBy:1) }
}

private struct Cassette: View, Animatable {
    var lift: CGFloat
    let side: Bool
    let index: Int
    let tileBottom: CGFloat
    let c: SkinContext
    let run: Bool
    let active: Bool
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let tall = side && h > 83
            let tight = side && h < 69
            let square = !side && w < h*1.25
            let small = tight || square
            let travel = travelDistance(height:h,tight:small,tall:tall)
            let up = min(1.06,max(-0.18,lift))
            let y = travel*(1.06-up)*(small ? 0.4 : (side && !tall ? 0.88 : 1))
            let face = LowerFace(tileBottom:tileBottom,height:h,lift:up,small:small)
            let base = face.base
            let d: CGFloat = side ? 6.8 : 6
            let cap = d+1
            let head = face.head
            let tapeH = face.windowHeight
            let tapeW = min(w-2*cap-7,min(134,w*0.68))
            let top = y+(small ? 2.35 : 4)
            let bottom = face.windowTop
            Canvas { g,s in
                let body = CGRect(x:0,y:y,width:w,height:base-y)
                let rim = Color.white.opacity(0.2+0.75*max(0,up))
                let slot = CGRect(x:2,y:base-6,width:w-4,height:h-base+6)
                g.box(slot,3,ink(0x030306),.black,ink(0x030307),ink(0x111318))
                g.box(CGRect(x:5,y:h-1.2,width:w-10,height:1.2),0.6,ink(0x767f8c))
                for x in [CGFloat(5),w-12] {
                    g.box(CGRect(x:x,y:base-3,width:7,height:h-base+2),1,.black,ink(0x41454c),ink(0x16181c))
                }
                var shadow = g
                shadow.addFilter(.shadow(color:.black.opacity(0.82),radius:2,y:2))
                shadow.clip(to:Path(CGRect(x:0,y:base,width:w,height:h-base)))
                shadow.box(body,4,.black)
                g.box(body,4,ink(0x77818f).opacity(0.93),ink(0x151821).opacity(0.91),ink(0x444a55).opacity(0.95))
                g.box(body.insetBy(dx:1.2,dy:1.3),3,ink(0x303540).opacity(0.88),ink(0x12151b).opacity(0.85),ink(0x343842))
                g.box(CGRect(x:3,y:y,width:w-6,height:1.3+max(0,up)),1,rim)
                for x in [CGFloat(1.25),w-2.6] {
                    g.box(CGRect(x:x,y:y+cap,width:1.35,height:base-y-2*cap),0.65,
                          ink(0x9ba3af),ink(0x545867),ink(0x23262e))
                }
                let edge = max(0,up)
                let recess = min(5*edge,base-bottom)
                g.box(CGRect(x:3,y:base-recess,width:w-6,height:recess),1,
                      ink(0x737e89),ink(0x020306),.black)
                g.box(CGRect(x:cap,y:y+1,width:w-2*cap,height:2.5*edge),1,
                      ink(0xfffdf3),ink(0x909da7))
                let extended = !side && w > h*1.55
                let lower = extended ? face.paperBottom : bottom
                let inset: CGFloat = side || small ? 4 : 3.4
                let paper = CGRect(x:inset,y:top,width:w-2*inset,height:lower-top)
                var p = g
                if extended {
                    let notch = CGRect(x:(w-tapeW)/2-4,y:bottom,width:tapeW+8,height:tapeH+head)
                    p.clip(to:Path(roundedRect:notch,cornerRadius:6),options:.inverse)
                }
                p.clip(to:Path(roundedRect:paper,cornerRadius:4))
                p.box(paper,4,ink(0xead9af),ink(0xfff3d5),ink(0xfff1ce),ink(0xf1dfb9))
                let stripe: CGFloat = small ? 1.18 : (side ? 2.45 : 2.4)
                let band = CGRect(x:cap+1,y:top,width:w-2*cap-2,height:stripe)
                p.box(band,0,ink(0x009994))
                p.box(band.offsetBy(dx:0,dy:stripe+0.35),0,ink(0xe7392f))
                let width = min(w-2*cap-5,tapeW+15)
                let left = (w-width)/2
                var lip = Path()
                lip.move(to:CGPoint(x:left,y:base))
                lip.addLine(to:CGPoint(x:left+head,y:base-head))
                lip.addLine(to:CGPoint(x:w-left-head,y:base-head))
                lip.addLine(to:CGPoint(x:w-left,y:base))
                lip.closeSubpath()
                g.fill(lip,with:.linearGradient(Gradient(colors:[ink(0xa4aab1),ink(0x565d67),ink(0x1b1f28)]),
                    startPoint:CGPoint(x:0,y:base-head),endPoint:CGPoint(x:0,y:base)))
                for x in [left+width*0.26,left+width*0.74] {
                    g.dot(x,base-head*0.47,head*0.65,.black)
                }
                for j in 0..<2 {
                    let x = j == 0 ? cap/2+0.5 : w-cap/2-0.5
                    for k in 0..<2 {
                        let cy = k == 0 ? y+cap/2+0.65 : base-cap/2-0.65
                        g.dot(x,cy,d+2.4,ink(0x25262c))
                        g.screw(x,cy,d,Double(index*37+j*24+k*52))
                    }
                }
            }
            Group {
                if run {
                    DMAnimation(c,fps:30) { t in Tape(time:t) }
                } else {
                    Tape(time:active ? 3.48 : 0)
                }
            }
            .frame(width:max(1,tapeW),height:tapeH)
            .position(x:w/2,y:bottom+tapeH/2)
        }
    }
}

private struct Tape: View {
    let time: Double
    var body: some View {
        Canvas { g,s in
            let m = Transport(time:time)
            let h = s.height
            let w = s.width
            let b = CGRect(origin:.zero,size:s)
            g.box(b,h/2,ink(0x09090c),ink(0x93918c))
            g.box(b.insetBy(dx:0.7,dy:0.7),h/2,.black,ink(0x45291f),ink(0x130e0f))
            let span = max(0,w-h)
            let rail = CGRect(x:h/2,y:h*0.36,width:span,height:h*0.3)
            g.box(rail,0,ink(0xd18a50),ink(0x814022))
            g.box(CGRect(x:h/2+m.splice*(span-5),y:rail.minY,width:5,height:rail.height),0,ink(0xffcc83))
            for j in 0..<2 {
                let x = j == 0 ? h*0.59 : w-h*0.59
                let diameter = h*m.pack(j == 1)
                g.dot(x,h/2,diameter,ink(0xd98a51))
                g.dot(x,h/2,diameter-1.4,ink(0x944520))
                g.dot(x,h/2,h*0.46,ink(0xffedc8))
                g.dot(x,h/2,h*0.29,ink(0x15141a))
                var a = g
                a.translateBy(x:x,y:h/2)
                a.rotate(by:.degrees(m.angle+Double(j)*32))
                for _ in 0..<3 {
                    a.dot(h*0.14,0,h*0.115,ink(0xffedc8))
                    a.rotate(by:.degrees(120))
                }
            }
        }
    }
}






