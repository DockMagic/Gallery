import DockMagicKit
import SwiftUI

struct DiffractionSlideSkin: DockSkin {
    let id = "diffraction-slide"
    let name = "Diffraction Slide"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .black,
                   secondaryText: Color(white: 0.16), separator: Color(white: 0.32))
    }
    func background(_ c: SkinContext) -> some View { Bench(c: c) }
}

private typealias G = GraphicsContext
private typealias P = CGPoint
private typealias R = CGRect

private func cut(_ r: R, _ d: CGFloat) -> Path {
    let a = r.minX, b = r.maxX, h = r.minY, k = r.maxY
    let s = min(d, r.width/2, r.height/2)
    var p = Path()
    p.addLines([P(x:a+s,y:h),P(x:b-s,y:h),P(x:b,y:h+s),P(x:b,y:k-s),
                P(x:b-s,y:k),P(x:a+s,y:k),P(x:a,y:k-s),P(x:a,y:h+s)])
    p.closeSubpath()
    return p
}
private let steel = Color(red:0.37,green:0.42,blue:0.51)
private let pearl: [Color] = [
    Color(red:0.79,green:0.83,blue:0.89),
    Color(red:0.98,green:0.92,blue:0.96), .white,
    Color(red:0.85,green:0.95,blue:0.93),
    Color(red:0.82,green:0.88,blue:0.98), .white,
    Color(red:0.81,green:0.84,blue:0.90)
]
private let ice = Color(red:0.84,green:0.89,blue:0.94)
private let spectrum: [Color] = [
    Color(red:0.46,green:0.08,blue:1), .blue, .cyan,
    Color(red:0.03,green:0.84,blue:0.5), .yellow, .orange, .red
]
private func wash(_ g: inout G, _ p: Path, _ colors: [Color], _ a: P, _ b: P) {
    g.fill(p,with:.linearGradient(Gradient(colors:colors), startPoint:a,endPoint:b))
}
private func ruled(_ g: inout G, _ r: R, _ pitch: CGFloat, _ skew: CGFloat) {
    var lines = Path()
    for x in stride(from:r.minX-abs(skew),through:r.maxX+abs(skew),by:pitch) {
        lines.move(to:P(x:x,y:r.minY))
        lines.addLine(to:P(x:x+skew,y:r.maxY))
    }
    g.stroke(lines,with:.color(steel.opacity(0.29)),lineWidth:0.72)
    lines = lines.offsetBy(dx:pitch/2,dy:0)
    g.stroke(lines,with:.color(.white.opacity(0.74)),lineWidth:0.55)
}

struct Slide {
    let slot: CGRect
    let breadth: CGFloat
    let side: Bool
    var before: CGFloat = 2.8
    var after: CGFloat = 2.8
    var compact: Bool { slot.width < breadth * (side ? 0.81 : 1.2) }
    var rail: CGFloat { side ? min(max(4.6,(breadth-46)/2),breadth*0.10) : breadth*(compact ? 0.15 : 0.185) }
    var outer: CGRect {
        CGRect(x:slot.minX-before,y:0.6,
               width:slot.width+before+after,height:breadth-1.2)
    }
    var face: CGRect {
        let inset: CGFloat = side ? (compact ? 0 : min(5,slot.width*0.069)) : -1
        return CGRect(x:slot.minX+inset,y:rail,
               width:slot.width-2*inset,height:breadth-2*rail)
    }
    func glass(_ extra: CGFloat) -> Path {
        let p = cut(face.insetBy(dx:-extra,dy:-extra),(side ? 9 : 6)+extra)
        guard compact else { return p }
        let radius = min(23,breadth/2-1)+extra
        var relief = Path()
        for i in 0..<48 {
            let angle = CGFloat(i)*CGFloat.pi/24
            let point = CGPoint(x:face.midX+radius*cos(angle),y:face.midY+radius*sin(angle))
            if i == 0 { relief.move(to:point) } else { relief.addLine(to:point) }
        }
        relief.closeSubpath()
        return p.union(relief)
    }
    func aperture(_ progress: CGFloat,_ press: CGFloat) -> CGFloat {
        min(1,progress/0.768)*(1-0.52*press)
    }
    var reach: CGFloat { outer.width*0.45 }
    // Project the rotating rays onto the outside of the mount.
    func direction(_ order: CGFloat,open: CGFloat,tilt: CGFloat) -> CGFloat {
        (order*14*open+25*tilt)*CGFloat.pi/180
    }
    func tip(_ order: CGFloat, open: CGFloat, tilt: CGFloat) -> CGFloat {
        let angle = direction(order,open:open,tilt:tilt)
        return sin(angle)*reach*1.12
    }
}

private struct Bench: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var bar: R { R(x:0,y:0,width:side ? c.size.height:c.size.width,height:side ? c.size.width:c.size.height) }
    func local(_ r: R) -> R {
        side ? R(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    func orient(_ g: inout G) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        g.clip(to:cut(bar,bar.height*0.19))
    }
    func plate(_ i: Int) -> Slide {
        let rect = local(c.tiles[i])
        let left = i > 0 ? (rect.minX-local(c.tiles[i-1]).maxX)/2 : 3
        let right = i+1 < c.tiles.count ? (local(c.tiles[i+1]).minX-rect.maxX)/2 : 2
        return Slide(slot:rect,breadth:bar.height,side:side,before:max(0,min(6,left)),after:max(0,min(6,right)))
    }
    var body: some View {
        ZStack {
            Canvas { g,_ in
                orient(&g)
                let h = bar.height
                wash(&g,Path(bar),pearl,.zero,P(x:0,y:h))
                var x: CGFloat = -24
                var i = 0
                while x < bar.width {
                    let w: CGFloat = [37,63,24,51,82,43,29][i%7]
                    wash(&g,Path(bar),[.clear,pearl[1].opacity(0.46),.white.opacity(0.67),pearl[3].opacity(0.54),.clear],
                         P(x:x,y:0),P(x:x+w,y:w*0.36))
                    x += w
                    i += 1
                }
                ruled(&g,bar,2.1,-h*0.08)
                for button in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                    let r = local(button)
                    let d = min(r.width,r.height)-0.5
                    let seat = R(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d)
                    wash(&g,cut(seat,d*0.29),[steel.opacity(0.45),.white,steel.opacity(0.36)],seat.origin,P(x:seat.midX,y:seat.maxY))
                    g.fill(cut(seat.insetBy(dx:1.3,dy:1.3),d*0.24),with:.color(.white.opacity(0.60)))
                }
                for i in c.tiles.indices { mount(&g,plate(i),i) }
            }
            DMAnimation(c, fps: 12) { t in
                Canvas { g,_ in
                    orient(&g)
                    let w = min(bar.width*0.56,360)
                    let phase = (t/48).truncatingRemainder(dividingBy:1)
                    let x = (bar.width+1.4*w)*phase-1.28*w
                    g.opacity = 0.115
                    wash(&g,Path(bar),[.clear]+spectrum+[.clear],P(x:x,y:0),P(x:x+w,y:w*0.4))
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let slide = plate(i)
                let pressed = c.pressedIndex == i
                let hot = c.hoveredIndex == i || pressed
                let still = reduced || c.isPreview
                Fan(slide:slide, spread:hot ? 1:0, tilt:hot ? (still ? 0.38:1) : -1, squeeze:pressed ? 1:0)
                    .animation(still ? nil:.easeInOut(duration:0.2),value:pressed)
                    .animation(still ? nil:.easeInOut(duration:hot ? 0.9:0.5),value:hot)
                    .clipShape(CutBar())
            }
            Canvas { g,_ in
                orient(&g)
                for i in c.tiles.indices { frost(&g,plate(i)) }
                g.stroke(cut(bar.insetBy(dx:0.9,dy:0.9),bar.height*0.18),with:.color(.white.opacity(0.74)),lineWidth:0.55)
                g.stroke(cut(bar,bar.height*0.19),with:.color(steel.opacity(0.45)),lineWidth:1)
            }
        }
    }
}
private struct CutBar: Shape {
    func path(in rect:R) -> Path { cut(rect,min(rect.height,rect.width)*0.19) }
}
private func mount(_ g: inout G,_ s:Slide,_ index:Int) {
    let r = s.outer
    let card = cut(r.insetBy(dx:0.55,dy:0.45),s.side ? 8 : 6)
    var shadow = g
    shadow.addFilter(.shadow(color:steel.opacity(0.42), radius:1.4, x:0,y:0.8))
    shadow.fill(card,with:.color(.white))
    g.stroke(card,with:.color(steel.opacity(0.24)),lineWidth:0.6)
    // Two grating foils sit outside the white lip of the card.
    var foil = g
    foil.clip(to:card)
    foil.clip(to:s.glass(3.9),options:.inverse)
    let skew: CGFloat = [0.09,-0.06,0.04,-0.1,0.07][index%5]
    for y in [CGFloat.zero,s.breadth-s.rail-3] {
        let strip = R(x:r.minX,y:y,width:r.width,height:s.rail+3)
        var band = foil
        band.clip(to:Path(strip))
        let foilColors = [pearl[0],pearl[1],pearl[4],.white,pearl[3],pearl[0]]
        wash(&band,Path(strip),foilColors,strip.origin,P(x:r.maxX,y:y+skew*r.width))
        let edge = y == 0 ? s.rail-3.9 : s.breadth-s.rail+3.9
        band.fill(Path(R(x:r.minX,y:edge-0.6,width:r.width,height:1.2)),with:.color(steel.opacity(0.22)))
        ruled(&band,strip,2.12+CGFloat(index%3)*0.12,strip.height*skew)
    }
}

private func frost(_ g: inout G,_ s: Slide) {
    let f = s.face
    let pane = s.glass(0)
    let end = P(x:f.maxX,y:f.maxY)
    wash(&g,s.glass(0.85),[steel.opacity(0.67),ice,steel.opacity(0.45)],f.origin,end)
    var glass = g
    glass.clip(to:pane)
    wash(&glass,pane,[ice,Color(red:0.88,green:0.91,blue:0.94),Color(red:0.91,green:0.94,blue:0.95),ice],f.origin,end)
    let sheen = min(f.width*0.7,98)
    wash(&glass,pane,[.clear,.white.opacity(0.20),.white.opacity(0.56),.white.opacity(0.32),.clear],
         P(x:f.midX-sheen*0.73,y:f.minY),P(x:f.midX+sheen*0.27,y:f.minY+sheen*0.52))
    glass.stroke(pane,with:.color(steel.opacity(0.10)),lineWidth:5)
    var grain = Path()
    for (i,r) in [f, R(x:0,y:0,width:f.height,height:f.width)].enumerated() {
        for n in 0..<Int(r.width*2) {
            let u = CGFloat(n)*0.5
            let v = CGFloat((n*37+n*n*11)%103)/42
            for offset in [v,r.height-v] {
                let x = f.minX+(i==0 ? u:offset)
                let y = f.minY+(i==0 ? offset:u)
                grain.addRect(R(x:x,y:y,width:0.6,height:0.6))
            }
        }
    }
    glass.fill(grain,with:.color(.white.opacity(0.52)))
    glass.stroke(pane,with:.color(.white.opacity(0.91)),lineWidth:2)
}

private struct Fan: View, Animatable {
    let slide: Slide
    var spread, tilt, squeeze: CGFloat
    var animatableData: AnimatablePair<CGFloat,AnimatablePair<CGFloat,CGFloat>> {
        get { .init(spread,.init(tilt,squeeze)) }
        set { spread = newValue.first; tilt = newValue.second.first; squeeze = newValue.second.second }
    }
    var body: some View {
        Canvas { g,_ in
            guard spread > 0.001 else { return }
            if slide.side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            let r = slide.outer
            g.clip(to:cut(r,5))
            let open = slide.aperture(spread,squeeze)
            g.clip(to:slide.glass(0.9),options:.inverse)
            for sign: CGFloat in [-1,1] {
                var fan = g
                fan.translateBy(x:r.midX,y:r.midY)
                fan.scaleBy(x:sign,y:sign)
                let h = r.height/2
                fan.translateBy(x:0,y:-h+slide.rail-0.35)
                pencils(&fan,depth:slide.rail-0.35,open:open,scale:1)
                var end = g
                end.translateBy(x:r.midX,y:r.midY)
                end.scaleBy(x:sign,y:sign)
                end.rotate(by:.degrees(90))
                let depth = max(1,(r.width-slide.face.width)/2)
                end.translateBy(x:0,y:-r.width/2+depth)
                pencils(&end,depth:depth,open:open,scale:r.height/r.width)
            }
        }
    }
    private func pencils(_ g: inout G,depth:CGFloat,open:CGFloat,scale:CGFloat) {
        let distance = depth*min(1,spread*2.1)
        for j in spectrum.indices {
            let order = CGFloat(j-3)
            let a = slide.tip(order-0.395,open:open,tilt:tilt)*scale
            let b = slide.tip(order+0.395,open:open,tilt:tilt)*scale
            let angle = slide.direction(order,open:open,tilt:tilt)
            let length = distance*(0.76+0.33*cos(angle))
            let tip = P(x:(a+b)/2,y:-length)
            var ray = Path()
            ray.addLines([.zero,P(x:a,y:-length),P(x:b,y:-length)])
            ray.closeSubpath()
            let color = spectrum[j]
            wash(&g,ray,[color.opacity(0.48),color,color,color.opacity(0.96)],.zero,tip)
        }
    }
}
