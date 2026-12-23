import DockMagicKit
import SwiftUI

struct BaggageTagsSkin: DockSkin {
    let id = "baggage-tags"
    let name = "Baggage Tags"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: dye(0x251914),
                   secondaryText: dye(0x51331f), separator: dye(0xad9981))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Conveyor(c: c)
            let track = Track(c)
            Canvas { g, _ in
                track.orient(&g)
                var start = 0.0
                for r in track.slots {
                    cord(&g, start, r.minX, track.line)
                    start = r.maxX
                }
                cord(&g, start, track.length, track.line)
            }
            ForEach(track.slots.indices, id: \.self) { i in
                let slot = track.slots[i]
                let tag = Tag(slot, side: track.side, index: i, depth: track.depth, room: track.room(at: i))
                HangingTag(tag: tag, preview: c.isPreview, visible: c.dockVisible,
                           hover: c.hoveredIndex == i, press: c.pressedIndex == i,
                           left: c.edge == .left)
                    .frame(width: track.side ? track.depth : slot.width + 16,
                           height: track.side ? slot.width + 16 : track.depth)
                    .position(x: track.side ? track.depth / 2 : slot.midX,
                              y: track.side ? slot.midX : track.depth / 2)
            }
            Canvas { g, _ in
                if let r = c.addButton {
                    hub(&g, r, c.hoveredControl == .add, c.pressedControl == .add)
                }
                if let r = c.settingsButton {
                    hub(&g, r, c.hoveredControl == .settings, c.pressedControl == .settings)
                }
                if let r = c.pinButton {
                    hub(&g, r, c.hoveredControl == .pin, c.pressedControl == .pin)
                }
            }
        }.frame(width: c.size.width, height: c.size.height)
    }
}

func dye(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func ramp(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(dye)), startPoint: a, endPoint: b)
}

// In belt coordinates x follows the conveyor, y points away from the cord.
struct Track {
    let side, left: Bool
    let length, depth: CGFloat
    let slots: [CGRect]
    var line: CGFloat { side ? 2.7 : 3.4 }

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        let mirrored = c.edge == .right
        side = vertical
        left = c.edge == .left
        length = vertical ? c.size.height : c.size.width
        depth = vertical ? c.size.width : c.size.height
        slots = c.tiles.map { r in
            vertical ? CGRect(x: r.minY, y: mirrored ? c.size.width - r.maxX : r.minX,
                              width: r.height, height: r.width) : r
        }
    }

    func room(at i: Int) -> Double {
        let slot = slots[i]
        var available = 4.0
        let threshold = depth * (side ? 0.82 : 1.04)
        for j in [i-1,i+1] where slots.indices.contains(j) {
            let neighbor = slots[j]
            let gap = max(slot.minX-neighbor.maxX, neighbor.minX-slot.maxX)
            if neighbor.width < threshold {
                available = min(available, (gap-3.8)/2)
            } else if !side {
                available = min(available, gap-6.8)
            }
        }
        return max(0,available)
    }

    func orient(_ g: inout GraphicsContext) {
        if side { turn(&g, left, depth) }
    }
}

func turn(_ g: inout GraphicsContext, _ left: Bool, _ depth: CGFloat) {
    g.concatenate(CGAffineTransform(a: 0, b: 1, c: left ? 1 : -1, d: 0, tx: left ? 0 : depth, ty: 0))
}

struct Conveyor: View {
    let c: SkinContext
    var body: some View {
        let t = Track(c)
        ZStack {
            Color(red: 0.048, green: 0.055, blue: 0.062)
            DMAnimation(c, fps: 6) { time in
                Canvas { g, _ in
                    t.orient(&g)
                    ribs(&g, t, time)
                }
            }
            Canvas { g, _ in
                t.orient(&g)
                let bounds = CGRect(x: 0, y: 0, width: t.length, height: t.depth)
                let shadow = Gradient(colors: [.black.opacity(0.46), .clear, .clear, .clear, .black.opacity(0.37)])
                g.fill(Path(bounds), with: .linearGradient(shadow, startPoint: .zero, endPoint: pt(0,t.depth)))
                for x in [0.0, t.length - 5] {
                    g.fill(Path(CGRect(x:x, y:0, width:5, height:t.depth)),
                           with:ramp([0x0b0c0d, 0x5a5956, 0x24282a, 0x090a0c],pt(x,0),pt(x+5,0)))
                }
                g.stroke(Path(roundedRect:bounds.insetBy(dx:0.6,dy:0.6),cornerRadius:8.4),
                         with:.color(.black.opacity(0.82)),lineWidth:1.2)
            }
        }
    }

    func ribs(_ g: inout GraphicsContext, _ t: Track, _ time: Double) {
        let scale = min(1.45, max(0.86, t.depth / 74))
        let widths: [Double] = [10, 12, 9, 13, 11, 10, 12, 9, 11]
        let period = widths.reduce(0,+) * scale
        var x = (time * 2).truncatingRemainder(dividingBy: period) - period
        let sheen = Gradient(stops: [
            .init(color:dye(0x191d20),location:0), .init(color:dye(0x878c8d),location:0.14),
            .init(color:dye(0x53585b),location:0.34), .init(color:dye(0x292e32),location:0.82),
            .init(color:dye(0x14171b),location:1)])
        let tilt = t.depth * 0.09
        g.concatenate(CGAffineTransform(a:1,b:0,c:-0.09,d:1,tx:0,ty:0))
        var i = 0
        while x < t.length + tilt {
            let w = widths[i % widths.count] * scale
            let p = Path(CGRect(x:x, y:0, width:w-1.45*scale, height:t.depth))
            g.fill(p, with:.linearGradient(sheen,startPoint:pt(x,0),endPoint:pt(x+w-1.45*scale,0)))
            x += w
            i += 1
        }
    }
}

func hub(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ press: Bool) {
    let radius = min(r.width, r.height)*0.5
    let mid = pt(r.midX,r.midY)
    func ring(_ size: Double, _ colors: [Int], _ dy: Double = 0) {
        let y = mid.y + dy
        let p = Path(ellipseIn:CGRect(x:mid.x-size, y:y-size, width:2*size,height:2*size))
        g.fill(p,with:ramp(colors,pt(mid.x,y-size),pt(mid.x,y+size)))
    }
    ring(radius+1.2,[0x050607,0x6c6a61])
    ring(radius,[0x0a0b0e,0x2e3032])
    ring(radius-1.35,hover ? [0xffc574,0xcb391a,0x862319] : [0xffdd98,0x82603b,0x413427])
    ring(radius-2.65,press ? [0xc89454,0xe7bd81] : [0xffdfab,0xe2ae6a],press ? 0.7 : -0.4)
}

func cord(_ g: inout GraphicsContext, _ start: Double, _ end: Double, _ y: Double,
          _ anchor: Double = 0, _ dip: Double = 0) {
    guard end > start else { return }
    func strand(_ offset: Double, _ weight: Double, _ ink: Color) {
        var p = Path()
        let v = y + offset
        p.move(to:pt(start,v))
        if dip != 0 {
            let l = (anchor-start)*0.45
            let r = (end-anchor)*0.45
            p.addCurve(to:pt(anchor,v+dip),control1:pt(start+l,v),control2:pt(anchor-l*0.45,v+dip))
            p.addCurve(to:pt(end,v),control1:pt(anchor+r*0.45,v+dip),control2:pt(end-r,v))
        } else { p.addLine(to:pt(end,v)) }
        g.stroke(p,with:.color(ink),lineWidth:weight)
    }
    strand(1,5.3,.black.opacity(0.8))
    strand(0,4.7,dye(0x610c09))
    strand(-0.32,3.75,dye(0xd92112))
    strand(-0.78,2.0,dye(0xff4330))
    strand(-1.17,0.76,dye(0xff9973))
}
