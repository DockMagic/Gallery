import SwiftUI

typealias Point = CGPoint

func wash(_ colors: [Int], _ y: CGFloat, _ end: CGFloat) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(ink)), startPoint: Point(x: 0, y: y),
                    endPoint: Point(x: 0, y: end))
}

func polygon(_ points: [Point]) -> Path {
    Path { path in
        path.addLines(points)
        path.closeSubpath()
    }
}

struct Landscape {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    let plates: [CGRect]
    var terraces: [CGRect] = []
    var objects: [Relic] = []
    var bounds: CGRect { CGRect(origin: .zero, size: size) }

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect]) {
        self.size = size
        self.side = side
        self.tiles = tiles
        self.controls = controls
        // Reserve a plain centre for each Widget. Only the outer padding opens
        // onto the scenery. Controls always reserve their entire original frame.
        plates = tiles.map { tile in
            let dx = min(side ? 2.5 : 4.5, tile.width * 0.115)
            let dy = side ? min(8.5, max(6.8, tile.height * 0.15), tile.height * 0.19)
                          : min(8, tile.height * 0.13)
            return tile.insetBy(dx: dx, dy: dy)
        }
        let obstacles = plates + controls
        func spaces(_ band: CGRect) -> [CGRect] {
            var x = band.minX
            var result: [CGRect] = []
            for box in obstacles.filter({ $0.intersects(band) }).sorted(by: { $0.minX < $1.minX }) {
                if box.minX > x {
                    result.append(CGRect(x: x, y: band.minY, width: box.minX - x, height: band.height))
                }
                x = max(x, box.maxX)
            }
            if band.maxX > x {
                result.append(CGRect(x: x, y: band.minY, width: band.maxX - x, height: band.height))
            }
            return result.filter { $0.width >= 11 }
        }
        let w = size.width, h = size.height
        if side {
            let top = min(46, tiles.map(\.minY).min() ?? h / 2)
            let bottom = max(h - 48, tiles.map(\.maxY).max() ?? h / 2)
            for (n, band) in [CGRect(x: 2, y: 1, width: w - 4, height: top - 2),
                              CGRect(x: 1, y: bottom + 1, width: w - 2, height: h - bottom - 2)].enumerated() {
                guard band.height >= 14 else { continue }
                for (i, gap) in spaces(band).enumerated() {
                    let kind: Relic.Kind = (n + i).isMultiple(of: 2) ? (n == 0 ? .arch : .gate) : .orb
                    if let piece = Relic(kind, gap, depth: 0.70) { objects.append(piece) }
                }
            }
            // Each opening has its own upright sky and vanishing point.
            let sorted = plates.sorted { $0.minY < $1.minY }
            for (i, pair) in zip(sorted, sorted.dropFirst()).enumerated() {
                let band = CGRect(x: 0, y: pair.0.maxY, width: w, height: pair.1.minY - pair.0.maxY)
                guard band.height >= 8, !controls.contains(where: { band.intersects($0) }) else { continue }
                terraces.append(band)
                let kind: Relic.Kind = i.isMultiple(of: 2) && band.height >= 17.35 ? .orb : .arch
                let gap = CGRect(x: band.width * (i.isMultiple(of: 2) ? 0.02 : 0.25),
                                 y: band.minY, width: band.width * 0.73, height: band.height)
                if let piece = Relic(kind, gap, depth: 0.77) { objects.append(piece) }
            }
        } else {
            let gaps = spaces(CGRect(x: 2, y: 2, width: w-4, height: h-4))
            let kinds: [Relic.Kind] = [.orb, .arch, .orb, .gate]
            let end = plates.map(\.maxX).max() ?? 0
            for (i, gap) in gaps.enumerated() {
                let terminal = gap.minX >= end
                let kind: Relic.Kind
                if terminal && gap.width >= 21 {
                    if !objects.contains(where: { $0.kind == .arch }) { kind = .arch }
                    else if !objects.contains(where: { $0.kind == .gate }) { kind = .gate }
                    else { kind = i == gaps.count - 1 ? .orb : .arch }
                } else if terminal {
                    kind = .orb
                } else {
                    kind = kinds[i % kinds.count]
                }
                let depth: CGFloat = kind == .orb ? 0.59 : (i.isMultiple(of: 3) ? 0.70 : 0.65)
                if let piece = Relic(kind, gap, depth: depth) { objects.append(piece) }
            }
        }
    }

    // Equally spaced lines on a plane, projected through a single vanishing point.
    static func depth(_ row: Int, rows: Int) -> CGFloat {
        let z = CGFloat(row) / CGFloat(rows)
        return z / (1.66 - 0.66 * z)
    }

    func floor(_ g: inout GraphicsContext, _ rect: CGRect, _ rows: Int) {
        guard rect.height > 0 else { return }
        let w = rect.width, h = rect.height
        let pitch = min(23, max(13, h * 0.65))
        let spread = min(1.65, 4.6 * h / w)
        let count = Int(ceil(w * (1 + spread) / (2 * pitch))) + 1
        func point(_ col: Int, _ row: Int) -> Point {
            let d = Self.depth(row, rows: rows)
            return Point(x: rect.midX + (CGFloat(col) - 0.5) * pitch * (1 + spread * d) / (1 + spread),
                         y: rect.minY + h * d)
        }
        var checks = Path()
        for j in 0..<rows {
            for i in stride(from: -count + (j % 2), through: count, by: 2) {
                checks.addPath(polygon([point(i,j), point(i+1,j), point(i+1,j+1), point(i,j+1)]))
            }
        }
        g.fill(Path(rect), with: wash([0x753F6F, 0x401F4E, 0x301539], rect.minY, rect.maxY))
        g.fill(checks, with: wash([0x8D5181, 0xB976A0, 0x9D608A], rect.minY, rect.maxY))
    }

    func paintGround(_ g: inout GraphicsContext) {
        let w = size.width, h = size.height
        let top = min(46, tiles.map(\.minY).min() ?? h / 2)
        let bottom = max(h - 48, tiles.map(\.maxY).max() ?? h / 2)
        let horizon = side ? top * 0.51 : h * 0.49
        g.fill(Path(bounds), with: wash([0x241442, 0x4F2A79, 0xB06C9A], 0, horizon))
        if side {
            floor(&g, CGRect(x: 0, y: horizon, width: w, height: top - horizon), 4)
            let line = bottom + (h - bottom) * 0.51
            g.fill(Path(CGRect(x: 0, y: top, width: w, height: line - top)),
                   with: wash([0x27163E, 0x120C26, 0x33204F], top, bottom))
            g.fill(Path(CGRect(x: 0, y: bottom, width: w, height: line - bottom)),
                   with: wash([0x33204F, 0x955385], bottom, line))
            floor(&g, CGRect(x: 0, y: line, width: w, height: h - line), 5)
            for band in terraces {
                let skyline = band.midY
                g.fill(Path(band), with: wash([0x301C50, 0x653D88, 0xAD6895], band.minY, skyline))
                floor(&g, CGRect(x: 0, y: skyline, width: w, height: band.height / 2), 3)
            }
        } else {
            floor(&g, CGRect(x: 0, y: horizon, width: w, height: h - horizon), max(6, Int((h - horizon) / 4.3)))
        }

        for tile in plates {
            let shape = Path(roundedRect: tile, cornerRadius: min(tile.height * 0.16, 7))
            let night = Gradient(stops: [
                .init(color: ink(0x251546).opacity(0.63), location: 0),
                .init(color: ink(0x251546), location: 0.13),
                .init(color: ink(0x180E33), location: 0.64),
                .init(color: ink(0x21102E), location: 0.84),
                .init(color: ink(0x21102E).opacity(side ? 0.8 : 0.53), location: 1)
            ])
            g.fill(shape, with: .linearGradient(night, startPoint: Point(x: 0, y: tile.minY),
                                               endPoint: Point(x: 0, y: tile.maxY)))
        }
        for control in controls where min(control.width,control.height) <= 2 {
            g.fill(Path(control), with: .color(ink(0x25173C)))
        }
    }
}
