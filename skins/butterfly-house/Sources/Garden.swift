import SwiftUI
import DockMagicKit

struct Pose {
    let point: CGPoint
    let angle, spread, scale: Double
}

struct Perch {
    static let duration = 3.8
    let index, first, last: Int
    let side, far: Bool
    let along, width, scale, driftRadius, reach: Double

    func near(_ tile: Int) -> Bool { tile == first || tile == last }

    func pose(time: Double, elapsed: Double?) -> Pose {
        let seed = Double(index) * 2.4
        let rest = 0.81 + 0.19 * cos(time * (1.03 + 0.08 * Double(index % 4)) + seed)
        let u = min(1, max(0, (elapsed ?? 0) / Self.duration))
        // Ease the first and final wing beats. Tilt into each turn and
        // stay in the same gap, tracing two ovals around the tile corner.
        let phase = 4 * Double.pi * (u * u * (3 - 2 * u))
        let lift = (1 - cos(phase)) * 0.5
        let drift = sin(phase) * (far ? -1.0 : 1.0)
        let margin = first == last ? 17.0 : (side ? 16.8 : 14.2)
        let cross = margin * scale + reach * lift
        let x = along + drift * driftRadius
        let y = far ? width - cross : cross
        let flutter = 0.63 + 0.37 * cos(16 * Double.pi * u + seed)
        let beat = min(1, 4 * sin(.pi * u))
        let spread = rest + (flutter - rest) * beat
        let angle = (far ? -0.15 : 0.15) + 0.19 * drift
        let size = scale * (1 - 0.19 * lift - 0.14 * abs(drift))
        return Pose(point: side ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y),
                    angle: angle, spread: spread, scale: size)
    }
}

struct Garden {
    let side: Bool
    let width, length, unit: Double
    let obstacles: [CGRect]
    let spots: [Perch]

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        side = vertical
        let w = vertical ? c.size.width : c.size.height
        let l = vertical ? c.size.height : c.size.width
        width = w
        length = l
        let s = min(1.24, w / 77)
        unit = s
        let controls = [c.pinButton, c.addButton, c.settingsButton, c.separator].compactMap { $0 }
        obstacles = controls
        var places = [Perch]()
        let count = c.tiles.count
        func perch(_ center: Double, _ gap: Double, _ i: Int, _ j: Int, _ far: Bool) {
            // Reserve the entire swept area, including the angled forewing tips.
            let radius = vertical ? 14.5 : 18.5
            var room = min(center - 2, l - center - 2)
            for obstacle in controls {
                let lo = vertical ? obstacle.minY : obstacle.minX
                let hi = vertical ? obstacle.maxY : obstacle.maxX
                room = min(room, max(lo - center, center - hi) - 1)
            }
            let size = min(s, room / radius)
            guard size >= 0.39 else { return }
            let reach = (count == 1 ? -3.8 : (count == 2 ? 8 : 15.0)) * size
            let drift = min(5 * size, max(2.6 * size, gap * 0.45))
            places.append(Perch(index: places.count, first: i, last: j, side: vertical,
                                far: far, along: center, width: w, scale: size,
                                driftRadius: drift, reach: reach))
        }

        for i in c.tiles.indices.dropFirst() {
            if count > 7 && i.isMultiple(of: 2) && i < count - 1 { continue }
            let a = c.tiles[i - 1], b = c.tiles[i]
            let end = vertical ? a.maxY : a.maxX
            let start = vertical ? b.minY : b.minX
            let far = places.count.isMultiple(of: 2) != (c.edge == .right)
            let center = (end + start) / 2
            perch(center, start - end, i - 1, i, far)
            if count == 2 { perch(center, start - end, i - 1, i, !far) }
        }
        if count <= 1 {
            let tile = c.tiles.first
            let start = tile.map { vertical ? $0.minY : $0.minX } ?? l * 0.25
            let end = tile.map { vertical ? $0.maxY : $0.maxX } ?? l * 0.75
            let low = controls.map { vertical ? $0.maxY : $0.maxX }.filter { $0 <= start }.max() ?? 0
            let high = controls.map { vertical ? $0.minY : $0.minX }.filter { $0 >= end }.min() ?? l
            let buffer = (vertical ? 12.25 : 16.0) * s + 2
            perch(max(low + buffer, start), 0, 0, 0, false)
            perch(min(high - buffer, end), 0, 0, 0, true)
        }
        spots = places
    }
}
