import DockMagicKit
import SwiftUI

enum Lab {
    static let teal = Color(red: 0, green: 0.53, blue: 0.51)
    static let ink = Color(red: 0.12, green: 0.20, blue: 0.25)
    static let slate = Color(red: 0.17, green: 0.24, blue: 0.29)

    static let scanOpacity = 0.50

    static func scan(_ time: Double) -> CGFloat? {
        let phase = time.truncatingRemainder(dividingBy: 8)
        return phase < 4 ? phase / 4 : nil
    }

    static func radius(_ rect: CGRect) -> CGFloat {
        min(13, min(rect.width, rect.height) * 0.21)
    }
}

struct CleanRoomSkin: DockSkin {
    let id = "clean-room"
    let name = "Clean Room"
    var colors: SkinColors {
        SkinColors(hover: Lab.teal.opacity(0.08), pressed: Lab.teal.opacity(0.12),
                   selected: Lab.teal.opacity(0.11), text: Lab.ink,
                   secondaryText: Lab.slate, separator: Lab.slate.opacity(0.35))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack {
            Bench(c: c)
            DMAnimation(c, fps: 12) { time in
                if let fraction = Lab.scan(time) {
                    let bottom = c.edge == .bottom
                    let length = bottom ? c.size.width : c.size.height
                    let position = floor(length * fraction) + 0.5
                    ZStack {
                        Rectangle().fill(Lab.teal.opacity(0.035))
                            .frame(width: bottom ? 6 : nil, height: bottom ? nil : 6)
                        Rectangle().fill(Lab.teal.opacity(Lab.scanOpacity))
                            .frame(width: bottom ? 1 : nil, height: bottom ? nil : 1)
                    }
                    .position(x: bottom ? position : c.size.width / 2,
                              y: bottom ? c.size.height / 2 : position)
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                Gauge(geometry: Caliper(tile: c.tiles[i], size: c.size, occupied: c.occupied, vertical: c.edge != .bottom), active: c.hoveredIndex == i || c.pressedIndex == i)
            }
        }
    }
}

private struct Bench: View {
    let c: SkinContext
    var body: some View {
        Canvas { g, size in
            let bounds = CGRect(origin: .zero, size: size)
            g.fill(Path(bounds), with: .linearGradient(
                Gradient(colors: [.white, Color(red: 0.92, green: 0.94, blue: 0.95)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var grid = Path()
            for x in stride(from: CGFloat(0), to: size.width, by: 12) {
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: CGFloat(0), to: size.height, by: 12) {
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
            }
            g.stroke(grid, with: .color(Lab.slate.opacity(0.11)), lineWidth: 0.5)
            for rect in c.occupied {
                let pad = Path(roundedRect: rect, cornerRadius: Lab.radius(rect))
                var shadow = g
                shadow.addFilter(.shadow(color: Lab.ink.opacity(0.20), radius: 2, y: 1.5))
                shadow.fill(pad, with: .color(.white))
                g.stroke(pad, with: .color(Lab.ink.opacity(0.12)), lineWidth: 0.6)
            }
            let bottom = c.edge == .bottom
            let length = bottom ? size.width : size.height
            func point(_ along: CGFloat, _ depth: CGFloat) -> CGPoint {
                if bottom { return CGPoint(x: along, y: size.height - depth) }
                return CGPoint(x: c.edge == .left ? depth : size.width - depth, y: along)
            }
            for i in 0..<max(0, Int((length - 28) / 4)) {
                let x = CGFloat(i * 4 + 16)
                let major = i.isMultiple(of: 10)
                var tick = Path()
                tick.move(to: point(x, 0.35))
                tick.addLine(to: point(x, major ? 2.9 : i.isMultiple(of: 5) ? 2.3 : 1.65))
                g.stroke(tick, with: .color(major ? Lab.teal : Lab.slate.opacity(0.55)),
                         lineWidth: major ? 1 : 0.6)
            }
        }
    }
}

// Use the two gaps along the Dock, so both jaws have the full pad depth.
struct Caliper {
    let tile: CGRect
    let vertical: Bool
    let before, after: CGFloat

    init(tile: CGRect, size: CGSize, occupied: [CGRect], vertical: Bool) {
        self.tile = tile
        self.vertical = vertical
        let start = vertical ? tile.minY : tile.minX
        let end = vertical ? tile.maxY : tile.maxX
        var a = start
        var b = (vertical ? size.height : size.width) - end
        for other in occupied {
            let low = vertical ? other.minY : other.minX
            let high = vertical ? other.maxY : other.maxX
            if high <= start { a = min(a, start - high) }
            if low >= end { b = min(b, low - end) }
        }
        before = max(0, a)
        after = max(0, b)
    }

    func path(open: CGFloat) -> Path {
        let length = vertical ? tile.height : tile.width
        let depth = vertical ? tile.width : tile.height
        let beam = min(23, length * 0.42)
        var path = Path()
        for first in [true, false] {
            let gap = first ? before : after
            let back = min(2.5, gap * 0.48)
            let travel = min(8, gap - back) * open
            func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                let x = first ? u - travel : length - u + travel
                return vertical ? CGPoint(x: tile.minX + v, y: tile.minY + x)
                                : CGPoint(x: tile.minX + x, y: tile.minY + v)
            }
            // Sliding block, tapered outside jaw and flat measuring face.
            path.move(to: point(-back, 0))
            path.addLine(to: point(4, 0))
            path.addLine(to: point(4, min(6, depth * 0.24)))
            path.addLine(to: point(1.6, min(8, depth * 0.32)))
            path.addLine(to: point(1.6, depth * 0.81))
            path.addLine(to: point(0, depth * 0.81))
            path.addLine(to: point(-back, depth * 0.54))
            path.closeSubpath()
            // Cut graduations into the beam.
            path.move(to: point(4, 0.4))
            path.addLine(to: point(beam, 0.4))
            path.addLine(to: point(beam, 3.4))
            var mark = beam - 2
            var major = true
            while mark > 5 {
                let top: CGFloat = major ? 1.3 : 2.25
                path.addLine(to: point(mark, 3.4))
                path.addLine(to: point(mark, top))
                path.addLine(to: point(mark - 0.9, top))
                path.addLine(to: point(mark - 0.9, 3.4))
                major.toggle()
                mark -= 3
            }
            path.addLine(to: point(4, 3.4))
            path.closeSubpath()
        }
        return path
    }
}

private struct Gauge: View {
    let geometry: Caliper
    let active: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        Jaws(geometry: geometry, opening: active ? 0 : 1)
            .fill(Lab.teal)
            .animation(reduce ? nil : .easeInOut(duration: 0.34), value: active)
            .opacity(active ? 1 : 0)
    }
}

private struct Jaws: Shape {
    let geometry: Caliper
    var opening: CGFloat
    var animatableData: CGFloat {
        get { opening }
        set { opening = newValue }
    }
    func path(in rect: CGRect) -> Path { geometry.path(open: opening) }
}
