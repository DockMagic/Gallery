import DockMagicKit
import SwiftUI

struct SmokeRibbonSkin: DockSkin {
    let id = "smoke-ribbon"
    let name = "Smoke Ribbon"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.08), text: .white,
                   secondaryText: .white.opacity(0.88), separator: .white.opacity(0.38))
    }

    func background(_ c: SkinContext) -> some View {
        let ribbon = Ribbon(c.size, vertical: c.edge != .bottom, reverse: c.edge == .left)
        return ZStack {
            Canvas { g, _ in
                ribbon.draw(&g, c)
            }
            DMAnimation(c, fps: 10) { time in
                Canvas { g, _ in
                    ribbon.glint(&g, time)
                }
            }
        }
    }
}

// u follows the Dock, v measures distance from the desktop-facing edge.
struct Ribbon {
    let length, width, tip, inset: CGFloat
    let vertical, reverse: Bool
    let silver = Color(red: 0.81, green: 0.91, blue: 1)

    init(_ size: CGSize, vertical: Bool, reverse: Bool) {
        self.vertical = vertical
        self.reverse = reverse
        length = vertical ? size.height : size.width
        width = vertical ? size.width : size.height
        tip = min(length * 0.12, width * (vertical ? 0.21 : 0.28))
        inset = min(3, width * 0.044)
    }

    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        vertical ? CGPoint(x: reverse ? width-v : v, y: u) : CGPoint(x: u, y: v)
    }

    func polygon(_ points: [CGPoint]) -> Path {
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        return p
    }

    var body: Path {
        polygon([point(0, width/2), point(tip, inset), point(length-tip, inset),
                 point(length, width/2), point(length-tip, width-inset), point(tip, width-inset)])
    }

    func draw(_ g: inout GraphicsContext, _ c: SkinContext) {
        g.clip(to: body)
        let dark = Color(red: 0.025, green: 0.034, blue: 0.052)
        g.fill(body, with: .linearGradient(Gradient(colors: [
            Color(red: 0.16, green: 0.19, blue: 0.23).opacity(0.94),
            dark.opacity(0.91), dark.opacity(0.97),
            Color(red: 0.09, green: 0.11, blue: 0.14).opacity(0.92)
        ]), startPoint: point(0, inset), endPoint: point(0, width-inset)))

        // Broad reflected light with a fine bevel on each cut end.
        let reflection = Gradient(stops: [
            .init(color: silver.opacity(0.13), location: 0),
            .init(color: .clear, location: 0.15),
            .init(color: silver.opacity(0.08), location: 0.31),
            .init(color: .clear, location: 0.315),
            .init(color: .clear, location: 0.72),
            .init(color: silver.opacity(0.095), location: 0.88),
            .init(color: .clear, location: 0.885),
            .init(color: silver.opacity(0.12), location: 1)
        ])
        g.fill(body, with: .linearGradient(reflection, startPoint: point(0, 0),
                                          endPoint: point(length * 0.84, length * 0.37)))
        for end in [false, true] {
            let x = end ? length : 0
            let d = end ? -tip : tip
            let facet = polygon([point(x,width/2), point(x+d,inset),
                                 point(x+d*0.25,width/2), point(x+d,width-inset)])
            g.fill(facet, with: .linearGradient(Gradient(colors: [silver.opacity(0.42), silver.opacity(0.08), .clear]),
                                               startPoint: point(x,0), endPoint: point(x,width)))
        }
        g.stroke(body, with: .color(silver.opacity(0.25)), lineWidth: 1.5)
        let rail = polygon([point(tip,inset),point(length-tip,inset),
                            point(length-tip,inset+1.25),point(tip,inset+1.25)])
        g.fill(rail, with: .linearGradient(Gradient(colors: [.white, silver.opacity(0.5), .clear]),
                                          startPoint: point(tip,0), endPoint: point(length-tip,0)))

        for (i, rect) in c.tiles.enumerated() {
            illuminate(&g, rect, c.hoveredIndex == i, c.pressedIndex == i)
        }
        if let r = c.addButton { illuminate(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
        if let r = c.settingsButton { illuminate(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
        if let r = c.pinButton { illuminate(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
    }

    func illuminate(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ pressed: Bool) {
        guard hover || pressed else { return }
        let center = vertical ? r.midY : r.midX
        let half = (vertical ? r.height : r.width)/2
        let near = max(inset+2, vertical ? (reverse ? width-r.maxX : r.minX) : r.minY)
        let far = min(width-inset-2, vertical ? (reverse ? width-r.minX : r.maxX) : r.maxY)
        let cut = min(half*0.32, (far-near)*0.2)
        let a = center-half-1, b = center+half+1
        let halo = polygon([point(a,(near+far)/2),point(a+cut,near),point(b-cut,near),
                            point(b,(near+far)/2),point(b-cut,far),point(a+cut,far)])
        g.fill(halo, with: .linearGradient(Gradient(colors: [silver.opacity(pressed ? 0.36 : 0.28),
            silver.opacity(pressed ? 0.21 : 0.125),silver.opacity(0.19)]),
            startPoint: point(center,near), endPoint: point(center,far)))
        g.stroke(halo, with: .color(silver.opacity(0.64)), lineWidth: 1)
        shine(&g, center, min(half, width*0.63), width*0.28, 0.98)
    }

    func shine(_ context: inout GraphicsContext, _ u: CGFloat, _ radius: CGFloat, _ depth: CGFloat, _ alpha: Double) {
        var g = context
        g.translateBy(x: point(u,inset+0.7).x, y: point(u,inset+0.7).y)
        g.scaleBy(x: vertical ? depth : radius, y: vertical ? radius : depth)
        let disc = Path(ellipseIn: CGRect(x:-1,y:-1,width:2,height:2))
        g.fill(disc, with: .radialGradient(Gradient(colors: [.white.opacity(alpha),silver.opacity(alpha*0.27),.clear]),
                                          center: .zero, startRadius: 0, endRadius: 1))
        g.scaleBy(x: vertical ? 1.8/depth : 1, y: vertical ? 1 : 1.8/depth)
        g.fill(disc, with: .radialGradient(Gradient(colors: [.white.opacity(alpha),.clear]),
                                          center: .zero, startRadius: 0, endRadius: 1))
    }

    func sweep(_ time: Double) -> (CGFloat, Double) {
        let phase = min(1,time.truncatingRemainder(dividingBy: 7)/5)
        return (tip+(length-2*tip)*phase, sin(.pi*phase)*0.54)
    }

    func glint(_ g: inout GraphicsContext, _ time: Double) {
        let (u, alpha) = sweep(time)
        guard alpha > 0.001 else { return }
        g.clip(to: body)
        shine(&g,u,min(length*0.21,width*1.6),min(7,width*0.12),alpha)
    }
}
