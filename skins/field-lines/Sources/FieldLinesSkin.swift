import DockMagicKit
import SwiftUI

struct FieldLinesSkin: DockSkin {
    let id = "field-lines"
    let name = "Field Lines"
    var shell: SkinShell { SkinShell(material:false, cornerRadius:9) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.clear,
                   text:Color(white:0.075), secondaryText:Color(white:0.22), separator:Color(white:0.48))
    }
    func background(_ c: SkinContext) -> some View { Card(c:c) }
}

private struct Card: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g, size in
                let box = CGRect(origin:.zero,size:size)
                for (inset,color) in [(0.0,0.24),(0.95,0.91),(1.9,0.52)] {
                    let p = Path(roundedRect:box.insetBy(dx:inset,dy:inset),cornerRadius:9-inset)
                    g.fill(p,with:.color(Color(red:color+0.008,green:color+0.006,blue:color)))
                }
                let card = Path(roundedRect:box.insetBy(dx:2.6,dy:2.6),cornerRadius:6.4)
                let paper = Gradient(stops:[
                    .init(color:Color(white:0.84),location:0),
                    .init(color:Color(white:0.952),location:0.11),
                    .init(color:Color(white:0.974),location:0.62),
                    .init(color:Color(white:0.946),location:0.93),
                    .init(color:Color(white:0.83),location:1)
                ])
                let endPoint = side ? CGPoint(x:size.width-2.6,y:2.6) : CGPoint(x:2.6,y:size.height-2.6)
                g.fill(card,with:.linearGradient(paper,startPoint:CGPoint(x:2.6,y:2.6),endPoint:endPoint))
                g.stroke(card,with:.color(.white.opacity(0.62)),lineWidth:0.72)
                let buttons = [c.addButton,c.settingsButton,c.pinButton]
                var rng = Scatter(state:6935)
                var iron = Iron()
                let limit = side ? size.height : size.width
                let cross = side ? size.width : size.height
                for end in [false,true] {
                    let bound = end ? c.tiles.last : c.tiles.first
                    let gap: CGFloat
                    if let r = bound {
                        gap = end ? limit-(side ? r.maxY : r.maxX) : (side ? r.minY : r.minX)
                    } else { gap = limit/2 }
                    guard gap > 11 else { continue }
                    for _ in 0..<Int(gap*cross/13) {
                        let u = rng.pick(5.5,gap-4), v = rng.pick(5,cross-5)
                        let axis = end ? limit-u : u
                        let p = side ? CGPoint(x:v,y:axis) : CGPoint(x:axis,y:v)
                        guard !((buttons + [c.separator]).contains { $0?.insetBy(dx:-3,dy:-3).contains(p) == true }) else { continue }
                        let size = rng.pick(0,1) < 0.6 ? rng.pick(0.6,1.28) : rng.pick(3,5)
                        iron.add(p,rng.pick(-1.55,1.55),size,min(size,rng.pick(0.75,1.15)),Int(rng.pick(0,3.99)))
                    }
                }
                iron.draw(&g)
                seat(&g,c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                seat(&g,c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                seat(&g,c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            ForEach(Array(c.tiles.enumerated()),id:\.offset) { i,r in
                let on = c.hoveredIndex == i || c.pressedIndex == i
                let down = c.pressedIndex == i
                let animate = c.dockVisible && !reduced && !c.isPreview
                let plate = Magnet(length:side ? r.height : r.width,
                                   cross:side ? c.size.width : c.size.height,
                                   side:side,seed:UInt64(i+1))
                // The timing curve reaches 0.938 at 0.2 seconds.
                MovingIron(plate:plate, field:on ? (c.isPreview ? 0.938 : 1) : 0, pressure:down ? 1 : 0)
                    .animation(animate ? (on ? .timingCurve(0.16,0.78,0.25,1,duration:0.4) : .easeInOut(duration:0.6)) : nil,value:on)
                    .animation(animate ? .easeOut(duration:0.2) : nil,value:down)
                    .id(animate)
                    .frame(width:side ? c.size.width : r.width+12,height:side ? r.height+12 : c.size.height)
                    .offset(x:side ? 0 : r.minX-6,y:side ? r.minY-6 : 0)
            }
        }
        .frame(width:c.size.width,height:c.size.height)
    }

    func seat(_ g: inout GraphicsContext,_ rect: CGRect?,_ over: Bool,_ down: Bool) {
        guard let r = rect else { return }
        let shape = Path(ellipseIn:r.insetBy(dx:0.2,dy:0.2))
        g.fill(shape.offsetBy(dx:0,dy:1),with:.color(.white))
        g.fill(shape,with:.linearGradient(Gradient(colors:[Color(white:down ? 0.42 : 0.55),Color(white:0.9)]),
                                         startPoint:r.origin,endPoint:CGPoint(x:r.midX,y:r.maxY)))
        let inset: CGFloat = down ? 3.0 : (over ? 0.8 : 2.0)
        g.fill(Path(ellipseIn:r.insetBy(dx:inset,dy:inset)),with:.color(Color(white:down ? 0.84 : over ? 1 : 0.97)))
    }
}

private struct MovingIron: View, Animatable {
    let plate: Magnet
    var field,pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(field,pressure) }
        set { field = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            if plate.side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:6)) }
            else { g.translateBy(x:6,y:0) }
            plate.draw(&g,field,pressure)
        }
    }
}

struct Magnet {
    let length,cross,band,extent: CGFloat
    let side: Bool
    let chains: [Chain]
    init(length: CGFloat,cross: CGFloat,side: Bool,seed: UInt64) {
        self.length = length
        self.cross = cross
        self.side = side
        let compact = !side && length < cross * 1.15
        let b = compact ? max(3.8,min(7,cross * 0.5 - min(length,cross-12)*0.36 - 8.7)) : min(side ? 13.35 : 14.8,cross * (side ? 0.149 : 0.193))
        band = b
        extent = side ? 2.35 : 4.1
        var rng = Scatter(state:seed &* 18637)
        var rails: [Chain] = []
        let tracks: [FluxArc.Rail] = compact ? [.outer,.inner,.fan] : FluxArc.Rail.allCases
        for _ in 0..<2 {
            for track in tracks {
                rails.append(Chain(length:length,band:b,compact:compact,side:side,rail:track,random:&rng))
            }
        }
        chains = rails
    }

    func draw(_ g: inout GraphicsContext,_ field: CGFloat,_ pressure: CGFloat) {
        let rect = CGRect(x:0,y:band,width:length,height:cross-2*band)
        var cut = Path(roundedRect:rect,cornerRadius:7)
        if !side && length < cross*1.15 {
            // Bow the window around the gauge. This frees space for the
            // returning arcs without encroaching on the gauge at its crown.
            let drop = FluxArc.shoulder(length)
            cut = Path()
            cut.move(to:CGPoint(x:0,y:band+drop))
            cut.addQuadCurve(to:CGPoint(x:length,y:band+drop),control:CGPoint(x:length/2,y:band-drop))
            cut.addLine(to:CGPoint(x:length,y:cross-band-drop))
            cut.addQuadCurve(to:CGPoint(x:0,y:cross-band-drop),control:CGPoint(x:length/2,y:cross-band+drop))
            cut.closeSubpath()
        }
        if side || length >= cross * 1.15 {
            g.fill(cut.offsetBy(dx:0,dy:0.8),with:.color(.black.opacity(0.18)))
        }
        g.fill(cut,with:.color(.white))
        g.stroke(cut,with:.color(Color(white:0.63)),lineWidth:0.85)
        pole(&g,false)
        var opposite = g
        opposite.translateBy(x:length,y:0)
        opposite.scaleBy(x:-1,y:1)
        pole(&opposite,true)
        for i in 0...1 {
            var edge = g
            if i == 1 {
                edge.translateBy(x:0,y:cross)
                edge.scaleBy(x:1,y:-1)
            }
            let count = chains.count/2
            var iron = Iron()
            for chain in chains[i*count..<(i+1)*count] {
                chain.collect(&iron,field,pressure)
            }
            iron.draw(&edge)
        }
    }

    func pole(_ g: inout GraphicsContext,_ blue: Bool) {
        let paint = blue ? Color(red:0.035,green:0.36,blue:0.88) : Color(red:0.91,green:0.105,blue:0.13)
        let dark = blue ? Color(red:0.04,green:0.15,blue:0.44) : Color(red:0.52,green:0.045,blue:0.05)
        let compact = !side && length < cross * 1.15
        let shoulder = min(length * (compact ? 0.128 : 0.22),side ? 14.5 : 21)
        let y = compact ? max(7.3,band + 1.5) : band + (side ? 1 : -1.15)
        let inner: CGFloat = side ? 0.25 : 0.55
        let radius = min(shoulder,9,(cross-2*y)*0.36)
        // A continuous U-shaped return. The enamel widens as it turns
        // the corners, leaving room for the neighboring pole in the gap.
        func contour(_ inset: CGFloat) -> Path {
            var path = Path()
            let arm = (compact ? 2.1 : 2.7) - inset
            let outer = -extent + inset
            let inside = inner - inset
            func pt(_ x: CGFloat,_ v: CGFloat) -> CGPoint { CGPoint(x:x,y:v) }
            path.move(to:pt(shoulder,y-arm))
            path.addLine(to:pt(radius,y-arm))
            path.addQuadCurve(to:pt(outer,y+radius),control:pt(outer,y-arm))
            path.addLine(to:pt(outer,cross-y-radius))
            path.addQuadCurve(to:pt(radius,cross-y+arm),control:pt(outer,cross-y+arm))
            path.addLine(to:pt(shoulder,cross-y+arm))
            path.addCurve(to:pt(shoulder,cross-y-arm),control1:pt(shoulder+2.4,cross-y+arm),control2:pt(shoulder+2.4,cross-y-arm))
            path.addLine(to:pt(radius,cross-y-arm))
            path.addQuadCurve(to:pt(inside,cross-y-radius),control:pt(inside,cross-y-arm))
            path.addLine(to:pt(inside,y+radius))
            path.addQuadCurve(to:pt(radius,y+arm),control:pt(inside,y+arm))
            path.addLine(to:pt(shoulder,y+arm))
            path.addCurve(to:pt(shoulder,y-arm),control1:pt(shoulder+2.4,y+arm),control2:pt(shoulder+2.4,y-arm))
            return path
        }
        let rim = contour(0)
        g.fill(rim.offsetBy(dx:0,dy:0.85),with:.color(.black.opacity(0.27)))
        g.fill(rim,with:.color(dark))
        let enamel = contour(0.41)
        g.fill(enamel.offsetBy(dx:0,dy:-0.28),with:.color(paint))
        g.stroke(contour(0.94).offsetBy(dx:-0.18,dy:-0.46),with:.color(.white.opacity(0.29)),lineWidth:0.74)
    }
}
