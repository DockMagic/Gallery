import DockMagicKit
import SwiftUI

struct PartyFoilSkin: DockSkin {
    let id = "party-foil"
    let name = "Party Foil"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.01, green: 0.19, blue: 0.12),
                   secondaryText: Color(red: 0.06, green: 0.32, blue: 0.23), separator: .yellow)
    }
    func background(_ c: SkinContext) -> some View { PartyFoilSkinBackground(c: c) }
}

struct PartyFoilSkinBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack(alignment: .topLeading) {
            FoilBar(c:c, reduce:reduce).equatable()
            Canvas { g, _ in
                for (button, hover, down) in [
                    (c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin),
                    (c.addButton, c.hoveredControl == .add, c.pressedControl == .add),
                    (c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings)
                ] {
                    if let button { Wrapper.seat(&g, button, hover, down) }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let rect = c.tiles[i]
                LabelPlate(rect: rect, side: c.edge != .bottom, index: i,
                           hover: c.hoveredIndex == i, down: c.pressedIndex == i,
                           preview: c.isPreview, animate: c.dockVisible && !reduce)
                    .frame(width: rect.width + 24, height: rect.height + 24)
                    .offset(x:rect.minX-12, y:rect.minY-12)
            }
        }
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }
}

// Pointer changes only affect the paper and the controls. Reuse the sheet
// and its glint paths until the bar geometry or visibility changes.
private struct FoilBar: View, Equatable {
    let c: SkinContext
    let reduce: Bool
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.c.size == rhs.c.size && lhs.c.edge == rhs.c.edge &&
        lhs.c.dockVisible == rhs.c.dockVisible && lhs.c.isPreview == rhs.c.isPreview &&
        lhs.reduce == rhs.reduce
    }
    var side: Bool { c.edge != .bottom }
    var length: CGFloat { side ? c.size.height : c.size.width }
    var breadth: CGFloat { side ? c.size.width : c.size.height }

    var wrapper: Wrapper { Wrapper(length: length, breadth: breadth, side: side) }

    func orient(_ g: inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
    }

    var body: some View {
        let foil = Foil(length:length, breadth:breadth, side:side)
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                orient(&g)
                wrapper.draw(&g, sheet:foil)
            }
            if c.dockVisible && !reduce && !c.isPreview {
                DMAnimation(c, fps: 10) { t in
                    Canvas { g, _ in
                        orient(&g)
                        foil.sparkle(&g, time:CGFloat(t), range:wrapper.sparkleZone)
                    }
                }
            } else {
                Canvas { g, _ in
                    orient(&g)
                    foil.sparkle(&g, time:0, range:wrapper.sparkleZone)
                }
            }
        }
    }
}

struct Wrapper {
    let length, breadth: CGFloat
    let side: Bool

    // Work along the long axis, reflecting the same construction at the far end.
    // The two lower side controls sit inside a longer section of the flared paper.
    var first: CGFloat { min(length*0.26, side ? 24 : 27) }
    var last: CGFloat { min(length*0.26, side ? 36 : 21) }
    var sparkleZone: ClosedRange<CGFloat> {
        let start = min(first + 19, length/2)
        return start...max(start,length-last-19)
    }
    var waist: CGFloat { breadth * 0.50 }
    var tieWidth: CGFloat { min(8, max(6,breadth*0.097)) }
    var shoulder: CGFloat { min(17, length*0.12) }

    var outline: Path {
        let low = (breadth-waist)/2
        let high = breadth-low
        let a = first, b = length-last
        return polygon([CGPoint(x:a,y:low),CGPoint(x:a+shoulder,y:0.6),
                        CGPoint(x:b-shoulder,y:0.6),CGPoint(x:b,y:low),
                        CGPoint(x:b,y:high),CGPoint(x:b-shoulder,y:breadth-0.6),
                        CGPoint(x:a+shoulder,y:breadth-0.6),CGPoint(x:a,y:high)])
    }

    func draw(_ g: inout GraphicsContext, sheet: Foil) {
        let b = breadth
        var paper = g
        paper.clip(to:outline)
        sheet.draw(&paper)
        for sign: CGFloat in [1,-1] {
            var edge = paper
            if sign < 0 { edge.translateBy(x:0,y:b); edge.scaleBy(x:1,y:-1) }
            edge.fill(Path(CGRect(x:0,y:0,width:length,height:3.4)),
                      with:.linearGradient(Gradient(colors: [tone(0x001a13),.white.opacity(0.5),.clear]),
                                           startPoint:.zero, endPoint:CGPoint(x:0,y:3.4)))
        }
        g.stroke(outline, with:.color(tone(0x003221)),style:.init(lineWidth:1.1,lineJoin:.round))
        for left in [true,false] {
            var end = g
            if !left { end.translateBy(x:length, y:0); end.scaleBy(x:-1,y:1) }
            tail(&end, neck:left ? first : last, wrapped:left && !side)
        }
    }

    func tail(_ g: inout GraphicsContext, neck n: CGFloat, wrapped: Bool) {
        let h = breadth*0.5
        let cuts: [CGFloat] = wrapped
            ? [0,0.073,0.169,0.24,0.40,0.62,0.76,0.86,0.94,1]
            : [0,0.115,0.28,0.405,0.54,0.72,0.87,1]
        func cuff(_ t: CGFloat) -> CGPoint {
            let r = abs(2*t-1)
            let x = wrapped ? (7.0 + (n-7.0)*min(1,r*1.72)) : n
            return CGPoint(x:x, y:h + (t-0.5)*waist)
        }
        for flare in [true,false] {
            func rim(_ i: Int) -> CGPoint {
                let slack: CGFloat = i%2 == 0 ? 0.7 : 1.9
                let x = flare ? slack : n+shoulder
                return CGPoint(x:x,y:1.3+(breadth-2.6)*cuts[i])
            }
            for i in 1..<cuts.count {
                let u = cuts[i-1], v = cuts[i]
                if wrapped && !flare && i > 2 && i < cuts.count-2 { continue }
                let a = rim(i-1), b = rim(i)
                let c = cuff(v), d = cuff(u)
                let t: CGFloat = i%2 == 0 ? 0.38 : 0.62
                let peak = CGPoint(x:a.x + (b.x-a.x)*t,y:a.y + (b.y-a.y)*t)
                let peakEnd = cuff(u+(v-u)*t)
                let a1 = CGPoint(x:(a.x+d.x)/2,y:(a.y+d.y)/2)
                let b1 = CGPoint(x:(b.x+c.x)/2,y:(b.y+c.y)/2)
                let mid = CGPoint(x:(peak.x+peakEnd.x)/2,y:(peak.y+peakEnd.y)/2)
                g.fill(polygon([a,b,c,d]),with:.color(tone(0x002b22)))
                g.fill(polygon([a,peak,peakEnd,d]),with:sheen([0x003521,0x00af69,0x62ffb5],a1,mid))
                g.fill(polygon([peak,b,c,peakEnd]),with:sheen([0x0bc17d,0x00633b,0x001e16],mid,b1))
                g.fill(polygon([peak,peakEnd,a]),with:.color(.white.opacity(i%3 == 0 ? 0.42 : 0.15)))
                g.fill(polygon([peakEnd,b,c]),with:.color(.black.opacity(0.24)))
            }
        }

        // On the leading bottom edge the label starts 12 points in. The ribbon
        // returns around its exposed end, keeping the centre of the label clear.
        var ribbon = Path()
        let top = h-waist*0.57, bottom = breadth-top
        if wrapped {
            ribbon.move(to:CGPoint(x:n-1,y:top-4.7))
            ribbon.addCurve(to:CGPoint(x:7.6,y:h),
                            control1:CGPoint(x:13,y:top+1),control2:CGPoint(x:7.6,y:h-13))
            ribbon.addCurve(to:CGPoint(x:n-1,y:bottom+4.7),
                            control1:CGPoint(x:7.6,y:h+13),control2:CGPoint(x:13,y:bottom-1))
        } else {
            ribbon.move(to:CGPoint(x:n,y:top))
            ribbon.addLine(to:CGPoint(x:n,y:bottom))
        }
        if wrapped {
            // A second turn of the foil supports the ribbon in the throat.
            g.stroke(ribbon,with:.color(tone(0x00432a)),style:.init(lineWidth:tieWidth+3,lineCap:.round))
        }
        let style = StrokeStyle(lineWidth:tieWidth,lineCap:.round,lineJoin:.round)
        g.stroke(ribbon,with:.color(tone(0x4c2905)),style:.init(lineWidth:tieWidth+2,lineCap:.round))
        g.stroke(ribbon,with:sheen(gilt,CGPoint(x:n,y:top),CGPoint(x:n,y:bottom)),style:style)
        var edge = g
        edge.translateBy(x:-tieWidth*0.29,y:0)
        edge.stroke(ribbon,with:.color(tone(0xffffbb).opacity(0.72)),lineWidth:1.3)
    }

    static func seat(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ down: Bool) {
        let size = min(r.width,r.height)
        let face = r.insetBy(dx:0.055*size,dy:0.055*size)
        let shape = Path(ellipseIn: face)
        g.stroke(shape,with:.color(tone(0x003326)),lineWidth:3)
        g.fill(shape,with:sheen(down ? [0x348758,0x9be2b4,0x78d897] : [0x5ce897,0xbdffe3,0xf3ffea,0xb4ffdc,0x4cce85],
                                face.origin,CGPoint(x:face.midX,y:face.maxY)))
        g.stroke(shape,with:sheen(gilt,face.origin,CGPoint(x:face.maxX,y:face.maxY)),lineWidth:hover ? 2.6 : 1.4)
    }
}
