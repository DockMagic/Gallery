import DockMagicKit
import SwiftUI

enum Enamel {
    static func plateFrame(_ tile: CGRect, vertical: Bool) -> CGRect {
        let unit = min(tile.width,tile.height)
        let along = min(3.75,unit*0.09)
        let across = min(8,unit*0.135)
        return tile.insetBy(dx:vertical ? across : along,dy:vertical ? along : across)
    }

    static let cream = Color(red: 1, green: 0.971, blue: 0.86)
    static let label = Color(red: 1, green: 0.94, blue: 0.8)
    static let green = Color(red: 0.003, green: 0.151, blue: 0.088)
    static let opacity = 0.695
    static let gold = Color(red: 0.63, green: 0.35, blue: 0.03)
    static let emerald = Color(red: 0.04, green: 0.465, blue: 0.37)
    static let jade = Color(red: 0.015, green: 0.39, blue: 0.27)
}

struct ZelligeStarsSkin: DockSkin {
    let id = "zellige-stars"
    let name = "Zellige Stars"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: Color.black.opacity(0.09),
                   text: Enamel.cream,
                   secondaryText: Enamel.label,
                   separator: Glaze.milk.color())
    }

    func background(_ c: SkinContext) -> some View {
        ZelligeStarsSkinBackground(c: c)
    }
}

enum Sunlight {
    static func sweep(time: Double, length: CGFloat, band: CGFloat) -> CGFloat {
        let margin = band * 1.23
        let duration = max(15, (length + 2 * margin) / 68)
        let phase = time.truncatingRemainder(dividingBy: duration) / duration
        return (length + margin * 2) * phase - margin
    }

    static func glint(offset: CGFloat, band: CGFloat, variation: Double) -> Double {
        let x = offset + (variation-0.5)*band*0.46
        let strength = max(0,1 - abs(x) / max(1,band))
        return strength*strength*(0.045+variation*0.15)
    }

    static func echo(age: Double, distance: CGFloat, reach: CGFloat) -> Double {
        guard reach > 0, distance >= 0, distance < reach else { return 0 }
        let fraction = distance/reach
        let peak = 0.71 + fraction*0.48
        return max(0,1-abs(age-peak)/0.30) * (1-fraction) * 0.56
    }

    static func light(elapsed: Double, distance: CGFloat, order: Int) -> Double {
        let delay = min(0.48, distance / 315) + Double(order) * 0.09
        let t = max(0,min(1,(elapsed-delay)/0.18))
        return t*t*(3-2*t)
    }
}

struct ZelligeStarsSkinBackground: View {
    let c: SkinContext
    @State private var entered: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let buttons = [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }
        let inlay = Inlay(size: c.size, vertical: c.edge != .bottom, tiles: c.tiles,
                          buttons: buttons, divider: c.separator)
        let focus = c.pressedIndex ?? c.hoveredIndex
        let active = c.pressedControl ?? c.hoveredControl
        ZStack {
            Canvas { g, size in
                g.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Glaze.ink.color()))
                for field in inlay.fields {
                    for cut in field.cuts { cut.draw(&g,seam:0.55) }
                }
                for cut in inlay.trim { cut.draw(&g,seam:0.56) }
                for joint in inlay.joints {
                    g.fill(Path(joint),with: .color(Color(red: 0.01, green: 0.17, blue: 0.14)))
                }
            }
            // Glints stay beneath every plate and the carved edge.
            if !reduceMotion {
                DMAnimation(c, fps: 9) { time in
                    Canvas { g, _ in shimmer(&g,inlay,time) }
                }
            }
            Canvas { g, _ in
                for (index,tile) in c.tiles.enumerated() {
                    let f = Enamel.plateFrame(tile,vertical:inlay.vertical)
                    plate(&g, f, focused: focus == index, pressed: c.pressedIndex == index)
                }
                plaster(&g, inlay)
                for button in buttons {
                    let hot = (button == c.addButton && active == .add)
                        || (button == c.settingsButton && active == .settings)
                        || (button == c.pinButton && active == .pin)
                    plate(&g, button, focused: hot, pressed: hot && c.pressedControl != nil, button: true)
                }
            }
            if let index = focus, c.tiles.indices.contains(index) {
                DMAnimation(c, fps: 11) { _ in
                    Canvas { g, _ in
                        let age = reduceMotion ? 2 : entered.map { Date().timeIntervalSince($0) } ?? 2
                        illuminate(&g, inlay, index, age)
                    }
                }
            }
        }
        .onChange(of: focus) { _, _ in entered = Date() }
    }

    func plate(_ g: inout GraphicsContext, _ frame: CGRect, focused: Bool, pressed: Bool, button: Bool = false) {
        let radius = min(7, min(frame.width,frame.height)*0.18)
        let shape = Path(roundedRect: frame, cornerRadius: radius)
        g.fill(shape,with: .color(Enamel.green.opacity(button ? 0.87 : (pressed ? 0.84 : Enamel.opacity))))
        let rim = Path(roundedRect: frame.insetBy(dx:-0.5,dy:-0.5),cornerRadius:radius+0.5)
        g.stroke(rim, with: .color(focused ? Glaze.honey.color() : Glaze.milk.color().opacity(0.55)),lineWidth: focused ? 1.8 : 0.65)
    }

    func shimmer(_ g: inout GraphicsContext, _ inlay: Inlay, _ time: Double) {
        let band = min(115, inlay.length * 0.25)
        let front = Sunlight.sweep(time: time, length: inlay.length, band: band)
        let ivory = Glaze.milk.color()
        func reflect(_ cut: Cut) {
            let offset = inlay.distance(cut.center) - front
            let amount = Sunlight.glint(offset:offset,band:band,variation:cut.variation)
            if amount > 0 { g.fill(cut.path,with:.color(ivory.opacity(amount))) }
        }
        for cut in inlay.trim { reflect(cut) }
        for cell in inlay.fields {
            let f = cell.frame
            let center = inlay.distance(CGPoint(x:f.midX,y:f.midY))
            if abs(center-front) > band*1.23 + max(f.width,f.height)/2 { continue }
            for cut in cell.cuts { reflect(cut) }
        }
    }

    func illuminate(_ g: inout GraphicsContext, _ inlay: Inlay, _ index: Int, _ age: Double) {
        let tile = c.tiles[index]
        let origin = CGPoint(x:tile.midX,y:tile.midY)
        let stars = inlay.cells.filter { $0.tile == index }
        func radius(_ cell: Rosette) -> CGFloat {
            hypot(cell.frame.midX-origin.x,cell.frame.midY-origin.y)
        }
        let base = stars.map(radius).min() ?? 0
        for cell in stars {
            let dist = radius(cell)-base
            let t = Sunlight.light(elapsed:age,distance:dist,order:0)
            g.fill(cell.core,with:.color(Enamel.gold.opacity(t)))
            for cut in cell.cuts where cut.order > 0 {
                let step = Sunlight.light(elapsed:age,distance:dist,order:cut.order)
                let color = cut.glaze == .jade ? Enamel.emerald : Enamel.jade
                g.fill(cut.path,with:.color(color.opacity((0.72+0.2*cut.variation)*step)))
                g.stroke(cut.tip,with:.color(Enamel.gold.opacity(step)),
                         style:StrokeStyle(lineWidth:cell.seam*3,lineCap:.round,lineJoin:.round))
            }
        }
        // A softer echo travels across the nearest surrounding stones, then fades.
        if age < 1.50 {
            let reach = min(inlay.size.width,inlay.size.height)*0.9
            for cell in inlay.cells where cell.tile != index {
                guard cell.frame.intersects(tile.insetBy(dx:-reach,dy:-reach)) else { continue }
                for cut in cell.cuts where cut.order > 0 {
                    let p = cut.center
                    let d = inlay.vertical ? abs(p.y-origin.y)-tile.height/2 : abs(p.x-origin.x)-tile.width/2
                    let light = Sunlight.echo(age:age,distance:d,reach:reach)
                    if light > 0 { g.fill(cut.path,with:.color(Enamel.emerald.opacity(light))) }
                }
            }
        }
    }

    func plaster(_ g: inout GraphicsContext, _ inlay: Inlay) {
        let d = inlay.edge
        let bounds = CGRect(origin:.zero,size:inlay.size)
        func border(_ inset: CGFloat) -> Path {
            Path(roundedRect: bounds.insetBy(dx:inset,dy:inset),cornerRadius:9-inset)
        }
        let cream = Color(red:1,green:0.957,blue:0.86)
        let shadow = Color(red:0.61,green:0.40,blue:0.22)
        g.stroke(border(d/2),with:.color(cream),lineWidth:d)
        g.stroke(border(d-0.38),with:.color(shadow),lineWidth:0.8)
        var grooves = Path()
        var bevels = Path()
        for vertical in [false,true] {
            let length = vertical ? bounds.height : bounds.width
            let width = vertical ? bounds.width : bounds.height
            let count = max(1,Int((length-20)/15))
            let pitch = (length-20)/CGFloat(count)
            guard pitch > 0 else { continue }
            for edge in [false,true] {
                func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    let h = edge ? width-y : y
                    return vertical ? CGPoint(x:h,y:x) : CGPoint(x:x,y:h)
                }
                for i in 0..<count {
                    let x = CGFloat(i)*pitch + 10
                    // The lit lip follows the recessed arc of each scallop.
                    for relief in [false,true] {
                        let offset: CGFloat = relief ? 0.17 : 0
                        var arc = Path()
                        arc.move(to:point(x,d*(0.72+offset)))
                        arc.addQuadCurve(to:point(x+pitch*0.5,d*(0.16+offset)),
                                         control:point(x+pitch*0.28,d*(0.72+offset)))
                        arc.addQuadCurve(to:point(x+pitch,d*(0.72+offset)),
                                         control:point(x+pitch*0.72,d*(0.72+offset)))
                        if relief { bevels.addPath(arc) } else { grooves.addPath(arc) }
                    }
                }
            }
        }
        let style = StrokeStyle(lineWidth:d*0.25,lineJoin:.round)
        g.stroke(bevels,with:.color(.white),style:style)
        g.stroke(grooves,with:.color(shadow.opacity(0.70)),style:style)
        g.stroke(border(0.4),with:.color(.white),lineWidth:0.75)
    }
}
