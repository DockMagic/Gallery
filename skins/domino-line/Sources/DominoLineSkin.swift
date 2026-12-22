import DockMagicKit
import SwiftUI

struct DominoLineSkin: DockSkin {
    let id = "domino-line"
    let name = "Domino Line"
    static let ivory = Color(red: 1, green: 0.955, blue: 0.835)
    static let gold = Color(red: 0.96, green: 0.73, blue: 0.36)
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: Self.gold.opacity(0.09), text: Self.ivory,
                   secondaryText: Color(red: 0.86, green: 0.82, blue: 0.72),
                   separator: Self.gold.opacity(0.72))
    }
    func background(_ c: SkinContext) -> some View { Table(c: c) }
}

private struct Table: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.035, green: 0.21, blue: 0.16),
                                    Color(red: 0.075, green: 0.36, blue: 0.25),
                                    Color(red: 0.018, green: 0.17, blue: 0.13)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { g, s in
                var weave = Path()
                for x in stride(from: -s.height, to: s.width, by: 3) {
                    weave.move(to: CGPoint(x: x, y: 0))
                    weave.addLine(to: CGPoint(x: x+s.height, y: s.height))
                }
                g.stroke(weave, with: .color(.white.opacity(0.055)), lineWidth: 0.6)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                piece(c.tiles[i], c.hoveredIndex == i, c.pressedIndex == i, false)
            }
            if let r = c.addButton { piece(r, c.hoveredControl == .add, c.pressedControl == .add, true) }
            if let r = c.settingsButton { piece(r, c.hoveredControl == .settings, c.pressedControl == .settings, true) }
            if let r = c.pinButton { piece(r, c.hoveredControl == .pin, c.pressedControl == .pin, true) }
        }
        .frame(width: c.size.width, height: c.size.height)
    }

    func piece(_ r: CGRect, _ hover: Bool, _ pressed: Bool, _ mini: Bool) -> some View {
        let active = hover || pressed
        return Bone(side: c.edge != .bottom, mini: mini, phase: active ? 1 : 0)
            .frame(width: r.width, height: r.height)
            .animation(reduce ? nil : .linear(duration: active ? Bone.duration : 0.23), value: active)
            .scaleEffect(pressed ? 0.96 : 1)
            .position(x: r.midX, y: r.midY)
    }
}

struct Bone: View, Animatable {
    let side: Bool
    let mini: Bool
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    static let duration = 0.52
    static func ramp(_ t: Double) -> Double {
        let u = min(1, max(0, t))
        return u*u*(3-2*u)
    }
    static func light(_ t: Double, _ i: Int) -> Double {
        ramp((t - 0.08 - Double(i)*0.21)/0.25)
    }
    static func angle(_ length: CGFloat) -> Double {
        min(0.046, 3.4/max(1, length))
    }

    var body: some View {
        Canvas { g, s in
            let ivory = DominoLineSkin.ivory
            let gold = DominoLineSkin.gold
            let lift = Self.ramp(phase/0.68)
            let w = s.width, h = s.height
            let short = min(w,h), long = max(w,h)
            let rotation = Self.angle(long)*lift
            let padding = mini ? 0.9 : 1.1
            let rect = CGRect(x: -w/2, y: -h/2, width: w, height: h)
                .insetBy(dx: padding, dy: padding)
            let radius = min(8, short*0.19)
            let face = Path(roundedRect: rect, cornerRadius: radius)
            g.translateBy(x: w/2, y: h/2)
            g.rotate(by: .radians(side ? rotation : -rotation))
            var shadow = g
            shadow.addFilter(.shadow(color: .black.opacity(0.85), radius: 1.6+lift, x: 0, y: 1.2))
            shadow.fill(face, with: .color(.black.opacity(0.34)))
            g.fill(face, with: .linearGradient(Gradient(colors: [
                Color(red: 0.15, green: 0.16, blue: 0.17).opacity(0.86),
                Color(white: 0.038).opacity(0.9),
                Color(white: 0.085).opacity(0.8)]),
                startPoint: CGPoint(x: 0,y: rect.minY), endPoint: CGPoint(x: 5,y: rect.maxY)))
            g.fill(face, with: .color(gold.opacity(lift*0.11)))
            g.stroke(face, with: .linearGradient(Gradient(colors: [ivory.opacity(0.46), .black, ivory.opacity(0.23)]),
                startPoint: CGPoint(x: 0,y: rect.minY), endPoint: CGPoint(x: 0,y: rect.maxY)), lineWidth: 0.9)
            g.stroke(face, with: .color(gold.opacity(lift)), lineWidth: mini ? 1.2 : 1.8)

            func disc(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x-d/2, y: y-d/2, width: d, height: d))
            }
            if mini {
                if short >= 18 {
                    for sign: CGFloat in [-1,1] {
                        g.fill(disc(sign*(rect.width/2-3.25), sign*(rect.height/2-3.25), 2.8), with: .color(ivory))
                    }
                }
                return
            }
            let vertical = h > w || (h == w && side)
            let d = min(5.4, max(3.4, short*0.117))
            let edge = short/2 - padding - d/2 - (long < short*1.45 ? 3.2 : 1.9)
            let spread = min(long/2 - padding - radius, max(8,long*0.215))
            func point(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
                vertical ? CGPoint(x: b,y: a) : CGPoint(x: a,y: b)
            }
            let compact = long < short*1.45
            let corner = long/2 - padding - d/2 - 3.2
            let offsets: [(CGFloat,CGFloat)] = compact ?
                [(-corner,-edge),(corner,edge)] :
                [(-spread,-edge),(-spread+2*d,-edge),(spread-2*d,edge),(spread,edge)]
            for (i, offset) in offsets.enumerated() {
                let p = point(offset.0,offset.1)
                let lit = Self.light(phase,i)
                g.fill(disc(p.x,p.y,d+1.6), with: .color(.black))
                if lit > 0 {
                    g.fill(disc(p.x,p.y,d*3.8), with: .radialGradient(Gradient(colors: [gold.opacity(0.85*lit), gold.opacity(0)]), center: p, startRadius: d/2, endRadius: d*1.9))
                }
                g.fill(disc(p.x,p.y,d+lit), with: .color(ivory.opacity(0.72+0.28*lit)))
            }
            let p = point(compact ? corner : 0,-edge)
            var groove = Path()
            groove.move(to: point(0,-edge))
            groove.addLine(to: point(0,edge))
            if !compact { g.stroke(groove, with: .color(ivory.opacity(0.16)), lineWidth: 0.8) }
            g.fill(disc(p.x,p.y,d+2.4), with: .color(.black))
            g.fill(disc(p.x,p.y,d+1), with: .radialGradient(Gradient(colors: [ivory,gold,Color(red: 0.53,green: 0.29,blue: 0.07)]), center: CGPoint(x:p.x-0.8,y:p.y-1),startRadius: 0.3,endRadius: d*0.78))
        }
    }
}
