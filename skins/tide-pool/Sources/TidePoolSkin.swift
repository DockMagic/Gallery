import DockMagicKit
import SwiftUI

struct TidePoolSkin: DockSkin {
    let id = "tide-pool"
    let name = "Tide Pool"

    static let focusFill = sea(0x219999, 0.10)
    static let downFill = sea(0x06313e, 0.26)
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: Self.focusFill,
                   pressed: Self.downFill, selected: sea(0x23968e, 0.07),
                   text: .white, secondaryText: .white, separator: sea(0xbcfffb, 0.58))
    }

    func background(_ c: SkinContext) -> some View { PoolView(c: c) }
}

func sea(_ rgb: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: opacity)
}

struct PoolLayout {
    let vertical: Bool
    let length, depth: CGFloat
    let tiles: [CGRect]
    let bounds: [CGRect]
    let life: [Resident]
    let hover: Int?
    let pressed: Bool
    let nearest: Int?

    init(_ c: SkinContext) {
        self.init(vertical: c.edge != .bottom, size: c.size, frames: c.tiles,
                  obstacles: c.occupied + [c.separator].compactMap { $0 },
                  hovered: c.hoveredIndex, pressed: c.pressedIndex)
    }

    // All art is drawn with x along the coast and y across the water.
    init(vertical: Bool, size: CGSize, frames: [CGRect], obstacles: [CGRect],
         hovered: Int?, pressed: Int?) {
        func local(_ r: CGRect) -> CGRect {
            vertical ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
        }
        self.vertical = vertical
        length = vertical ? size.height : size.width
        depth = vertical ? size.width : size.height
        let rects = frames.map(local)
        tiles = rects
        bounds = obstacles.map(local)
        let active = (pressed ?? hovered).flatMap { rects.indices.contains($0) ? $0 : nil }
        hover = active
        self.pressed = pressed != nil
        let residents = Resident.place(in: rects, avoiding: bounds, depth: depth)
        life = residents
        nearest = active.flatMap { Resident.closest(to: rects[$0], in: residents) }
    }

    func orient(_ g: inout GraphicsContext) {
        if vertical { g.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
    }
}

struct Resident {
    enum Kind { case anemone, star, limpet }
    let kind: Kind
    let center: CGPoint
    let lower: Bool
    let tint: Int
    let scale: CGFloat
    let footprint: CGSize

    var area: CGRect {
        CGRect(x: center.x - footprint.width/2, y: center.y - footprint.height/2,
               width: footprint.width, height: footprint.height)
    }

    // The two rims at each gap are separate perches. Keep every control clear.
    static func place(in tiles: [CGRect], avoiding bounds: [CGRect], depth: CGFloat) -> [Resident] {
        let sorted = tiles.sorted { $0.minX < $1.minX }
        let controls = bounds.filter { !tiles.contains($0) }
        let slots = zip(sorted, sorted.dropFirst()).compactMap { a, b -> CGFloat? in
            guard b.minX - a.maxX >= 3 else { return nil }
            let x = (a.maxX + b.minX) / 2
            guard !controls.contains(where: { $0.minX <= x && $0.maxX >= x }) else { return nil }
            return x
        }
        var result = [Resident]()
        func add(_ kind: Kind, _ x: CGFloat, _ lower: Bool, _ tint: Int = 0) {
            let scale = min(1, depth / 36)
            let w: CGFloat = kind == .anemone ? 27 : (kind == .star ? 19 : 16)
            let h: CGFloat = kind == .anemone ? 17 : (kind == .star ? 16 : 12)
            let y = h * scale/2
            let animal = Resident(kind: kind, center: CGPoint(x: x, y: lower ? depth-y : y),
                                  lower: lower, tint: tint, scale: scale,
                                  footprint: CGSize(width: w*scale, height: h*scale))
            guard animal.area.minX >= 0,
                  !controls.contains(where: { $0.intersects(animal.area) }),
                  !result.contains(where: { $0.area.intersects(animal.area) }) else { return }
            result.append(animal)
        }
        for (i, x) in slots.enumerated() {
            let lower = i % 4 >= 2
            if i.isMultiple(of: 2) || i == slots.count - 1 {
                add(.anemone, x, lower, (i / 2) % 2)
            }
            if slots.count == 1 {
                add(.star, x, true)
                add(.limpet, x - 18*min(1, depth/36), true)
            } else if i == 1 {
                add(.star, x, true)
            }
            if slots.count == 2 && i == 0 { add(.limpet, x, true) }
            if slots.count > 2 && i == slots.count - 1 { add(.limpet, x, !lower) }
            if i == 3 && slots.count > 4 { add(.limpet, x, false) }
        }
        return result
    }

    static func closest(to tile: CGRect, in residents: [Resident]) -> Int? {
        func distance(_ i: Int) -> CGFloat {
            let p = residents[i].center
            return hypot(p.x - tile.midX, p.y - tile.midY)
        }
        return residents.indices.filter { residents[$0].kind == .anemone }
            .min { distance($0) < distance($1) }
    }
}

struct Disturbance {
    var start: Double = -.infinity
    var tile: Int?
    var opening: Int?
    var previous: [Int: Double] = [:]

    func moved(to pool: PoolLayout, at t: Double) -> Self {
        var values: [Int: Double] = [:]
        for i in pool.life.indices where pool.life[i].kind == .anemone {
            let value = bloom(i, at: t)
            if value > 0 { values[i] = value }
        }
        return Self(start: t, tile: pool.hover, opening: pool.nearest, previous: values)
    }

    static func ease(_ x: Double) -> Double {
        let v = min(1, max(0, x))
        return v * v * (3 - 2 * v)
    }

    func bloom(_ i: Int, at t: Double) -> Double {
        let from = previous[i] ?? 0
        if opening == i { return from + (1 - from) * Self.ease((t - start) / 0.64) }
        return from * (1 - Self.ease((t - start) / 0.86))
    }

    func wave(_ n: Int, at t: Double) -> (radius: Double, alpha: Double)? {
        let u = (t - start - Double(n) * 0.34) / 2.25
        guard u >= 0, u < 1 else { return nil }
        return (0.08 + 2.05 * u * (1.35 - 0.35 * u),
                Self.ease(u * 7) * (1 - Self.ease(u)) * (n == 0 ? 1 : 0.60))
    }
}

private struct PoolView: View {
    let c: SkinContext
    @State private var disturbance = Disturbance()
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let pool = PoolLayout(c)
        ZStack {
            Canvas { g, _ in
                pool.orient(&g)
                pool.drawBed(&g)
            }
            DMAnimation(c, fps: 8) { t in
                WaterSurface(pool: pool, t: t, event: disturbance, still: still || t == 0)
                    .onChange(of: pool.hover) { _, _ in
                        disturbance = disturbance.moved(to: pool, at: t)
                    }
            }
        }
    }
}

struct WaterSurface: View {
    let pool: PoolLayout
    let t: Double
    let event: Disturbance
    let still: Bool

    var body: some View {
        Canvas { g, _ in
            pool.orient(&g)
            pool.sunlight(&g, time: t)
            pool.ripples(&g, time: t, event: event, still: still)
            pool.response(&g, time: t, event: event, still: still)
        }
    }
}
