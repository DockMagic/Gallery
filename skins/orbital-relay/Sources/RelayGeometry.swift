import DockMagicKit
import SwiftUI

// Draw in a single coordinate system. The sky is always at y = 0.
struct RelayLayout {
    let length: CGFloat
    let depth: CGFloat
    let toScreen: CGAffineTransform
    let plates: [CGRect]
    let focus: CGRect?
    let sky: CGFloat
    let ocean: CGFloat
    let bounds: CGRect

    init(_ c: SkinContext) {
        let transform: CGAffineTransform
        switch c.edge {
        case .left:
            transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: c.size.width, ty: 0)
        case .right:
            transform = CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)
        default:
            transform = .identity
        }
        toScreen = transform
        let inverse = transform.inverted()
        let bar = CGRect(origin: .zero, size: c.size).applying(inverse)
        bounds = bar
        length = bar.width
        depth = bar.height
        let frames = c.occupied.map { $0.applying(inverse) }
        plates = frames
        let tiles = c.tiles.map { $0.applying(inverse) }
        let margin = min(10, bar.height * 0.11)
        sky = max(0, min(margin, frames.map(\.minY).min() ?? margin))
        ocean = max(0, min(margin, bar.height - (frames.map(\.maxY).max() ?? 0)))
        if let i = c.pressedIndex ?? c.hoveredIndex, tiles.indices.contains(i) {
            focus = tiles[i]
        } else {
            focus = nil
        }
    }

    // A pair of shallow, crossing tracks in the unobstructed strip.
    func track(_ u: CGFloat, _ index: Int) -> CGFloat {
        let bow = 4 * u * (1 - u)
        return sky * (0.5 + (index == 0 ? 1 : -1) * (0.13 - 0.24 * bow))
    }

    func satellite(_ index: Int, at seconds: Double) -> CGPoint {
        let u = RelayMotion.phase(seconds / RelayMotion.period + (index == 0 ? 0.07 : 0.57))
        let x = (length + 24) * u - 12
        return CGPoint(x: x, y: track(x / max(1, length), index))
    }

    func nearest(_ a: CGPoint, _ b: CGPoint, to tile: CGRect) -> CGPoint {
        let x = tile.midX
        func distance(_ p: CGPoint) -> CGFloat {
            if p.x < 6 || p.x > length - 6 { return .infinity }
            return hypot(x - p.x, tile.minY - p.y)
        }
        return distance(a) <= distance(b) ? a : b
    }

    func horizon(_ u: CGFloat) -> CGFloat {
        depth - ocean * (-0.45 + 1.35 * 4 * u * (1 - u))
    }
}

enum RelayMotion {
    static let period = 65.0
    static let speeds = [0.28, 0.73, 1.55]
    static func phase(_ value: Double) -> Double { value - floor(value) }

    static func daylight(_ hour: Double) -> Double {
        // Local civil time, with a gentle transition through dawn and dusk.
        let sun = cos((hour - 12) * .pi / 12)
        let x = min(1, max(0, 0.5 + 0.92 * sun))
        return x * x * (3 - 2 * x)
    }

    static func light(at date: Date) -> Double {
        let time = Calendar.current.dateComponents([.hour, .minute], from: date)
        return daylight(Double(time.hour ?? 0) + Double(time.minute ?? 0) / 60)
    }

    static func sunColor(_ day: Double) -> Color {
        Color(red: 0.33 + 0.67 * day, green: 0.7 + 0.15 * day, blue: 1 - 0.36 * day)
    }
}

struct StarField {
    let layers: [Path]
    let count: Int
    let span: Double

    init(_ layout: RelayLayout) {
        span = layout.length + 4
        var seed: UInt32 = 41327
        func random() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed) / 4294967296
        }
        count = min(420, max(24, Int(layout.length * layout.depth / 215)))
        var paths = Array(repeating: Path(), count: RelayMotion.speeds.count)
        let distribution = [0, 1, 0, 2, 1, 0]
        for i in 0..<count {
            let k = distribution[i % distribution.count]
            let x = random() * span - 2
            let y = random() * (i % 5 == 0 ? layout.sky : layout.depth)
            let r = 0.49 + Double(k) * 0.22 + random() * 0.29
            paths[k].addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        layers = paths
    }

    func offsets(_ t: Double) -> [Double] {
        RelayMotion.speeds.map { RelayMotion.phase(t * $0 / span) }
    }
}
