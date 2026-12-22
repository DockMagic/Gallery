import SwiftUI
import DockMagicKit

extension Color {
    static func pond(_ rgb: Int, _ opacity: Double = 1) -> Color {
        Color(red: Double((rgb >> 16) & 255) / 255,
              green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255, opacity: opacity)
    }
}

struct Mooring {
    let point: CGPoint
    let diameter: CGFloat
    let index: Int
}

struct Shore {
    let side: Bool
    let bounds: CGRect
    let breadth: CGFloat
    let bank: Path
    let decor: [Mooring]
    let visitor: Mooring?
    let clearWater: CGRect

    func spread(tiles: [CGRect], focus: Int?) -> CGFloat {
        guard let f = focus, tiles.indices.contains(f) else { return 0 }
        var limit = breadth * 2.7
        for index in [f-3, f+3] where tiles.indices.contains(index) {
            let a = tiles[f], b = tiles[index]
            let separation = side ? max(b.minY - a.maxY, a.minY - b.maxY)
                                  : max(b.minX - a.maxX, a.minX - b.maxX)
            limit = min(limit, max(0, separation - 2))
        }
        return limit
    }

    init(_ c: SkinContext) {
        self.init(size: c.size, vertical: c.edge != .bottom, tiles: c.tiles,
                  keepOut: [c.separator, c.pinButton, c.addButton, c.settingsButton].compactMap { $0 })
    }

    init(size: CGSize, vertical: Bool, tiles: [CGRect], keepOut: [CGRect]) {
        let b = vertical ? size.width : size.height
        let length = vertical ? size.height : size.width
        let frame = CGRect(origin: .zero, size: size)
        let radius = min(0.36 * b, length / 2)
        bounds = frame
        breadth = b
        side = vertical
        let outline = Path(roundedRect: frame, cornerRadius: radius, style: .continuous)
        bank = outline

        func start(_ r: CGRect) -> CGFloat { vertical ? r.minY : r.minX }
        func end(_ r: CGRect) -> CGFloat { vertical ? r.maxY : r.maxX }
        let sorted = tiles.sorted { start($0) < start($1) }
        let first = sorted.first.map(start) ?? 0
        let lo = keepOut.map(end).filter { $0 <= first }.max() ?? 0
        let hi = keepOut.map(start).filter { $0 > first }.min() ?? length
        clearWater = vertical ? CGRect(x: 0, y: lo, width: b, height: max(0, hi - lo))
                              : CGRect(x: lo, y: 0, width: max(0, hi - lo), height: b)

        // A flower uses the open pocket between two oval shoulders. Limit its
        // footprint by both neighbours and keep the entire silhouette in the bank.
        var flowers: [Mooring] = []
        var roosts: [Mooring] = []
        for (i, pair) in zip(sorted, sorted.dropFirst()).enumerated() {
            let (a, z) = pair
            let gap = start(z) - end(a)
            guard gap >= 0 else { continue }
            let middle = (end(a) + start(z)) / 2
            let short = min(end(a) - start(a), end(z) - start(z))
            let diameter = min(max(13, b * 0.34), gap + (vertical ? 16 : 15), short * 0.5, 34)
            let far = [false, true, true, false, true, false, false][i % 7]
            func place(_ d: CGFloat, _ trailing: Bool) -> Mooring? {
                let offset = d / 2 + 2
                let cross = trailing ? b - offset : offset
                let p = vertical ? CGPoint(x: cross, y: middle) : CGPoint(x: middle, y: cross)
                let box = CGRect(x: p.x - d/2, y: p.y - d/2, width: d, height: d)
                guard d >= 13, middle - d/2 > radius, middle + d/2 < length - radius,
                      b >= 2 * d + 3, !keepOut.contains(where: { box.insetBy(dx: -2, dy: -2).intersects($0) })
                else { return nil }
                return Mooring(point: p, diameter: d, index: i)
            }
            if let flower = place(diameter, far) { flowers.append(flower) }
            if let perch = place(min(b * 0.43, gap + 22, short * 0.54, 38), !far) {
                roosts.append(perch)
            }
        }
        // For a lone tile, use the small bays beside the start or end of the pad.
        if sorted.count == 1, let tile = sorted.first {
            let lengthLimit = (end(tile) - start(tile)) * 0.5
            let d = min(max(13, b * (vertical ? 0.26 : 0.3)), vertical ? 17 : 19, lengthLimit)
            if d >= 13 {
                let overhang: CGFloat = vertical && d <= 16 ? 6.75 : d - 6
                for along in [end(tile) + overhang - d/2, start(tile) - d/2 + 7] {
                    let inset = vertical ? b * 0.221 : d/2 + 4
                    for cross in [inset, b - inset] {
                        let p = vertical ? CGPoint(x: cross, y: along) : CGPoint(x: along, y: cross)
                        let box = CGRect(x: p.x-d/2, y: p.y-d/2, width: d, height: d)
                        let corners = [box.minX, box.maxX].flatMap { x in
                            [CGPoint(x: x, y: box.minY), CGPoint(x: x, y: box.maxY)]
                        }
                        if corners.allSatisfy({ outline.contains($0) }),
                           !keepOut.contains(where: { box.insetBy(dx: -1, dy: -1).intersects($0) }) {
                            let bay = Mooring(point: p, diameter: d, index: 0)
                            if flowers.isEmpty { flowers.append(bay) }
                            else if roosts.isEmpty { roosts.append(bay) }
                        }
                    }
                }
            }
        }
        let chosen = roosts.isEmpty ? nil : roosts[roosts.count / 2]
        visitor = chosen
        decor = flowers.filter { flower in
            flowers.count <= 2 || flower.index != chosen?.index && flower.index % 4 != 1
        }
    }
}

enum Tide {
    static let cycle = 5.6
    static func phase(_ age: Double, delay: Double, period: Double = cycle) -> Double? {
        guard age >= delay else { return nil }
        return ((age - delay) / period).truncatingRemainder(dividingBy: 1)
    }

    static func pose(age: Double, distance: Int) -> (lift: Double, tilt: Double) {
        let step = abs(distance)
        guard step <= 2, let phase = phase(age, delay: [0, 0.8, 1.85][step]) else { return (0, 0) }
        let wave = sin(phase * 2 * .pi)
        if step == 0 { return (-0.031 * wave, 0.009 * wave) }
        let sway = wave * sin(phase * .pi) * (step == 1 ? 1.0 : 0.55)
        return (-0.018 * sway, (distance < 0 ? -0.068 : 0.068) * sway)
    }

    static func visit(_ t: Double) -> Double {
        let p = (t + 1).truncatingRemainder(dividingBy: 36)
        guard p < 14 else { return 0 }
        let u = min(1, p / 3, (14 - p) / 3)
        return u * u * (3 - 2 * u)
    }
}
