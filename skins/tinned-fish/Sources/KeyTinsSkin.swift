import DockMagicKit
import SwiftUI

struct KeyTinsSkin: DockSkin {
    let id = "key-tins"
    let name = "Key Tins"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0x036961, 0.06),
                   text: ink(0x192125), secondaryText: ink(0x364145), separator: ink(0x092f34, 0.85))
    }
    func background(_ c: SkinContext) -> some View { TinShelf(c: c) }
}

func ink(_ value: Int, _ a: Double = 1) -> Color {
    Color(red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255,
          blue: Double(value & 255) / 255, opacity: a)
}

func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x:x, y:y) }

func rounded(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: r, cornerRadius: max(0, min(radius, min(r.width,r.height)/2)), style: .circular)
}

func ramp(_ values: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:values.map { ink($0) }), startPoint:a, endPoint:b)
}

func down(_ r: CGRect, _ values: [Int]) -> GraphicsContext.Shading {
    ramp(values, point(0,r.minY), point(0,r.maxY))
}

struct TinShelf: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce

    var body: some View {
        let side = c.edge != .bottom
        let turn = side ? (c.edge == .right ? 90.0 : -90.0) : 0.0
        ZStack(alignment: .topLeading) {
            Canvas { g, s in
                var paper = g
                paper.translateBy(x:s.width/2,y:s.height/2)
                paper.rotate(by:.degrees(turn))
                let w = side ? s.height : s.width
                let h = side ? s.width : s.height
                paper.translateBy(x:-w/2,y:-h/2)
                printWrap(&paper,w,h)
                if let r = c.pinButton {
                    seat(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin)
                }
                if let r = c.addButton {
                    seat(&g,r,c.hoveredControl == .add,c.pressedControl == .add)
                }
                if let r = c.settingsButton {
                    seat(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings)
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let rect = c.tiles[i]
                let tin = TinSize(w:side ? rect.height : rect.width, h:side ? rect.width : rect.height,
                                  side:side, index:i)
                let active = c.hoveredIndex == i || c.pressedIndex == i
                let instant = reduce || c.isPreview || !c.dockVisible
                let phase: CGFloat = active ? (c.isPreview ? 0.67 : 1) : 0
                ZStack {
                    Canvas { g, _ in
                        g.translateBy(x:6,y:6)
                        tin.makeLid(&g)
                    }
                    Winder(tin:tin, roll:phase, pressure:c.pressedIndex == i ? 1 : 0)
                        .animation(instant ? nil : .easeInOut(duration:active ? 0.94 : 0.78),value:phase)
                        .animation(instant ? nil : .easeOut(duration:0.16),value:c.pressedIndex == i)
                        .id(instant)
                }
                .frame(width:tin.w+12, height:tin.h+12)
                .rotationEffect(.degrees(turn))
                .position(x:rect.midX,y:rect.midY)
            }
        }.frame(width:c.size.width,height:c.size.height)

    }
}

func printWrap(_ g: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
    let full = CGRect(x:0,y:0,width:w,height:h)
    let outer = rounded(full,12)
    g.clip(to:outer)
    g.fill(outer,with:down(full,[0x167d79,0x046c69,0x005659]))
    let unit = max(0.8,min(1.35,h/66))
    var x = -h
    var i = 0
    while x < w + h {
        let run = h * [0.45,0.47,0.42,0.44][i%4]
        func stripe(_ start:CGFloat,_ width:CGFloat) -> Path {
            let l = x + unit*start
            let r = l + unit*width
            var p = Path()
            p.move(to:point(l,h))
            p.addLine(to:point(l+run,0))
            p.addLine(to:point(r+run,0))
            p.addLine(to:point(r,h))
            p.closeSubpath()
            return p
        }
        let broad:CGFloat = [12,9,14,11][i%4]
        g.fill(stripe(0,broad),with:.color(ink(0x37cbba)))
        g.fill(stripe(broad+3,4),with:.color(ink(0xd2ebc7)))
        x += (broad + [18,16,20][i%3])*unit
        i += 1
    }
    // Tiny irregular flecks in the stock, below every lid and button.
    var seed: UInt32 = 59
    func grain() -> CGFloat {
        seed = seed &* 1664525 &+ 1013904223
        return CGFloat(seed >> 8)/16777216
    }
    var flecks = Path()
    for _ in 0..<Int(w*h/6) {
        flecks.addRect(CGRect(x:grain()*w,y:grain()*h,width:0.65,height:1))
    }
    g.fill(flecks,with:.color(.white.opacity(0.12)))
    let edge = GraphicsContext.Shading.linearGradient(Gradient(colors:[
        .white.opacity(0.32),.white.opacity(0.01),.black.opacity(0.04),.black.opacity(0.29)
    ]),startPoint:point(0,0),endPoint:point(0,h))
    g.stroke(rounded(full.insetBy(dx:1.6,dy:1.6),10.4),with:edge,lineWidth:3.2)
    g.stroke(outer,with:.color(ink(0x003434,0.65)),lineWidth:1.5)
}

func seat(_ g: inout GraphicsContext,_ rect:CGRect,_ hover:Bool,_ press:Bool) {
    let d = min(rect.width,rect.height) - (min(rect.width,rect.height) < 20 ? 0.8 : 0)
    let r = CGRect(x:rect.midX-d/2,y:rect.midY-d/2,width:d,height:d)
    let a = r.insetBy(dx:-1,dy:-1)
    g.fill(Path(ellipseIn:a),with:down(a,[0x003838,0x0a6969,0x8cedd2]))
    let b = r.insetBy(dx:0.65,dy:0.65)
    let colors = hover || press ? [0xfff7c4,0xda8b21,0xffdf7c] : [0xf6fffc,0x79a29e,0xd3fcee]
    g.fill(Path(ellipseIn:b),with:down(b,colors))
    let c = b.insetBy(dx:1.4,dy:1.4)
    let face = press ? [0xc58a37,0xffdc8a] : (hover ? [0xfffae1,0xffce73] : [0xb2e5d9,0x93cabf])
    g.fill(Path(ellipseIn:c),with:down(c,face))
}
