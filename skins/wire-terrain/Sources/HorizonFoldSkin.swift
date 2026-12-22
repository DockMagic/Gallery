import DockMagicKit
import SwiftUI

struct HorizonFoldSkin: DockSkin {
    let id = "horizon-fold"
    let name = "Horizon Fold"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.06), text: .white,
                   secondaryText: Color(red: 1, green: 0.90, blue: 0.94),
                   separator: .white.opacity(0.45))
    }
    func background(_ c: SkinContext) -> some View { FoldView(c: c) }
}

struct Loom {
    let length, width: Double
    let side: Bool
    let focus: Double?
    var reach: Double = 0
    static let dyes = [Color(red: 1, green: 0.015, blue: 0.74),
                       Color(red: 1, green: 0.14, blue: 0.39),
                       Color(red: 1, green: 0.42, blue: 0.13),
                       Color(red: 1, green: 0.78, blue: 0.18)]
    func point(_ u: Double, _ v: Double) -> CGPoint {
        side ? CGPoint(x: v, y: u) : CGPoint(x: u, y: v)
    }
    func section(_ u: Double, _ time: Double, _ back: Bool) -> (Double,Double) {
        let wavelength = min(length * 1.15, width * (side ? 3.7 : 4.8))
        let angle = u * 2 * Double.pi / wavelength
        let a = angle * (back ? 0.81 : 1) + (back ? 2.9 - time * 0.105 : time * 0.132)
        let bend = sin(a + 0.36 * sin(1.52 * angle + time * 0.078))
        let twist = cos(a * 0.87 + 0.52 * sin(a + time * 0.055))
        var mid = 0.253 * bend
        var span = 0.243 * twist
        if let focus {
            // Two opposing fans share a narrow waist at the pointer's tile.
            let d = (u - focus) / max(width * 0.79, reach)
            let weight = exp(-0.9 * d*d*d*d)
            let fan = tanh(2.45 * d)
            let lift = (back ? -0.245 : 0.245) * fan
            mid += weight * (lift + 0.015 * sin(a) - mid)
            span += weight * (0.035 + 0.194 * fan * fan - span)
        }
        return (width * (0.5 + mid), width * span)
    }
}

struct FoldView: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var target: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .pin: return c.pinButton
        case .settings: return c.settingsButton
        default: return nil
        }
    }
    var body: some View {
        let w = side ? c.size.width : c.size.height
        let l = side ? c.size.height : c.size.width
        let rect = target
        let loom = Loom(length: max(1,l), width: max(1,w), side: side,
                        focus: rect.map { side ? $0.midY : $0.midX },
                        reach: rect.map { (side ? $0.height : $0.width) * 0.66 } ?? 0)
        ZStack {
            Color.black
            if let focus = loom.focus {
                Canvas { ctx, size in
                    let light = GraphicsContext.Shading.radialGradient(
                        Gradient(colors: [Color(red: 1, green: 0.16, blue: 0.39).opacity(0.64),
                                          Color(red: 1, green: 0, blue: 0.51).opacity(0.32), .clear]),
                        center: loom.point(focus, w/2), startRadius: 0,
                        endRadius: max(w * 0.85, loom.reach))
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: light)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { ctx, _ in
                    weave(&ctx, loom, t)
                }
            }
            // A single soft mask spans all tiles, gaps, divider and controls.
            LinearGradient(stops: [
                .init(color: .black.opacity(0.26), location: 0),
                .init(color: .black.opacity(0.54), location: 0.15),
                .init(color: .black.opacity(0.61), location: 0.32),
                .init(color: .black.opacity(0.61), location: 0.68),
                .init(color: .black.opacity(0.54), location: 0.85),
                .init(color: .black.opacity(0.26), location: 1)
            ], startPoint: side ? .leading : .top, endPoint: side ? .trailing : .bottom)
        }
        .mask(fade(side, 0.082))
        .mask(fade(!side, min(0.08, 6.0 / max(1.0,Double(l)))))
    }

    func fade(_ horizontal: Bool, _ f: Double) -> LinearGradient {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .white, location: f),
                               .init(color: .white, location: 1-f), .init(color: .clear, location: 1)],
                       startPoint: horizontal ? .leading : .top, endPoint: horizontal ? .trailing : .bottom)
    }

    func weave(_ ctx: inout GraphicsContext, _ loom: Loom, _ time: Double) {
        let dye = GraphicsContext.Shading.linearGradient(Gradient(colors: Loom.dyes),
                    startPoint: .zero, endPoint: loom.point(loom.length,0))
        let steps = max(40,Int(loom.length / 3.5))
        let n = max(5,min(14,Int(loom.width / 7.8)))
        for back in [true,false] {
            var rows = [(Double,Double,Double)]()
            for i in 0...steps {
                let u = loom.length * Double(i) / Double(steps)
                let (mid,span) = loom.section(u,time,back)
                rows.append((u,mid,span))
            }
            var silk = Path()
            silk.move(to: loom.point(0,rows[0].1-rows[0].2))
            for (u,m,s) in rows { silk.addLine(to: loom.point(u,m-s)) }
            for (u,m,s) in rows.reversed() { silk.addLine(to: loom.point(u,m+s)) }
            silk.closeSubpath()
            if !back { ctx.fill(silk, with: .color(.black.opacity(0.79)), style: FillStyle(eoFill: true)) }
            ctx.opacity = back ? 0.045 : 0.068
            ctx.fill(silk, with: dye, style: FillStyle(eoFill: true))
            var threads = Path()
            var hems = Path()
            for j in 0...n {
                let offset = Double(j) * 2 / Double(n) - 1
                let points = rows.map { loom.point($0.0, $0.1 + offset * $0.2) }
                if j == 0 || j == n { hems.addLines(points) }
                else { threads.addLines(points) }
            }
            ctx.opacity = back ? 0.84 : 1
            ctx.stroke(threads, with: dye, lineWidth: 0.78)
            ctx.opacity = back ? 0.82 : 1
            ctx.stroke(hems, with: dye, lineWidth: 1.05)
            if let focus = loom.focus {
                let accent = GraphicsContext.Shading.radialGradient(
                    Gradient(colors: [Color(red: 1, green: 0.74, blue: 0.39),
                                      Color(red: 1, green: 0.21, blue: 0.43), .clear]),
                    center: loom.point(focus, loom.width/2), startRadius: 0,
                    endRadius: max(loom.width, loom.reach * 1.3))
                ctx.opacity = c.pressedIndex != nil || c.pressedControl != nil ? 1 : 0.78
                ctx.stroke(threads, with: accent, lineWidth: 1.1)
                ctx.stroke(hems, with: accent, lineWidth: 1.6)
            }
            ctx.opacity = 1
        }
    }

}
