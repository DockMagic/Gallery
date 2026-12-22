import DockMagicKit
import SwiftUI

struct KaleidoscopeSkin: DockSkin {
    let id = "kaleidoscope"
    let name = "Kaleidoscope"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 11) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Glass.iris.opacity(0.08), text: .white,
                   secondaryText: Glass.pearl, separator: Glass.gold.opacity(0.85))
    }
    func background(_ c: SkinContext) -> some View { KaleidoscopeBar(c: c) }
}

struct Drift {
    static let cruise = 3.0
    static let coast = 5.0
    static let duration = cruise + coast
    var start = Date.timeIntervalSinceReferenceDate
    var offset = 0.0
    var initialSpeed = 1.0

    // Integrate a short acceleration and a smooth coast to rest.
    func speed(_ age: Double) -> Double {
        if age < 1 { return initialSpeed + (1 - initialSpeed) * max(0, age) }
        let u = min(1, max(0, (age - Self.cruise) / Self.coast))
        return 1 - u * u * (3 - 2 * u)
    }
    func distance(_ age: Double) -> Double {
        let a = min(1, max(0, age))
        let ramp = a * (initialSpeed + (1 - initialSpeed) * a / 2)
        let u = min(1, max(0, (age - Self.cruise) / Self.coast))
        let coast = Self.coast * (u - u * u * u * (1 - u / 2))
        return offset + ramp + max(0, min(age, Self.cruise) - 1) + coast
    }
    mutating func resume(at now: Double) {
        let age = now - start
        offset = distance(age)
        initialSpeed = speed(age)
        start = now
    }
    static func ease(_ age: Double, over interval: Double) -> Double {
        let u = min(1, max(0, age / interval))
        return 1 - (1 - u) * (1 - u) * (1 - u)
    }
}

struct KaleidoscopeBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = Drift()
    @State private var running = true
    @State private var lastOpen = 0.0
    @State private var fadingTile: Int?
    @State private var lastTurn = 0.0

    private var focus: Int? { c.pressedIndex ?? c.hoveredIndex }
    var body: some View {
        let layout = BarLayout(c)
        ZStack {
            Canvas { g, _ in Glass.ground(&g, layout) }
            if c.isPreview || reduceMotion || !c.dockVisible {
                jewels(layout, age: 3)
            } else if running {
                DMAnimation(c, fps: 10) { tick in
                    let age = max(0, Date.timeIntervalSinceReferenceDate - drift.start)
                    jewels(layout, age: age)
                        .onChange(of: tick) { _, _ in
                            if age >= Drift.duration { running = false }
                        }
                }
            } else {
                jewels(layout, age: Drift.duration)
            }
            Canvas { g, _ in Glass.finish(&g, layout, c) }
        }
        .onChange(of: focus) { old, _ in
            guard !reduceMotion && c.dockVisible && !c.isPreview else { return }
            let now = Date.timeIntervalSinceReferenceDate
            lastOpen = Drift.ease(now - drift.start, over: 0.82)
            lastTurn = Drift.ease(now - drift.start, over: 2.8)
            fadingTile = old
            drift.resume(at: now)
            running = true
        }
    }

    func jewels(_ layout: BarLayout, age: Double) -> some View {
        let distance = drift.distance(age)
        let open = Drift.ease(age, over: 0.82)
        let turn = Drift.ease(age, over: 2.8)
        let fade = lastOpen * (1 - Drift.ease(age, over: 0.48))
        return Canvas { g, _ in
            if fade > 0, let i = fadingTile, i != focus, let r = layout.flower(i) {
                Glass.bloom(&g, r, open: fade, turn: lastTurn, side: layout.side, pressed: false, leaving: true)
            }
            if let i = focus, let r = layout.flower(i) {
                Glass.bloom(&g, r, open: open, turn: turn, side: layout.side, pressed: c.pressedIndex == i)
            }
            for lens in layout.lenses {
                Glass.lens(&g, lens, distance: distance)
            }
        }
    }
}

struct Lens {
    let center: CGPoint
    let radius: CGFloat
    let index: Int
    var bounds: CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
    }
    func phase(_ t: Double) -> (angle: Double, fold: Double, cut: Double) {
        let seed = Double(index) * 2.37
        let rate = index.isMultiple(of: 2) ? 0.118 : -0.098
        return (seed + t * rate, sin(seed + t * 0.61), cos(seed + t * 0.47))
    }
}

struct BarLayout {
    let bounds: CGRect
    let side: Bool
    let thickness: CGFloat
    let tiles: [CGRect]
    let lenses: [Lens]
    let rim: RoundedRectangle

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        let bar = CGRect(origin: .zero, size: c.size)
        let depth = vertical ? bar.width : bar.height
        bounds = bar
        thickness = depth
        side = vertical
        tiles = c.tiles
        rim = RoundedRectangle(cornerRadius: min(11, depth * 0.24), style: .continuous)

        // Measure along the bar. Only the outside few points of a plate may
        // enter a setting. The cutouts in Glass.finish keep the rim unbroken.
        func low(_ r: CGRect) -> CGFloat { vertical ? r.minY : r.minX }
        func high(_ r: CGRect) -> CGFloat { vertical ? r.maxY : r.maxX }
        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            vertical ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across)
        }
        let frames = c.tiles.sorted { low($0) < low($1) }
        let reserved = [c.separator, c.pinButton, c.addButton, c.settingsButton].compactMap { $0 }
        // Reserve entire pixels for the label, even with fractional tile origins.
        // Half a point covers the outward half of the wheel's brass stroke.
        func before(_ r: CGRect) -> CGFloat { floor(low(r) + 4) - 0.5 }
        func after(_ r: CGRect) -> CGFloat { ceil(high(r) - 4) + 0.5 }
        let minimum: CGFloat = 4.5
        var result = [Lens]()
        func fit(_ p: CGPoint, limit: CGFloat) -> CGFloat {
            let corner = min(11, depth * 0.24)
            let dx = abs(p.x - bar.midX) - bar.width / 2 + corner
            let dy = abs(p.y - bar.midY) - bar.height / 2 + corner
            let edge = corner - hypot(max(0, dx), max(0, dy)) - min(0, max(dx, dy))
            var radius = min(limit, edge - 2.75)
            for r in reserved {
                let x = max(0, r.minX - p.x, p.x - r.maxX)
                let y = max(0, r.minY - p.y, p.y - r.maxY)
                radius = min(radius, hypot(x, y) - (r == c.separator ? 1.75 : 2.75))
            }
            return radius
        }
        func add(_ p: CGPoint, radius: CGFloat) {
            guard radius >= minimum else { return }
            result.append(Lens(center: p, radius: radius, index: result.count))
        }
        // Search only the two end pockets, once per layout. Prefer a centred
        // wheel or a matched pair when a pin occupies the middle of the bar.
        func decorateEnd(_ first: CGFloat, _ last: CGFloat) {
            guard last - first >= 2 * minimum else { return }
            var best: CGFloat = 0
            var centers = [CGPoint]()
            let step = max(0.5, (last - first) / 120)
            for pos in stride(from: first + minimum, through: last - minimum, by: step) {
                let cap = min(pos - first, last - pos, depth * 0.38)
                if cap <= best { continue }
                let middle = point(pos, depth / 2)
                let single = fit(middle, limit: cap)
                // A narrow end next to the first label has room only in the corners.
                if single > best && (last - first >= 17 || depth < 4 * minimum + 12) {
                    best = single
                    centers = [middle]
                }
                for cross in stride(from: minimum + 2, through: depth / 2 - minimum - 1.5, by: 0.5) {
                    let a = point(pos, cross), b = point(pos, depth - cross)
                    let limit = min(cap, depth / 2 - cross - 1.5)
                    let pair = min(fit(a, limit: limit), fit(b, limit: limit))
                    if pair > best + 0.01 {
                        best = pair
                        centers = [a, b]
                    }
                }
            }
            for p in centers { add(p, radius: best) }
        }
        if let first = frames.first, let last = frames.last {
            decorateEnd(0, before(first))
            for (a, b) in zip(frames, frames.dropFirst()) {
                let pos = (after(a) + before(b)) / 2
                let cap = min(depth * 0.36, (before(b) - after(a)) / 2)
                if depth >= 4 * cap + 12 {
                    // Leave the centre line free for labels, gauges and icons.
                    for cross in [cap + 4, depth - cap - 4] {
                        let p = point(pos, cross)
                        add(p, radius: fit(p, limit: cap))
                    }
                } else {
                    let p = point(pos, depth / 2)
                    add(p, radius: fit(p, limit: cap))
                }
            }
            decorateEnd(after(last), high(bar))
        } else {
            decorateEnd(0, high(bar))
        }
        lenses = result
    }

    func flower(_ index: Int) -> CGRect? {
        guard tiles.indices.contains(index) else { return nil }
        let r = tiles[index]
        let inset = bounds.insetBy(dx: 2, dy: 2)
        let width = min(r.width + (side ? 2 : 0), 2 * min(r.midX - inset.minX, inset.maxX - r.midX))
        let height = min(r.height + (side ? 0 : 4), 2 * min(r.midY - inset.minY, inset.maxY - r.midY))
        guard min(width, height) > 0 else { return nil }
        return CGRect(x: r.midX - width / 2, y: r.midY - height / 2, width: width, height: height)
    }
}
