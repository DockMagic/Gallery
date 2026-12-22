import SwiftUI
import DockMagicKit

// Stable locations across redraws, including when the pointer changes tiles.
struct RockSeed {
    var value: UInt64
    mutating func next() -> Double {
        value = value &* 6364136223846793005 &+ 1442695040888963407
        return Double(value >> 32) / 4294967296
    }
}

struct Silk {
    let x, root, tip, radius, period, phase: Double
    let color: Color
    let exposed: Bool
    let near: Double

    func light(_ t: Double) -> Double {
        let wave = 0.5 + 0.5 * sin(phase + t * 2 * .pi / period)
        return 0.32 + 0.44 * wave + near * (0.47 - 0.24 * wave)
    }
}

struct Drop {
    let start: CGPoint
    let water: Double

    var duration: Double { max(0.64, 0.64 * sqrt(max(1, water - start.y) / 36)) }
    enum Stage: Equatable {
        case fall(Double)
        case ring(Double)
    }
    func stage(_ age: Double) -> Stage? {
        guard age >= 0 else { return nil }
        if age < duration {
            let u = age / duration
            return .fall(start.y + (water - start.y) * u * u)
        }
        guard age < duration + 1.15 else { return nil }
        return .ring((age - duration) / 1.15)
    }
}

struct Cavern {
    let w, h, scale, water: Double
    let side: Bool
    let occupied: [CGRect]
    let hover: CGRect?
    let shelves: [Double]
    var silk: [Silk] = []
    var drop: Drop?

    init(_ c: SkinContext) {
        w = c.size.width
        h = c.size.height
        side = c.edge != .bottom
        scale = min(1.65, max(0.64, (side ? w / 56 : h / 48)))
        occupied = c.occupied
        let margin = h - (occupied.map(\.maxY).max() ?? 0)
        water = max(0, h - max(1.5, min(margin, (side ? 7 : 5) * scale)))
        hover = c.hoveredIndex.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        shelves = side ? [0] + c.tiles.map { max(0, $0.minY - 4) }.filter { $0 > 0 } : [0]
        guard w > 0, h > 0 else { return }
        for (n, y) in shelves.enumerated() {
            var seed = RockSeed(value: UInt64(727 + 371 * n))
            var x = scale * (3 + 5 * seed.next())
            while x < w - scale {
                let reach = side && min(x, w - x) < 10 * scale
                let depth = reach ? 9 + 16 * seed.next() : 3.6 + 10 * seed.next()
                strand(x, y, depth, &seed)
                if seed.next() < 0.54 && x < w - 5 * scale {
                    strand(x + scale * (2.1 + 1.7 * seed.next()), y, 1.6 + 2.1 * seed.next(), &seed)
                }
                x += (5.8 + 8 * seed.next()) * scale
            }
            if side {
                // Continue the silk down the two walls, outside the labels.
                let inset = min(1.65, 1.5 * scale)
                for edge in [inset, w - inset] {
                    strand(edge, y, 15 + 27 * seed.next(), &seed)
                }
            }
        }
        if !side {
            // Longer threads hang in the open shafts between tiles.
            let frames = occupied.sorted { $0.minX < $1.minX }
            var end = 0.0
            for (i, r) in frames.enumerated() {
                var seed = RockSeed(value: UInt64(421 + i * 103))
                if r.minX - end >= 2.5 {
                    let x = (end + r.minX) * 0.5
                    strand(x, 0, 12 + 12 * seed.next(), &seed)
                }
                end = max(end, r.maxX)
            }
            if w - end > 2.5 {
                var seed = RockSeed(value: 2614)
                strand(end + min(3, (w - end) * 0.5), 0, 16, &seed)
            }
        }
        if let tile = hover {
            let candidates = silk.filter { thread in
                if side { return abs(thread.root - tile.minY) < 7 && min(thread.x, w - thread.x) < 2 }
                return thread.exposed && thread.tip >= 12 * scale && thread.x >= tile.maxX
            }
            let target = side ? (c.edge == .left ? w - 1.5 : 1.5) : tile.maxX
            let match = candidates.min { abs($0.x - target) < abs($1.x - target) }
            let use = match.flatMap { abs($0.x - target) < 10 ? $0 : nil }
            let x = min(w - 1, max(1, use?.x ?? target))
            let y = use?.tip ?? (side ? tile.minY : 6 * scale)
            drop = Drop(start: CGPoint(x: x, y: min(y, water - 2)), water: water)
        }
    }

    // Use the nearest ledges so a tall Dock doesn't stack all its lights in the same strip.
    func reflects(_ s: Silk) -> Bool {
        !side || s.root >= (shelves.last ?? 0) - 75 * scale
    }

    private mutating func strand(_ x: Double, _ y: Double, _ depth: Double, _ seed: inout RockSeed) {
        let root = y + scale * (0.5 + seed.next())
        let tip = min(water - 3 * scale, y + depth * scale)
        guard tip > root, x > 0, x < w else { return }
        let exposed = !occupied.contains { $0.insetBy(dx: -0.5, dy: -0.25).contains(CGPoint(x: x, y: tip)) }
        var near = 0.0
        if let tile = hover {
            let pos = side ? y + 4 : x
            let lo = side ? tile.minY : tile.minX
            let hi = side ? tile.maxY - 6 : tile.maxX
            near = max(0, 1 - max(0, lo - pos, pos - hi) / (18 * scale))
        }
        let color = Color(hue: 0.457 + seed.next() * 0.102, saturation: 0.83, brightness: 1)
        silk.append(Silk(x: x, root: root, tip: tip, radius: scale * (0.6 + seed.next() * 0.66),
                         period: 4.8 + seed.next() * 6.2, phase: seed.next() * 2 * .pi,
                         color: color, exposed: exposed, near: near))
    }
}
