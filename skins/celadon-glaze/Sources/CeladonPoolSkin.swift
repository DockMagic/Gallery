import DockMagicKit
import SwiftUI

private func glaze(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct CeladonPoolSkin: DockSkin {
    let id = "celadon-pool"
    let name = "Celadon Pool"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: glaze(0x006347).opacity(0.12),
                   text: glaze(0x062f25), secondaryText: glaze(0x154536), separator: glaze(0x386955).opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Porcelain(c: c) }
}

struct Porcelain: View {
    let c: SkinContext
    static func shine(_ time: Double) -> Double { 0.66 + 0.26 * sin(time * .pi / 5) }
    static func wavePitch(_ size: CGSize) -> CGFloat {
        let thickness = min(size.width, size.height)
        return size.width / max(2, (size.width / min(55, thickness * 0.76)).rounded())
    }

    var body: some View {
        let h = min(c.size.width, c.size.height)
        ZStack {
            Canvas { g, size in
                let bounds = CGRect(origin: .zero, size: size)
                let foot = min(3, h * 0.046)
                let porcelain = bounds.insetBy(dx: 0, dy: foot/2).offsetBy(dx: 0, dy: -foot/2)
                func wash(_ path: Path, _ colors: [Int]) {
                    let r = path.boundingRect
                    g.fill(path, with: .linearGradient(Gradient(colors: colors.map(glaze)),
                        startPoint: r.origin, endPoint: CGPoint(x:r.minX, y:r.maxY)))
                }
                wash(Capsule().path(in: bounds), [0xdab591,0xaa7655,0xe0b891])
                let surface = Capsule().path(in: porcelain)
                g.clip(to: surface)
                if c.edge == .bottom {
                    wash(surface, [0x85b69e,0xc5e6d2,0xb6dfca,0xa6d5bf,0x71aa94])
                } else {
                    g.fill(surface, with: .linearGradient(Gradient(colors: [0x79b39c,0xb7deca,0xc5e6d2,0xacd9c1,0x77af98].map(glaze)),
                        startPoint: .zero, endPoint: CGPoint(x:size.width,y:0)))
                }
                carve(&g, size)
                for (i, rect) in c.tiles.enumerated() {
                    pool(&g, rect, i == c.hoveredIndex, i == c.pressedIndex)
                }
                if let r = c.addButton { pool(&g,r,c.hoveredControl == .add,c.pressedControl == .add,true) }
                if let r = c.settingsButton { pool(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
                if let r = c.pinButton { pool(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
                g.stroke(surface, with: .color(glaze(0x326c58).opacity(0.55)), lineWidth: 2)
                g.stroke(Capsule().path(in: porcelain.insetBy(dx:1.5,dy:1.5)), with:.color(.white.opacity(0.48)), lineWidth:1)
            }
            DMAnimation(c, fps: 6) { t in
                Capsule()
                    .strokeBorder(LinearGradient(stops: [
                        .init(color:.white, location:0), .init(color:.white.opacity(0.32), location:0.09),
                        .init(color:.clear, location:0.25)], startPoint:.top,endPoint:UnitPoint(x:0.5,y:h/c.size.height)), lineWidth: 3)
                    .padding(2)
                    .opacity(Self.shine(t))
            }
        }
    }

    // Nested crests meet the shoulders of the row in front.
    func carve(_ g: inout GraphicsContext, _ size: CGSize) {
        let pitch = Self.wavePitch(size)
        let r = pitch / 2
        var grooves = Path()
        for row in 0...Int(size.height/r)+1 {
            let y = CGFloat(row)*r
            for col in 0...Int(size.width/pitch) {
                let x = CGFloat(col)*pitch + (row.isMultiple(of:2) ? r : 0)
                for k in 0..<(pitch < 32 ? 3 : 4) {
                    let radius = r * (1 - CGFloat(k)*(pitch < 32 ? 0.27 : 0.18))
                    let cut = acos((radius*radius + r*r)/(2*sqrt(2)*r*radius)) - .pi/4
                    var arc = Path()
                    arc.addArc(center: CGPoint(x:x,y:y), radius:radius, startAngle:.radians(Double.pi+Double(cut)), endAngle:.radians(2*Double.pi-Double(cut)), clockwise:false)
                    grooves.addPath(arc)
                }
            }
        }
        var light = g
        light.translateBy(x:0,y:0.95)
        light.stroke(grooves,with:.color(.white.opacity(0.35)),lineWidth:1.1)
        g.stroke(grooves,with:.color(glaze(0x246e58).opacity(0.12)),lineWidth:2)
        g.stroke(grooves,with:.color(glaze(0x215e4d).opacity(0.26)),lineWidth:0.85)
        for i in 1...max(1,Int(size.width*size.height/760)) {
            let x = (Double(i)*0.618034).truncatingRemainder(dividingBy:1)*size.width
            let y = (Double(i)*0.414214).truncatingRemainder(dividingBy:1)*size.height
            let d = 1.1 + Double(i%4)*0.28
            let dot = CGRect(x:x,y:y,width:d,height:d*0.82)
            if c.separator?.intersects(dot) == true || [c.pinButton,c.addButton,c.settingsButton].contains(where:{$0?.intersects(dot) == true}) { continue }
            g.fill(Path(ellipseIn:dot),with:.color(glaze(0x694b2e).opacity(0.52)))
        }
    }

    func pool(_ g: inout GraphicsContext, _ rect: CGRect, _ hover: Bool, _ pressed: Bool, _ button: Bool = false) {
        let radius = min(rect.width,rect.height) * (button ? 0.5 : 0.23)
        let shape = RoundedRectangle(cornerRadius:radius,style:.continuous)
        let path = shape.path(in:rect)
        if hover || pressed {
            let colors = [0x238867,0x84d6ae,0xa1e3bf,0x65c29e,0x188563]
            g.fill(path,with:.linearGradient(Gradient(colors:colors.map { glaze($0).opacity(pressed ? 0.98 : 0.89) }),
                startPoint:rect.origin,endPoint:CGPoint(x:rect.minX,y:rect.maxY)))
            g.stroke(path,with:.color(glaze(0x106346)),lineWidth:1.6)
            g.stroke(shape.path(in:rect.insetBy(dx:1.6,dy:1.6)),with:.color(.white.opacity(0.65)),lineWidth:1)
        } else {
            g.fill(path,with:.color(glaze(0xe6f6e7).opacity(button ? 0.4 : 0.53)))
        }
    }
}
