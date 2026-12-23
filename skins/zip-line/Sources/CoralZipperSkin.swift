import DockMagicKit
import SwiftUI

struct CoralZipperSkin: DockSkin {
    let id = "coral-zipper"
    let name = "Coral Zipper"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0xfffaf0), secondaryText: ink(0xded9d3), separator: ink(0x787c80))
    }
    func background(_ c: SkinContext) -> some View { Pouch(c: c) }
}

private func ink(_ hex: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255,
          blue: Double(hex & 255)/255, opacity: opacity)
}

private func rounded(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: r, cornerRadius: radius, style: .circular)
}

private func shaded(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map { ink($0) }), startPoint: a, endPoint: b)
}

private func line(_ a: CGPoint, _ b: CGPoint) -> Path {
    var p = Path()
    p.move(to: a)
    p.addLine(to: b)
    return p
}

private struct Pouch: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let side = c.edge != .bottom
        let still = reduced || c.isPreview || !c.dockVisible
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                shell(&g, size, side)
                if let r = c.addButton { seat(&g, r, c.hoveredControl == .add, c.pressedControl == .add) }
                if let r = c.settingsButton { seat(&g, r, c.hoveredControl == .settings, c.pressedControl == .settings) }
                if let r = c.pinButton { seat(&g, r, c.hoveredControl == .pin, c.pressedControl == .pin) }
            }
            .frame(width: c.size.width, height: c.size.height)
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let active = c.hoveredIndex == i || down
                let travel: Double = active ? (c.isPreview ? 0.79 : 1) : 0
                let compression: Double = down ? 1 : 0
                let route = Coil(rect: r, vertical: side, number: i)
                if c.dockVisible || c.isPreview {
                    ZStack {
                        PanelCloth(coil: route)
                        Pocket(coil: route, travel: travel, pressure: compression)
                            .animation(still ? nil : .easeInOut(duration: 0.19), value: compression)
                            .animation(still ? nil : .timingCurve(0.28, 0.08, 0.31, 1, duration: active ? 1.32 : 1.09),
                                       value: travel)
                    }
                        .zIndex(active ? 1 : 0)
                        .frame(width: r.width+24, height: r.height+24)
                        .offset(x: r.minX-12, y: r.minY-12)
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }

    private func shell(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool) {
        let w = side ? size.height : size.width
        let h = side ? size.width : size.height
        g.drawLayer { ctx in
            if side {
                ctx.translateBy(x: h, y: 0)
                ctx.rotate(by: .degrees(90))
            }
            let end = min(h * 0.13, side ? 5.2 : 8.8)
            for flip in [false, true] {
                var loop = ctx
                if flip { loop.translateBy(x: w, y: 0); loop.scaleBy(x: -1, y: 1) }
                let band = CGRect(x: 0.55, y: h*0.23, width: end + 12, height: h*0.54)
                var strap = rounded(band, 4)
                let slot = CGRect(x:end*0.56,y:h*0.32,width:end*0.73,height:h*0.36)
                strap.addPath(rounded(slot,1.8))
                loop.fill(strap, with: shaded([0x15161a,0x80848a,0x35383e,0x101217,0x07080a],
                                               .init(x: 0, y: 0), .init(x: end+2, y: 0)),style:FillStyle(eoFill:true))
                loop.stroke(strap, with: .color(ink(0x000000)), lineWidth: 1)
                loop.clip(to:strap, style:FillStyle(eoFill:true))
                for y in stride(from: band.minY+2, through: band.maxY-2, by: 1.75) {
                    loop.stroke(line(.init(x: 1.6,y:y), .init(x:end+3,y:y)),with:.color(.black.opacity(0.5)),lineWidth:0.7)
                }
            }
            let base = CGRect(x: end, y: 0.4, width: w-2*end, height: h-0.8)
            let radius = min(h*0.24, 18)
            let body = rounded(base, radius)
            ctx.fill(body, with: shaded([0x60636a,0x3e4146,0x303338,0x2a2d32,0x3a3d42,0x121318],
                                        .zero, .init(x: 0,y:h)))
            ctx.stroke(body, with:.color(ink(0x030406)),lineWidth:0.8)
            ctx.clip(to: body)
            // Fine bias weave on the outer fabric. The tape is pressed flat over it.
            var weave = Path()
            for x in stride(from: -h, to: w, by: 2.25) {
                weave.move(to:.init(x:x,y:0))
                weave.addLine(to:.init(x:x+h*0.66,y:h))
            }
            ctx.stroke(weave, with:.color(.white.opacity(0.12)),lineWidth:0.65)
            for inset: CGFloat in [1.35, 3.9] {
                let seam = rounded(base.insetBy(dx:inset,dy:inset), radius-inset)
                ctx.stroke(seam,with:.color(.black.opacity(0.75)),lineWidth:1.6)
                ctx.stroke(seam.offsetBy(dx:0,dy:-0.65),with:.color(.white.opacity(0.24)),lineWidth:0.8)
            }
            for flip in [false,true] {
                var strip = ctx
                if flip { strip.translateBy(x:w,y:0); strip.scaleBy(x:-1,y:1) }
                let endTab = CGRect(x:end, y:h*0.237, width:side ? 5 : 4, height:h*0.526)
                strip.fill(rounded(endTab,1),with:shaded([0x373b41,0x15161a,0x08090a],.init(x:end,y:0),.init(x:endTab.maxX,y:0)))
                strip.stroke(line(.init(x:endTab.midX,y:endTab.minY+1),.init(x:endTab.midX,y:endTab.maxY-1)),
                             with:.color(.white.opacity(0.38)),style:.init(lineWidth:1,dash:[2,1]))
            }
            // Flat binding runs across the pouch and into the corners of each pocket.
            for r in c.tiles {
                let a = side ? r.minY : r.minX
                let b = side ? r.maxY : r.maxX
                let inset = side ? 10.0 : 10.5
                for (x,d) in [(a,1.0),(b,-1.0)] {
                    for (y,v) in [(0.0,1.0),(h,-1.0)] {
                        let seam = line(.init(x:x-d*1.6,y:y),.init(x:x+d*inset,y:y+v*inset*1.6))
                        ctx.stroke(seam,with:.color(ink(0x08090b)),lineWidth:6)
                        ctx.stroke(seam,with:.color(ink(0x494c51)),lineWidth:4.2)
                        ctx.stroke(seam,with:.color(ink(0x1e2025)),lineWidth:3)
                    }
                }
            }
        }
    }

    private func seat(_ g: inout GraphicsContext, _ r: CGRect, _ hot: Bool, _ down: Bool) {
        let radius = min(r.width,r.height) * 0.41
        let lip = rounded(r.insetBy(dx:-0.7,dy:-0.7),radius)
        g.fill(lip,with:shaded([0x07080a,0x15171c,0x474950], .init(x:r.midX,y:r.minY), .init(x:r.midX,y:r.maxY)))
        g.stroke(lip,with:.color(ink(0x050608)),lineWidth:1.3)
        let face = rounded(r.insetBy(dx:1.2,dy:1.2), radius-1.5)
        g.fill(face,with:shaded(down ? [0x090a0c,0x30171a] : [0x292c31,0x101216], .init(x:r.midX,y:r.minY),.init(x:r.midX,y:r.maxY)))
        g.stroke(face,with:.color(hot || down ? ink(0xff6659) : .white.opacity(0.16)),lineWidth:down ? 2.4 : 1)
    }
}

// Distance along the coil starts on the top tangent and increases clockwise.
struct ToothSite {
    let point: CGPoint
    let angle: Double
    func offset(_ along: Double, _ inward: Double) -> CGPoint {
        .init(x: point.x + along*cos(angle) - inward*sin(angle),
              y: point.y + along*sin(angle) + inward*cos(angle))
    }
}

struct Coil {
    let rect: CGRect
    let vertical: Bool
    let number: Int
    let scale, radius, across, down, arc, length, start, finish, pitch: Double
    let count: Int
    let wide: Bool

    init(rect tile: CGRect, vertical: Bool, number: Int) {
        self.vertical = vertical
        self.number = number
        let factor = min(1.07,max(0.58,min(tile.height,tile.width)/62))
        scale = factor * (vertical ? 1.12 : 1.08)
        wide = !vertical && tile.width > tile.height*1.3
        let dx = vertical ? 2.95*scale : (wide ? -1.12 : 0.45)*scale
        let dy = vertical ? 3.48*scale : (wide ? 3.58 : 1.80)*scale
        rect = tile.insetBy(dx:dx,dy:dy)
        radius = min(min(rect.width,rect.height)*0.27, (vertical ? 10.3 : 9.8)*scale)
        across = rect.width-2*radius
        down = rect.height-2*radius
        arc = .pi*radius/2
        length = 2*(across+down)+4*arc
        start = min(across*0.49,(11.8+Double(number % 3)*1.2)*scale)
        finish = across+arc+down*0.72
        let nominal = (5.65+0.19*sin(Double(number)*4.7))*scale
        count = max(16,Int((length/nominal).rounded()))
        pitch = length/Double(count)
    }

    var tapeX: Double { breadth(.pi/2)*(wide ? 3.35 : 4.15) }
    var tapeY: Double { scale*4.35 }
    var face: Path {
        rounded(rect.insetBy(dx:tapeX,dy:tapeY), radius*0.66)
    }

    func at(_ distance: Double) -> ToothSite {
        let s = distance - floor(distance/length)*length
        let half = length*0.5
        let d = s < half ? s : s-half
        let a = rect.minX+radius
        let b = rect.minY+radius
        let p: CGPoint
        let turn: Double
        if d < across {
            turn = 0
            p = .init(x:a+d,y:rect.minY)
        } else if d < across+arc {
            turn = (d-across)/radius
            p = .init(x:a+across+radius*sin(turn),y:b-radius*cos(turn))
        } else if d < across+arc+down {
            turn = .pi/2
            p = .init(x:rect.maxX,y:b+d-across-arc)
        } else {
            turn = .pi/2 + (d-across-arc-down)/radius
            p = .init(x:a+across+radius*sin(turn),y:b+down-radius*cos(turn))
        }
        if s < half { return ToothSite(point:p, angle:turn) }
        return ToothSite(point:.init(x:2*rect.midX-p.x,y:2*rect.midY-p.y),angle:turn + .pi)
    }

    func slider(_ t: Double) -> Double {
        // Spend enough of the travel on the return at the side even on very long panels.
        let fraction = (across+arc-start)/(finish-start)
        let split = min(0.60, fraction)
        if t < split {
            let u = t/split
            let ratio = split*(finish-across-arc)/((1-split)*(across+arc-start))
            return start+(across+arc-start)*(u+(1-ratio)*u*u*(1-u))
        }
        return across+arc+(finish-across-arc)*(t-split)/(1-split)
    }

    func head(_ travel: Double, _ pressure: Double) -> Double {
        slider(travel) + down*0.26*pressure*travel
    }

    // The slider follows the tangent. Foreshorten the hinged pull through the bend.
    func hardware(_ s: Double, _ pressure: Double) -> (nose: ToothSite, tab: ToothSite, span: Double, width: Double) {
        let nose = at(s)
        let approach = max(0, min(1,(s-across+scale*10)/(scale*10)))
        let exit = max(0,min(1,(s-across-arc)/(scale*18)))
        let bend = approach*(1-exit)
        let span = scale*(1.12-0.45*bend-0.21*pressure)
        let tail = at(s-16*span)
        let turn = atan2(nose.point.y-tail.point.y,nose.point.x-tail.point.x)
        let tilt = max(0,1-(s-start)/(10*scale))*(0.018+sin(Double(number)*4.6+0.8)*0.107)
        let width = breadth(nose.angle)*(1-0.18*pressure)*(1.08-0.14*bend)*(1 - (vertical ? 0.135 : 0)*pow(sin(nose.angle),2))
        return (nose, ToothSite(point:nose.point,angle:turn+tilt),span,width)
    }

    func opening(_ s: Double, _ head: Double) -> Double {
        let u = min(1,max(0,min(s-start+6*scale,head-s)/(12*scale)))
        let raised = min(1,max(0,(head-start)/(8*scale)))
        return raised*u*u*(3-2*u)
    }

    func separation(_ s: Double, _ head: Double, _ pressure: Double, _ angle: Double) -> Double {
        let full = 3.28+pressure*0.65
        let room = vertical ? 3.31-1.27*pow(sin(angle),2) : (wide ? full : 3.05)
        return opening(s,head)*min(full,room)
    }

    func breadth(_ angle: Double) -> Double {
        scale * (1 - (vertical ? 0 : (wide ? 0.38 : 0.175))*pow(sin(angle),2))
    }
}

// Keep the weave, tape and static shadows out of the animated canvas.
private struct PanelCloth: View {
    let coil: Coil

    var body: some View {
        Canvas { g, size in
            g.translateBy(x:size.width/2-coil.rect.midX,y:size.height/2-coil.rect.midY)
            fabric(&g)
        }
    }

    private func fabric(_ g: inout GraphicsContext) {
        let r = coil.rect
        let k = coil.scale
        let a = CGPoint(x:r.midX,y:r.minY)
        let b = CGPoint(x:r.midX,y:r.maxY)
        let base = rounded(r,coil.radius)
        let dx = coil.tapeX
        let dy = coil.tapeY
        let border = rounded(r.insetBy(dx:-dx,dy:-dy),coil.radius+dy)
        g.fill(border,with:shaded([0x1c1e22,0x0c0d11,0x13161a],a,b))
        g.stroke(border.offsetBy(dx:0,dy:k*0.8),with:.color(.white.opacity(0.17)),lineWidth:1.25*k)
        g.stroke(border,with:.color(.black.opacity(0.83)),lineWidth:1.05*k)
        g.fill(base, with:shaded([0x121316,0x24262b,0x191b1e,0x15171a,0x0b0c0f],a,b))
        let face = coil.face
        let tape = rounded(r.insetBy(dx:dx+(coil.wide ? 0 : k*1.4),dy:dy+k*1.4),coil.radius*0.55)
        g.stroke(tape,with:.color(.black.opacity(0.50)),lineWidth:k*1.9)
        g.stroke(tape.offsetBy(dx:0,dy:k*0.8),with:.color(.white.opacity(0.09)),lineWidth:k*0.7)
        g.stroke(face,with:shaded([0x45484e,0x1a1b1d,0x111215,0x4b4d52],a,b), lineWidth:k*2.5)
        g.stroke(face,with:.color(ink(0x07080a)),lineWidth:k*1.05)
        g.drawLayer { cloth in
            cloth.clip(to:face)
            var twill = Path()
            let skew = 0.43 + sin(Double(coil.number)*13)*0.12
            for x in stride(from:r.minX-r.height,to:r.maxX,by:1.9) {
                twill.move(to:.init(x:x,y:r.minY))
                twill.addLine(to:.init(x:x+r.height*skew,y:r.maxY))
            }
            cloth.stroke(twill,with:.color(.white.opacity(0.035)),lineWidth:0.7)
        }
        g.stroke(base,with:.color(ink(0x020304)),lineWidth:k*(coil.wide ? 3.65 : 5.75))
    }
}

private struct Pocket: View, Animatable {
    let coil: Coil
    var travel: Double
    var pressure: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { .init(travel,pressure) }
        set { travel = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, size in
            g.translateBy(x:size.width/2-coil.rect.midX,y:size.height/2-coil.rect.midY)
            let head = coil.head(travel,pressure)
            if pressure > 0 {
                g.fill(coil.face,with:.color(.black.opacity(0.42*pressure)))
            }
            if travel > 0 { lining(&g, head) }
            teeth(&g,head)
            pull(&g,head)
        }
    }

    private func lining(_ g: inout GraphicsContext, _ head: Double) {
        let k = coil.scale
        let start = coil.start-6*k
        let steps = max(2,Int(ceil((head-start)/(1.7*k))))
        var upper = [CGPoint]()
        var lower = [CGPoint]()
        var shine = Path()
        for i in 0...steps {
            let s = start+(head-start)*Double(i)/Double(steps)
            let site = coil.at(s)
            let width = (coil.separation(s,head,pressure,site.angle)+0.10)*coil.breadth(site.angle)
            upper.append(site.offset(0,-width))
            lower.append(site.offset(0,width))
            let light = site.offset(0,-width*0.22)
            if i == 0 { shine.move(to:light) } else { shine.addLine(to:light) }
        }
        var ribbon = Path()
        ribbon.addLines(upper+lower.reversed())
        ribbon.closeSubpath()
        let halo = StrokeStyle(lineWidth:k*(coil.vertical ? 3.6 : 4.6),lineJoin:.round)
        g.stroke(ribbon,with:.color(ink(0xff3529,0.22)),style:halo)
        g.fill(ribbon,with:shaded([0xff231c,0xff6a58,0xff4334,0xff7b62,0xff3024],coil.at(start).point,coil.at(head).point))
        g.stroke(shine,with:.color(ink(0xffddaa,0.76)),lineWidth:k*(1.25+pressure))
    }

    private func teeth(_ g: inout GraphicsContext, _ head: Double) {
        // Each half of the coil has a broad root and a narrower return bend.
        // Offset the two rows by half a pitch so the bends mesh when closed.
        let k = coil.scale
        for bank in [1.0,-1.0] {
            var bodies = Path()
            var facets = Path()
            var glints = Path()
            for i in 0..<coil.count {
                let s = (Double(i)+(bank < 0 ? 0.5 : 0))*coil.pitch
                let site = coil.at(s)
                let w = coil.breadth(site.angle)
                let spread = coil.separation(s,head,pressure,site.angle)
                let bend = sin(2*site.angle)
                let pitch = coil.pitch*(1-bank*0.18*abs(bend))
                func point(_ x:Double, _ y:Double) -> CGPoint {
                    site.offset(x*pitch, bank*w*(y+spread))
                }
                bodies.move(to:point(-0.36,2.55))
                bodies.addLine(to:point(0.36,2.55))
                bodies.addLine(to:point(0.35,1))
                bodies.addLine(to:point(0.195,0.68))
                bodies.addLine(to:point(0.195,-0.64))
                bodies.addQuadCurve(to:point(-0.195,-0.64),control:point(0,-1.1))
                bodies.addLine(to:point(-0.195,0.68))
                bodies.addLine(to:point(-0.35,1))
                bodies.closeSubpath()
                facets.move(to:point(-0.254,2.27))
                facets.addLine(to:point(0.17,2.27))
                facets.addLine(to:point(0.13,-0.32))
                facets.addLine(to:point(-0.13,-0.32))
                facets.closeSubpath()
                glints.move(to:point(-0.17,2.17))
                glints.addLine(to:point(-0.12,0.0))
            }
            let lit = bank > 0
            g.stroke(bodies,with:.color(.black.opacity(0.9)),lineWidth:0.74*k)
            g.fill(bodies,with:.color(ink(lit ? 0x505359 : 0x383c42)))
            g.fill(facets,with:.color(ink(lit ? 0x878b92 : 0x676a70)))
            g.stroke(glints,with:.color(.white.opacity(lit ? 0.39 : 0.34)),lineWidth:0.73*k)
        }
    }

    private func pull(_ g: inout GraphicsContext, _ head: Double) {
        let part = coil.hardware(head,pressure)
        var mount = g
        mount.translateBy(x:part.nose.point.x,y:part.nose.point.y)
        var metal = mount
        mount.rotate(by:.radians(part.nose.angle))
        mount.scaleBy(x:min(coil.scale,part.span*1.25), y:part.width)
        metal.rotate(by:.radians(part.tab.angle))
        metal.scaleBy(x:part.span,y:part.width)
        let slider = rounded(CGRect(x:-4.8,y:-4.55,width:10.2,height:9.1),3.2)
        let tab = rounded(CGRect(x:-17.7,y:-3.55,width:18.8,height:7.1),2.3)
        let hole = rounded(CGRect(x:-15.65,y:-1.82,width:6.7,height:3.64),1)
        var cut = tab
        cut.addPath(hole)
        let top = CGPoint(x:-6,y:-4)
        let bottom = CGPoint(x:-5,y:4)
        mount.stroke(slider.offsetBy(dx:0.4,dy:0.8),with:.color(.black.opacity(0.76)),lineWidth:1.65)
        mount.fill(slider,with:shaded([0xe4ebee,0x767d86,0x262a31,0x858b92],top,bottom))
        mount.stroke(slider,with:.color(.black),lineWidth:0.75)
        metal.stroke(tab.offsetBy(dx:0.2,dy:0.7),with:.color(.black.opacity(0.74)),lineWidth:1.65)
        metal.fill(hole,with:.color(ink(0x090a0c)))
        metal.fill(cut,with:shaded([0xe4e9f3,0x656e79,0x99a1ac,0x383e46],top,bottom),style:FillStyle(eoFill:true))
        metal.stroke(cut,with:shaded([0xf6f8ff,0x969ba4,0x222731],top,bottom),lineWidth:0.8)
        let boss = rounded(CGRect(x:-4.5,y:-1.95,width:7.4,height:3.9),1.4)
        mount.stroke(boss,with:.color(.black),lineWidth:1.6)
        mount.fill(boss,with:shaded([0x9299a2,0xe3e5e9,0x555c65,0x171b22],.init(x:0,y:-2),.init(x:0,y:2)))
    }
}
