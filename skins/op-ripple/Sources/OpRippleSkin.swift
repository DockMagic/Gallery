import DockMagicKit
import SwiftUI

struct OpRippleSkin: DockSkin {
    let id = "op-ripple"
    let name = "Op Ripple"
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .black, secondaryText: .black, separator: .black)
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: RippleLayout.cornerRadius) }

    func background(_ c: SkinContext) -> some View { OpRippleSkinBackground(c: c) }
}

// Dimensions in points. The long coordinate follows the order of the tiles.
struct RippleLayout {
    let side: Bool
    let length: CGFloat
    let breadth: CGFloat
    let tiles: [CGRect]
    let faces: [CGRect]
    static let cornerRadius: CGFloat = 14

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        side = vertical
        length = vertical ? c.size.height : c.size.width
        breadth = vertical ? c.size.width : c.size.height
        func convert(_ r: CGRect) -> CGRect {
            vertical ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
        }
        // Leave the widgets in their native positions. Only the white plates
        // move inward, exposing more of the pattern along both side margins.
        faces = c.tiles.map { frame in
            guard vertical else { return frame }
            return frame.insetBy(dx: min(3.5, frame.width * 0.05), dy: min(1.25, frame.height * 0.03))
        }
        tiles = faces.map(convert)
    }

    // Extend through both control areas, including when there are no tiles.
    var gaps: [(CGRect, CGRect)] {
        let lead = CGRect(x: 0, y: 0, width: 0, height: breadth)
        let tail = CGRect(x: length, y: 0, width: 0, height: breadth)
        let slots = [lead] + tiles.sorted { $0.midX < $1.midX } + [tail]
        return zip(slots, slots.dropFirst()).filter { pair in
            pair.1.minX - pair.0.maxX >= 3.5
        }
    }

    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        side ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across)
    }

    func radius(_ r: CGRect) -> CGFloat {
        min(side ? 16 : 19, r.height * 0.28, r.width * 0.3)
    }

    // Map the corner squares onto quarter discs. Adjacent cells share the same
    // curved boundary, including the cells that touch the ends of the Dock.
    func roundedPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let r = min(Self.cornerRadius, breadth / 2, length / 2)
        let dx = r - min(x, length - x)
        let dy = r - min(y, breadth - y)
        guard r > 0, dx > 0, dy > 0 else { return point(x, y) }
        let u = r - dx * sqrt(max(0, 1 - dy * dy / (2 * r * r)))
        let v = r - dy * sqrt(max(0, 1 - dx * dx / (2 * r * r)))
        return point(x < r ? u : length - u, y < r ? v : breadth - v)
    }

    // The grid fans open at the four rounded shoulders of each gap.
    func gridPoint(_ a: CGRect, _ b: CGRect, u: CGFloat, v: CGFloat) -> CGPoint {
        let amplitude: CGFloat = a.width == 0 || b.width == 0 ? 0.066 : 0.033
        let y = breadth * (0.5 + 0.5 * v + amplitude * sin(.pi * v) * cos(.pi * u))
        func retreat(_ r: CGRect) -> CGFloat {
            let radius = self.radius(r)
            let depth = min(y - r.minY, r.maxY - y)
            if depth >= radius { return 0 }
            // Limit the slope at the shoulder so the first row of checks
            // widens gradually instead of turning abruptly at the plate.
            let t = max(0, depth / radius)
            return radius * (1 - t) * (1 - t) / (1 + 1.5 * t)
        }
        let lo = a.maxX - retreat(a)
        let hi = b.minX + retreat(b)
        let fraction = u + 0.055 * sin(.pi * u) * sin(.pi * v * 1.6)
        return roundedPoint(lo + (hi - lo) * fraction, y)
    }

    func checkerboard() -> (ground: Path, ink: Path) {
        var ground = Path()
        var ink = Path()
        for (a,b) in gaps {
            let gap = b.minX - a.maxX
            let endSection = a.width == 0 || b.width == 0
            let pitch: CGFloat = endSection ? 7.5 : 3.7
            let columns = max(2, Int((gap / pitch).rounded()))
            let rows = max(5, Int((breadth / 6.4).rounded()))
            let start = a.maxX - radius(a)
            let end = b.minX + radius(b)
            ground.addRect(CGRect(origin: point(start, 0),
                                  size: side ? CGSize(width: breadth, height: end-start)
                                             : CGSize(width: end-start, height: breadth)))
            for row in 0..<rows {
                for col in 0..<columns where (row+col).isMultiple(of: 2) {
                    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                        gridPoint(a,b, u: (CGFloat(col)+x)/CGFloat(columns),
                                  v: 2 * (CGFloat(row)+y)/CGFloat(rows) - 1)
                    }
                    ink.move(to: p(0,0))
                    for step in 1...4 { ink.addLine(to: p(CGFloat(step)/4, 0)) }
                    for step in 1...6 { ink.addLine(to: p(1, CGFloat(step)/6)) }
                    for step in 1...4 { ink.addLine(to: p(1-CGFloat(step)/4, 1)) }
                    for step in 1...6 { ink.addLine(to: p(0, 1-CGFloat(step)/6)) }
                    ink.closeSubpath()
                }
            }
        }
        return (ground, ink)
    }

    static func disc(_ frame: CGRect) -> Path {
        let radius = max(frame.width, frame.height) / 2 + 0.6
        return Path(ellipseIn: CGRect(x: frame.midX - radius, y: frame.midY - radius,
                                      width: radius * 2, height: radius * 2))
    }

    static func divider(_ frame: CGRect) -> Path {
        Path(roundedRect: frame.insetBy(dx: -2.5, dy: -2.5), cornerRadius: 3)
    }

    static let pitch: CGFloat = 8
    static let period: CGFloat = pitch * 14
    static let speed: CGFloat = 0.55
    static func drift(_ time: Double) -> CGFloat {
        (time * speed).truncatingRemainder(dividingBy: period)
    }

    // Sample the same travelling wave on both sides of a face. The inner ends
    // of the stripes refract more than the outer ends as the lens rises.
    static func deflection(_ x: CGFloat, half: CGFloat, depth: CGFloat, lift: CGFloat) -> CGFloat {
        let u = max(-1, min(1, x / half))
        return min(half * 0.20, 7) * sin(.pi * u) * depth * lift
    }
}

struct RippleFringe: View, Animatable {
    let rect: CGRect
    let layout: RippleLayout
    let phase: CGFloat
    var lift: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    func bands() -> Path {
        var bands = Path()
        let pitch = RippleLayout.pitch
        let start = Int(floor((rect.minX - phase) / pitch)) - 4
        let end = Int(ceil((rect.maxX - phase) / pitch)) + 4
        for far in [false, true] {
            let margin = far ? layout.breadth - rect.maxY : rect.minY
            guard margin >= 2 else { continue }
            let depth = margin + 0.5
            func p(_ index: CGFloat, _ t: CGFloat) -> CGPoint {
                let theta = index * .pi / 7
                let skew = depth * (0.9 + 0.72 * cos(theta))
                let x = index * pitch + phase - rect.minX
                    + (far ? -1 : 1) * (sin(theta) * 7 + skew * t * t)
                let shift = RippleLayout.deflection(x - rect.width/2, half: rect.width/2,
                                                    depth: t, lift: lift)
                return layout.point(x + shift, far ? layout.breadth - t * depth : t * depth)
            }
            for n in start...end {
                let k = CGFloat(n)
                bands.move(to: p(k,0))
                bands.addQuadCurve(to: p(k,1), control: p(k,0.15))
                bands.addLine(to: p(k+0.46,1))
                bands.addQuadCurve(to: p(k+0.46,0), control: p(k+0.46,0.15))
                bands.closeSubpath()
            }
        }
        return bands
    }

    var body: some View {
        Canvas { ctx, _ in
            ctx.fill(bands(), with: .color(.black))
        }
        .frame(width: layout.side ? layout.breadth : rect.width,
               height: layout.side ? rect.width : layout.breadth)
        .clipped()
        .position(layout.point(rect.midX, layout.breadth/2))
    }
}

struct OpRippleSkinBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        let layout = RippleLayout(c)
        let checks = layout.checkerboard()
        let easing: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.42)
        let lifts: [CGFloat] = c.tiles.indices.map { i in
            c.pressedIndex == i ? 0.72 : (c.hoveredIndex == i ? 1 : 0)
        }
        ZStack {
            Color.white
            DMAnimation(c, fps: 6) { time in
                let phase = RippleLayout.drift(time)
                ForEach(c.tiles.indices, id: \.self) { i in
                    RippleFringe(rect: layout.tiles[i], layout: layout, phase: phase, lift: lifts[i])
                        .animation(easing, value: lifts[i])
                }
            }
            Canvas { ctx, _ in
                ctx.fill(checks.ground, with: .color(.white))
                ctx.fill(checks.ink, with: .color(.black))
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = layout.faces[i]
                let lift = lifts[i]
                RippleLens(radius: layout.radius(layout.tiles[i]), lift: lift,
                           side: layout.side)
                    .frame(width: r.width + 12, height: r.height + 12)
                    .position(x: r.midX, y: r.midY)
                    .animation(easing, value: lift)
            }
            Canvas { ctx, size in
                if let s = c.separator {
                    ctx.fill(RippleLayout.divider(s), with: .color(.white))
                }
                func button(_ frame: CGRect?, _ active: Bool) {
                    guard let frame else { return }
                    let disc = RippleLayout.disc(frame)
                    ctx.stroke(disc, with: .color(.white), lineWidth: 3.5)
                    ctx.fill(disc, with: .color(.white))
                    ctx.stroke(disc, with: .color(.black), lineWidth: active ? 2.4 : 1.1)
                }
                let active = c.pressedControl ?? c.hoveredControl
                button(c.addButton, active == .add)
                button(c.settingsButton, active == .settings)
                button(c.pinButton, active == .pin)
                let bounds = CGRect(origin: .zero, size: size)
                let rim = Path(roundedRect: bounds, cornerRadius: RippleLayout.cornerRadius)
                ctx.stroke(rim, with: .color(.white), lineWidth: 3.5)
                ctx.stroke(rim, with: .color(.black), lineWidth: 1.8)
            }
        }.clipShape(RoundedRectangle(cornerRadius: RippleLayout.cornerRadius, style: .circular))
    }
}

// Each side of the contour bows away from the face, with tangent arcs at the corners.
struct RippleLens: View, Animatable {
    let radius: CGFloat
    var lift: CGFloat
    let side: Bool
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    var spread: CGFloat { lift * (side ? 2.1 : 2.8) }

    func outerPath(_ rect: CGRect) -> Path {
        let rim = (side ? 1.45 : 1.75) * lift
        return contour(rect.insetBy(dx: -rim, dy: -rim), spread: spread)
    }

    func whiteFace(_ rect: CGRect) -> Path {
        let inset = lift * (side ? 0.45 : 1.45)
        return Path(roundedRect: rect.insetBy(dx: inset, dy: inset),
                    cornerRadius: radius + lift * (side ? 0.5 : 2.5))
    }

    func contour(_ rect: CGRect, spread: CGFloat) -> Path {
        var path = Path()
        let r = min(radius, min(rect.width, rect.height) * 0.39)
        let x = rect.minX, y = rect.minY, right = rect.maxX, bottom = rect.maxY
        let mx = rect.midX, my = rect.midY
        let d = r * 0.46
        let offset = spread * 2
        path.move(to: CGPoint(x: x+r, y: y))
        path.addQuadCurve(to: CGPoint(x: right-r, y: y), control: CGPoint(x: mx, y: y-offset))
        path.addCurve(to: CGPoint(x: right, y: y+r),
                      control1: CGPoint(x: right-d, y: y), control2: CGPoint(x: right, y: y+d))
        path.addQuadCurve(to: CGPoint(x: right, y: bottom-r), control: CGPoint(x: right+offset, y: my))
        path.addCurve(to: CGPoint(x: right-r, y: bottom),
                      control1: CGPoint(x: right, y: bottom-d), control2: CGPoint(x: right-d, y: bottom))
        path.addQuadCurve(to: CGPoint(x: x+r, y: bottom), control: CGPoint(x: mx, y: bottom+offset))
        path.addCurve(to: CGPoint(x: x, y: bottom-r),
                      control1: CGPoint(x: x+d, y: bottom), control2: CGPoint(x: x, y: bottom-d))
        path.addQuadCurve(to: CGPoint(x: x, y: y+r), control: CGPoint(x: x-offset, y: my))
        path.addCurve(to: CGPoint(x: x+r, y: y),
                      control1: CGPoint(x: x, y: y+d), control2: CGPoint(x: x+d, y: y))
        path.closeSubpath()
        return path
    }

    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 6, dy: 6)
            let outer = outerPath(rect)
            if lift > 0 {
                ctx.stroke(outer, with: .color(.white.opacity(lift)), lineWidth: 3.2)
            }
            ctx.fill(outer, with: .color(.black))
            ctx.stroke(outer, with: .color(.black), lineWidth: 1)
            ctx.fill(whiteFace(rect), with: .color(.white))
            if lift > 0 {
                // Paired reflections on the upper left and lower right of the curved rim.
                let glint = contour(rect, spread: spread * 0.55)
                let length = glint.cgPath.boundingBox.width + glint.cgPath.boundingBox.height
                let arc = min(0.28, 56 / length)
                for end in [CGFloat(0.5), 1] {
                    ctx.stroke(glint.trimmedPath(from: end-arc, to: end),
                               with: .color(.white.opacity(lift)),
                               style: StrokeStyle(lineWidth: 1.55, lineCap: .round))
                }
            }
        }
    }
}
