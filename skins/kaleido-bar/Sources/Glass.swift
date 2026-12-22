import SwiftUI
import DockMagicKit

enum Glass {
    static let gold = Color(red: 1, green: 0.82, blue: 0.49)
    static let pearl = Color(red: 0.92, green: 0.955, blue: 1)
    static let ink = Color(red: 0.018, green: 0.026, blue: 0.087)
    static let jade = Color(red: 0.06, green: 0.97, blue: 0.82)
    static let sky = Color(red: 0.12, green: 0.66, blue: 1)
    static let iris = Color(red: 0.54, green: 0.27, blue: 1)
    static let rose = Color(red: 1, green: 0.16, blue: 0.54)
    static let flame = Color(red: 1, green: 0.45, blue: 0.14)
    static let brass = Gradient(colors: [gold, Color(red: 0.67, green: 0.43, blue: 0.2),
                                         gold, Color(red: 0.72, green: 0.49, blue: 0.21), gold])
    static let groups = [[jade, sky, iris, rose], [rose, iris, sky, gold], [flame, rose, iris, jade],
                         [sky, jade, rose, iris], [iris, rose, flame, sky]]
    static func polygon(_ points: [CGPoint]) -> Path {
        Path { path in
            path.addLines(points)
            path.closeSubpath()
        }
    }

    static func ground(_ g: inout GraphicsContext, _ l: BarLayout) {
        let bar = l.bounds
        let path = l.rim.path(in: bar)
        g.clip(to: path)
        g.fill(path, with: .linearGradient(Gradient(colors: [
            Color(red: 0.085, green: 0.083, blue: 0.19), ink,
            Color(red: 0.07, green: 0.043, blue: 0.15)]),
            startPoint: .zero, endPoint: l.side ? CGPoint(x: bar.width, y: 0) : CGPoint(x: 0, y: bar.height)))
        let length = l.side ? bar.height : bar.width
        let n = max(1, Int((length / max(1, l.thickness * 0.84)).rounded()))
        let step = length / CGFloat(n)
        func point(_ x: Double, _ y: Double) -> CGPoint {
            l.side ? CGPoint(x: y * l.thickness, y: x * step) : CGPoint(x: x * step, y: y * l.thickness)
        }
        // A continuous folded backing also lies beneath the controls.
        for i in 0..<n {
            let x = Double(i)
            let hues = groups[i % groups.count]
            let a = point(x, 0.5), b = point(x + 1, 0.5)
            for sign in [-1.0, 1.0] {
                let c = point(x + 0.5, 0.5 + sign * 0.5)
                let d = point(x + 0.5, 0.5 + sign * 0.22)
                g.fill(polygon([a, c, d]), with: .color(hues[0].opacity(0.19)))
                g.fill(polygon([b, c, d]), with: .color(hues[1].opacity(0.24)))
                g.fill(polygon([a, d, b]), with: .color(hues[2].opacity(0.14)))
                g.fill(polygon([a, c, point(x, 0.5 + sign * 0.5)]), with: .color(hues[3].opacity(0.08)))
            }
        }
    }

    static func finish(_ g: inout GraphicsContext, _ l: BarLayout, _ c: SkinContext) {
        // The plates and their hairlines stop at the circular brass settings.
        var openings = Path()
        for lens in l.lenses {
            openings.addEllipse(in: lens.bounds.insetBy(dx: -1, dy: -1))
        }
        if !openings.isEmpty { g.clip(to: openings, options: .inverse) }
        let focus = c.pressedIndex ?? c.hoveredIndex
        for (i, r) in l.tiles.enumerated() {
            let plate = Path(roundedRect: r, cornerRadius: min(l.thickness * 0.16, r.height * 0.22))
            let tint = i == focus ? Color(red: 0.132, green: 0.014, blue: 0.25) : ink
            g.fill(plate, with: .color(tint.opacity(i == focus ? 0.665 : 0.62)))
            g.stroke(plate, with: .color(pearl.opacity(0.08)), lineWidth: 0.6)
        }
        // Reflections at the outer points of the flower clear the label margins.
        if let focus, let f = l.flower(focus) {
            var tips = g
            tips.translateBy(x: f.midX, y: f.midY)
            if l.side { tips.rotate(by: .degrees(90)) }
            let width = (l.side ? f.height : f.width) * 0.5
            let height = (l.side ? f.width : f.height) * 0.5
            let base = CGPoint(x: 0, y: height - 3)
            let apex = CGPoint(x: 0, y: height)
            for _ in 0..<2 {
                for sign in [-1.0, 1.0] {
                    let end = CGPoint(x: sign * width * 0.78, y: height - 2.6)
                    tips.fill(polygon([apex, base, end]), with: .linearGradient(
                        Gradient(colors: [gold, rose.opacity(0.72)]), startPoint: apex, endPoint: end))
                }
                tips.scaleBy(x: 1, y: -1)
            }
        }
        let control = c.pressedControl ?? c.hoveredControl
        func button(_ frame: CGRect?, _ active: Bool) {
            guard let frame else { return }
            let plate = Path(roundedRect: frame, cornerRadius: min(frame.width, frame.height) * 0.32)
            g.fill(plate, with: .color(active ? (c.pressedControl == nil ? iris : rose).opacity(0.42) : ink.opacity(0.43)))
            g.stroke(plate, with: .color(gold.opacity(active ? 1 : 0.38)), lineWidth: active ? 1 : 0.6)
        }
        button(c.pinButton, control == .pin)
        button(c.addButton, control == .add)
        button(c.settingsButton, control == .settings)
        let rim = l.rim.inset(by: 0.65).path(in: l.bounds)
        let end = CGPoint(x: l.bounds.width, y: l.bounds.height)
        g.stroke(rim, with: .linearGradient(brass, startPoint: .zero, endPoint: end), lineWidth: 1.2)
    }

    static func lens(_ g: inout GraphicsContext, _ lens: Lens, distance: Double) {
        let colors = groups[lens.index % groups.count]
        let phase = lens.phase(distance)
        let disc = Path(ellipseIn: lens.bounds)
        g.fill(Path(ellipseIn: lens.bounds.insetBy(dx: -1.25, dy: -1.25)), with: .color(ink))
        g.stroke(disc, with: .linearGradient(Gradient(colors: [gold, colors[0], gold]),
            startPoint: lens.bounds.origin, endPoint: CGPoint(x: lens.bounds.maxX, y: lens.bounds.maxY)), lineWidth: 0.9)
        var local = g
        local.translateBy(x: lens.center.x, y: lens.center.y)
        local.scaleBy(x: lens.radius, y: lens.radius)
        local.rotate(by: .radians(phase.angle))
        rosette(&local, count: lens.radius < 7 ? 4 : (lens.radius < 10 ? 5 : 6),
                colors: colors, fold: phase.fold, cut: phase.cut)
    }

    // Each spoke reflects an identical pair of facets around its radial axis.
    // The inner joint slides as the outer kite widens, opening a second star in the gaps.
    static func rosette(_ g: inout GraphicsContext, count: Int, colors: [Color], fold: Double, cut: Double) {
        let half = Double.pi / Double(count)
        let joint = (count == 4 ? 0.53 : 0.47) + 0.105 * fold
        let shoulder = (count == 4 ? 0.55 : 0.62) - 0.08 * fold
        let aperture = half * (0.68 + 0.18 * cut)
        let notch = (count == 4 ? 0.85 : 0.73) + 0.10 * cut
        let tip = CGPoint(x: 0, y: 0.97)
        let mid = CGPoint(x: 0, y: joint)
        let shoulderPt = CGPoint(x: sin(aperture) * shoulder, y: cos(aperture) * shoulder)
        let peak = CGPoint(x: sin(half) * notch, y: cos(half) * notch)
        let innerRadius = count == 4 ? 0.21 : 0.30
        let foot = CGPoint(x: innerRadius * sin(half), y: innerRadius * cos(half))
        let outer = polygon([tip, shoulderPt, mid])
        let inner = polygon([foot, mid, shoulderPt])
        let wing = polygon([foot, shoulderPt, peak])
        let flash = polygon([tip, shoulderPt, peak])
        let heart = polygon([.zero, mid, foot])
        // Batch all reflections of each colour into a single fill.
        func reflect(_ triangle: Path) -> Path {
            var pair = triangle
            pair.addPath(triangle, transform: CGAffineTransform(scaleX: -1, y: 1))
            var ring = Path()
            for i in 0..<count {
                ring.addPath(pair, transform: CGAffineTransform(rotationAngle: Double(i) * 2 * half))
            }
            return ring
        }
        g.fill(reflect(wing), with: .color(colors[2].opacity(0.94)))
        g.fill(reflect(flash), with: .color(colors[1].opacity(0.57 + 0.17 * fold)))
        g.fill(reflect(outer), with: .radialGradient(
            Gradient(colors: [colors[0], colors[0], pearl]), center: .zero, startRadius: joint, endRadius: 1))
        g.fill(reflect(inner), with: .color(colors[1].opacity(0.94)))
        g.fill(reflect(heart), with: .radialGradient(
            Gradient(colors: [gold, colors[3], colors[3]]), center: .zero, startRadius: 0, endRadius: joint))
    }

    static func bloom(_ g: inout GraphicsContext, _ r: CGRect, open: Double,
                      turn: Double, side: Bool, pressed: Bool, leaving: Bool = false) {
        let radius = min(r.width, r.height) * 0.5
        var local = g
        local.translateBy(x: r.midX, y: r.midY)
        let scale = (0.63 + 0.37 * open) * (pressed ? 0.93 : 1)
        local.scaleBy(x: scale, y: scale)
        local.opacity = leaving ? open : 0.8 + 0.2 * open
        let halo = CGRect(x: -r.width / 2, y: -r.height / 2, width: r.width, height: r.height)
        local.fill(Path(ellipseIn: halo), with: .radialGradient(
            Gradient(colors: [rose.opacity(0.9), iris.opacity(0.82), sky.opacity(0.22)]),
            center: .zero, startRadius: 0, endRadius: max(r.width, r.height) * 0.5))
        // Opposed spear-shaped petals catch the brass light outside the text area.
        let reach = max(r.width, r.height) / 2
        var crown = local
        if side { crown.rotate(by: .degrees(90)) }
        crown.scaleBy(x: (side ? r.height : r.width) / 2, y: (side ? r.width : r.height) / 2)
        for _ in 0..<2 {
            for sign in [-1.0, 1.0] {
                let tip = CGPoint(x: 0, y: 1)
                let base = CGPoint(x: 0, y: 0.47)
                let elbow = CGPoint(x: sign * 0.41, y: 0.79)
                let end = CGPoint(x: sign * 0.82, y: 0.89)
                crown.fill(polygon([tip, base, elbow]), with: .color(rose.opacity(0.88)))
                crown.fill(polygon([tip, elbow, end]), with: .color(gold.opacity(0.97)))
                crown.fill(polygon([elbow, end, CGPoint(x: sign * 0.42, y: 0.46)]),
                           with: .color(rose.opacity(0.93)))
            }
            crown.scaleBy(x: 1, y: -1)
        }
        if reach > radius * 1.18 {
            var wings = local
            if r.height > r.width { wings.rotate(by: .degrees(90)) }
            for _ in 0..<2 {
                for _ in 0..<2 {
                    let a = CGPoint(x: radius * 0.54, y: 0)
                    let b = CGPoint(x: reach * 0.55, y: radius * 0.44)
                    let d = CGPoint(x: reach * 0.94, y: 0)
                    let e = CGPoint(x: reach * 0.64, y: 0)
                    let f = CGPoint(x: reach * 0.69, y: radius * 0.76)
                    wings.fill(polygon([a, b, e]), with: .color(rose.opacity(0.7)))
                    wings.fill(polygon([e, b, d]), with: .color(iris.opacity(0.88)))
                    wings.fill(polygon([b, d, f]), with: .color(sky.opacity(0.56)))
                    wings.fill(polygon([a, b, f]), with: .color(jade.opacity(0.37)))
                    wings.scaleBy(x: 1, y: -1)
                }
                wings.scaleBy(x: -1, y: 1)
            }
        }
        local.rotate(by: .degrees(-18 + turn * 26))
        local.scaleBy(x: radius, y: radius)
        rosette(&local, count: 8, colors: [gold, rose, iris, jade],
                fold: 1 - 2 * turn, cut: 0.72 - turn)
    }
}
