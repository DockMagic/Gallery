import DockMagicKit
import SwiftUI

struct CanalReflectionsSkin: DockSkin {
    let id = "canal-reflections"
    let name = "Canal Reflections"
    var shell: SkinShell { SkinShell(cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.white.opacity(0.045), text: Ink(0xfffcf3).color,
                   secondaryText: Ink(0xe3eef4).color, separator: Ink(0x95b5c5).color)
    }

    func background(_ c: SkinContext) -> some View {
        let controls = [c.separator, c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }
        let runs = Reach.plan(size: c.size, side: c.edge != .bottom, tiles: c.tiles,
                              controls: controls, focus: c.pressedIndex ?? c.hoveredIndex)
        let ends = Reach.scenery(size: c.size, side: c.edge != .bottom, streets: runs)
        return ZStack {
            TimelineView(.periodic(from: .now, by: 60)) { clock in
                let local = Calendar.current.dateComponents([.hour,.minute], from: clock.date)
                let light = Daylight.at(Double(local.hour ?? 12) + Double(local.minute ?? 0)/60)
                Canvas { g, size in
                    g.box(0, 0, size.width, size.height, Ink(0x112337).color)
                    for street in runs { street.draw(&g, light, c.pressedIndex != nil) }
                    for end in ends { end.draw(&g, light, false) }
                }
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in
                    for end in ends { end.reflect(&g, time, 0, 0) }
                    for (row, street) in runs.enumerated() {
                        street.reflect(&g, time, row, runs.count)
                    }
                }
            }
            Canvas { g, _ in
                // Shade only the glyph footprints. Reflections remain visible around them.
                if let line = c.separator {
                    g.fill(Path(roundedRect: line.insetBy(dx: -1, dy: -1), cornerRadius: 2),
                           with: .color(ink.opacity(0.55)))
                }
                for (key, frame) in [(SkinControl.add, c.addButton), (.settings, c.settingsButton), (.pin, c.pinButton)] {
                    guard let r = frame else { continue }
                    let p = Path(roundedRect: r, cornerRadius: min(r.width, r.height)*0.38)
                    g.fill(p, with: .color(ink.opacity(0.64)))
                    if c.hoveredControl == key || c.pressedControl == key {
                        g.fill(p, with: .color(gold.opacity(c.pressedControl == key ? 0.28 : 0.16)))
                        g.stroke(p, with: .color(gold.opacity(0.75)), lineWidth: 1)
                    }
                }
                for r in c.tiles {
                    let compact = c.edge != .bottom || r.width < 1.22*c.size.height
                    let shade = Gradient(stops: [
                        .init(color: ink.opacity(compact ? 0.25 : 0.1), location: 0),
                        .init(color: ink.opacity(compact ? 0.58 : 0.46), location: 0.23),
                        .init(color: ink.opacity(compact ? 0.55 : 0.43), location: 0.68),
                        .init(color: ink.opacity(compact ? 0.57 : 0.43), location: 0.84),
                        .init(color: ink.opacity(0.06), location: 1)
                    ])
                    let inset: CGFloat = c.edge == .bottom ? 1.6 : 3.1
                    g.fill(Path(roundedRect: r.insetBy(dx: inset, dy: 0), cornerRadius: 4),
                           with: .linearGradient(shade, startPoint: CGPoint(x:r.midX,y:r.minY),
                                                 endPoint: CGPoint(x:r.midX,y:r.maxY)))
                }
            }
        }
    }
}

private let gold = Ink(0xffcf71).color
private let ink = Ink(0x071426).color

extension GraphicsContext {
    mutating func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
    }

    mutating func wash(_ rect: CGRect, _ a: Color, _ b: Color) {
        fill(Path(rect), with: .linearGradient(Gradient(colors: [a,b]),
             startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX,y: rect.maxY)))
    }

    mutating func aura(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ intensity: Double) {
        fill(Path(ellipseIn: CGRect(x: x-r,y: y-r,width: r*2,height: r*2)),
             with: .radialGradient(Gradient(colors: [gold.opacity(intensity), gold.opacity(0)]),
             center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
    }
}

extension House {
    func draw(_ g: inout GraphicsContext, _ s: Reach, _ pressed: Bool) {
        let top = apex(s.rect)
        let base = s.quay
        let rise = heightOfRoof(s.rect)
        let eave = top + rise
        let x0 = x+0.35, x1 = x+width-0.35
        func point(_ u: Double, _ v: Double) -> CGPoint {
            CGPoint(x: x0+(x1-x0)*u, y: top+rise*v)
        }
        var roof = Path()
        roof.move(to: point(0,1))
        switch gable {
        case 0:
            roof.addLine(to: point(0.5,0))
            roof.addLine(to: point(1,1))
        case 1:
            for (u,v) in [(0.0,0.77),(0.16,0.77),(0.16,0.5),(0.31,0.5),(0.31,0.21),
                          (0.42,0.21),(0.42,0.0),(0.58,0.0),(0.58,0.21),(0.69,0.21),
                          (0.69,0.5),(0.84,0.5),(0.84,0.77),(1.0,0.77),(1.0,1.0)] {
                roof.addLine(to: point(u,v))
            }
        case 2:
            roof.addCurve(to: point(0.31,0.28), control1: point(0.33,0.98), control2: point(0.22,0.56))
            roof.addCurve(to: point(0.69,0.28), control1: point(0.34,-0.09), control2: point(0.66,-0.09))
            roof.addCurve(to: point(1,1), control1: point(0.78,0.56), control2: point(0.67,0.98))
        default:
            roof.addLine(to: point(0.24,0.92))
            roof.addLine(to: point(0.24,0.32))
            roof.addLine(to: point(0.5,0))
            roof.addLine(to: point(0.76,0.32))
            roof.addLine(to: point(0.76,0.92))
            roof.addLine(to: point(1,1))
        }
        var face = roof
        face.addLine(to: CGPoint(x: x1,y: base))
        face.addLine(to: CGPoint(x: x0,y: base))
        face.closeSubpath()
        let hue = wall.mix(Ink(0x9e5521), lit ? (pressed ? 0.45 : 0.29) : 0)
        if gable == 0 && width >= 15 {
            g.box(x+width*0.75, top+rise*0.24, width*0.13, rise*0.65, hue.color)
        }
        g.fill(face, with: .linearGradient(Gradient(colors: [hue.color,hue.mix(Ink(0x071727),0.35).color]),
               startPoint: point(0,0), endPoint: CGPoint(x: x,y: base)))
        g.stroke(roof, with: .color(active ? gold.opacity(lit ? 1.0 : 0.88) : paint.color.opacity(0.82)),
                 style: StrokeStyle(lineWidth: active ? 1.7 : 1.15, lineJoin: .round))
        g.box(x0, eave, x1-x0, 1, paint.color.opacity(0.24))
        if distant {
            let w = min(4.5, width * 0.22)
            let h = (base - eave) * 0.57
            if h >= 3 {
                for u in [0.3,0.7] {
                    g.box(x + u * width - w/2, eave + (base-eave)*0.22, w, h, ink.opacity(0.56))
                }
            }
            return
        }
        let attic = min(rise*0.36, width*0.21)
        if attic >= 2.6 {
            let r = CGRect(x: mid-attic/2,y: eave-rise*0.48-attic/2,width: attic,height: attic)
            g.fill(Path(ellipseIn: r), with: .color(lit ? gold.opacity(0.9) : ink.opacity(0.63)))
        }
        let storey = (base-eave)*0.5
        let pane = narrow ? min(4,width*0.4) : min(width*0.2, storey*0.56)
        guard pane >= 2.1 else { return }
        let window = lit ? gold.opacity(pressed ? 0.93 : 0.8) : ink.opacity(narrow ? 0.91 : 0.55)
        var windows = Path(), sills = Path()
        for level in 0...1 {
            let y = eave + (CGFloat(level)+0.21)*storey
            for column in (narrow ? [0.0] : [-1.0,1.0]) {
                let cx = mid + width*column*0.213
                let door = level == 1 && (narrow || column == (index % 2 == 0 ? 1 : -1))
                let rect = CGRect(x: cx-pane/2, y: y, width: pane, height: storey*(door ? 0.79 : 0.58))
                windows.addRect(rect)
                if !door {
                    sills.addRect(CGRect(x: rect.minX-0.6,y: rect.maxY,width: pane+1.2,height: 0.9))
                }
                if lit { g.aura(cx,rect.midY,pane*1.45,0.18) }
            }
        }
        g.fill(windows, with: .color(window))
        g.fill(sills, with: .color(narrow ? Ink(0xf3d8aa).color : (lit ? gold : paint.color).opacity(0.36)))
    }
}

extension Reach {
    func draw(_ g: inout GraphicsContext, _ light: Daylight, _ pressed: Bool) {
        if backdrop && side && houses.isEmpty {
            g.wash(rect, light.zenith.mix(Ink(0x071426),0.6).color, light.zenith.color)
            return
        }
        g.wash(rect,light.zenith.color,light.horizon.color)
        for house in houses { house.draw(&g,self,pressed) }
        let pool = CGRect(x: rect.minX, y: quay,width: rect.width, height: water)
        g.wash(pool,light.water.color,light.deep.color)
        g.box(rect.minX,quay-1.3,rect.width,1.7,ink)
        for house in houses where house.active {
            g.box(house.x,quay-1,house.width,1.1,gold.opacity(0.45))
        }
        let lit = houses.filter { $0.active }
        if let left = lit.first, let right = lit.last {
            let x0 = max(rect.minX+1, left.x+0.7)
            let x1 = min(rect.maxX-1, right.x+right.width-0.7)
            let bottom = rect.maxY-1.25
            func eave(_ h: House) -> CGFloat {
                h.apex(rect) + h.heightOfRoof(rect)
            }
            var frame = Path()
            frame.move(to: CGPoint(x:x0,y:eave(left)))
            frame.addLine(to: CGPoint(x:x0,y:bottom-3))
            frame.addQuadCurve(to: CGPoint(x:x0+3,y:bottom), control: CGPoint(x:x0,y:bottom))
            frame.addLine(to: CGPoint(x:x1-3,y:bottom))
            frame.addQuadCurve(to: CGPoint(x:x1,y:bottom-3), control: CGPoint(x:x1,y:bottom))
            frame.addLine(to: CGPoint(x:x1,y:eave(right)))
            g.stroke(frame,with:.color(gold.opacity(0.85)),lineWidth:1.65)
        }
        for x in lamps { lantern(&g, x, light.lamps) }
    }

    func lantern(_ context: inout GraphicsContext, _ x: CGFloat, _ brightness: Double) {
        var g = context
        g.clip(to: Path(rect))
        g.translateBy(x: x, y: quay)
        g.scaleBy(x: lampWidth/14, y: lampWidth/14)
        let brass = Ink(0xc79050).color
        let glass = Ink(0x9eb9bc).mix(Ink(0xffefb0), brightness).color
        if brightness > 0 {
            g.aura(0, -26, 21, 0.60*brightness)
            g.aura(0, -26, 12, 0.68*brightness)
            for i in 0..<3 {
                let width = CGFloat(7-2*i)
                g.box(-width/2, 1+CGFloat(i)*3.3, width, 1.9, gold.opacity((0.76-0.17*Double(i))*brightness))
            }
        }
        // Cast iron foot, fluted post, collar and tapered glass lantern.
        g.box(-4.3, -2.5, 8.6, 2.5, ink)
        g.box(-2.7, -7, 5.4, 5, ink)
        g.box(-1.65, -21, 3.3, 16, ink)
        g.box(-1.25, -19, 1.05, 13, brass.opacity(0.82))
        g.box(-3, -8, 6, 1.5, brass)
        g.box(-3.4, -20.5, 6.8, 2, brass)
        var housing = Path()
        housing.move(to: CGPoint(x: -7, y: -31))
        housing.addLine(to: CGPoint(x: 0, y: -37))
        housing.addLine(to: CGPoint(x: 7, y: -31))
        housing.addLine(to: CGPoint(x: 4.8, y: -20))
        housing.addLine(to: CGPoint(x: -4.8, y: -20))
        housing.closeSubpath()
        g.fill(housing, with: .color(ink))
        g.box(-7, -32, 14, 1.35, brass)
        var pane = Path()
        pane.move(to: CGPoint(x: -5, y: -30))
        pane.addLine(to: CGPoint(x: 5, y: -30))
        pane.addLine(to: CGPoint(x: 3.3, y: -21.7))
        pane.addLine(to: CGPoint(x: -3.3, y: -21.7))
        pane.closeSubpath()
        g.fill(pane, with: .linearGradient(Gradient(colors: [glass, Ink(0x58717a).mix(Ink(0xffad39),brightness).color]),
                                    startPoint: CGPoint(x:0,y:-28), endPoint: CGPoint(x:0,y:-21)))
        if brightness > 0 { g.aura(0,-26,7,0.36*brightness) }
    }
}

extension Reach {
    func reflect(_ g: inout GraphicsContext, _ time: Double, _ row: Int, _ rows: Int) {
        let band = water/7
        for house in houses {
            var mirror = Path(), light = Path()
            let w = house.width
            for i in 0..<6 {
                let shift = wobble(time, i, house)
                let x = house.mid + shift
                let y = quay + 0.7 + band*CGFloat(i)
                let half = min(w*[0.44,0.41,0.39,0.45,0.29,0.16][i],x-rect.minX,rect.maxX-x)
                mirror.addRect(CGRect(x:x-half,y:y,width:half*2,height:band*0.74))
                if i < 4 {
                    let cx = x + w*(i % 2 == 0 ? -0.19 : 0.19)
                    light.addRect(CGRect(x:cx-w*0.11,y:y,width:w*0.22,height:band*0.78))
                }
            }
            g.fill(mirror,with:.color(house.paint.color.opacity(house.active ? 0.46 : 0.29)))
            if house.lit {
                g.fill(light,with:.color(gold.opacity(0.72+0.27*sin(time*3.3))))
            } else {
                g.fill(light,with:.color(ink.opacity(0.39)))
            }
            let wave = sin(time*1.4+house.mid)
            let y = rect.maxY - band*(1.2+0.46*wave)
            let length = w*(house.active ? 0.77 : 0.34)
            g.box(house.mid-length/2+wave*w*0.09,y,length,1.1,
                  house.active ? gold.opacity(0.66+0.26*wave) : Color.cyan.opacity(0.18+0.09*wave))
        }
        if let boat = passage(time, row: row, rows: rows) {
            var g = g
            g.translateBy(x: boat.x, y: quay + water*0.52 + sin(time*1.8)*0.42)
            g.scaleBy(x: boat.scale, y: boat.scale)
            g.opacity = boat.opacity
            g.box(-9,4,16,1.1,ink)
            g.box(-7,-4,11,5,Ink(0xf6d492).color)
            g.box(-6,-3,4,3,ink)
            g.box(0,-3,3,3,ink)
            g.box(-8,-5,13,1.5,ink)
            var hull = Path()
            hull.move(to: CGPoint(x: -12,y: 0))
            hull.addLine(to: CGPoint(x: 12,y: -1))
            hull.addQuadCurve(to: CGPoint(x: 6,y: 4),control: CGPoint(x: 10,y: 3))
            hull.addLine(to: CGPoint(x: -10,y: 4))
            hull.closeSubpath()
            g.fill(hull,with: .color(Ink(0xc75538).color))
            g.box(-12,-0.8,24,1.3,Ink(0xffe5af).color)
        }
    }
}
