import SwiftUI

// Each vertex records the cell across the edge that ends there.
struct Facet {
    typealias Point = SIMD2<Double>
    struct Vertex {
        var point: Point
        var across: Int
    }
    let site: Point
    var corners: [Vertex]

    // Intersect the convex polygon with the near side of a perpendicular bisector.
    mutating func trim(against other: Point, index: Int, buffer: inout [Vertex]) {
        let normal = other - site
        let midpoint = (site + other) * 0.5
        func distance(_ v: Vertex) -> Double {
            let d = v.point - midpoint
            return d.x * normal.x + d.y * normal.y
        }
        var a = corners.last!
        var da = distance(a)
        buffer.removeAll(keepingCapacity: true)
        for b in corners {
            let db = distance(b)
            if (da > 0) != (db > 0) {
                let p = a.point + (b.point - a.point) * (da / (da - db))
                buffer.append(Vertex(point: p, across: da > 0 ? index : b.across))
            }
            if db <= 0 { buffer.append(b) }
            a = b
            da = db
        }
        swap(&buffer, &corners)
    }

    func touches(_ frame: CGRect) -> Bool {
        // Separating axes of the rectangle and of this clockwise (y down) polygon.
        let center = Point(frame.midX, frame.midY)
        let half = Point(frame.width, frame.height) * 0.5
        var lo = Point(repeating: .infinity)
        var hi = -lo
        var a = corners.last!.point - center
        for v in corners {
            let b = v.point - center
            let d = b - a
            if d.x * a.y - d.y * a.x > abs(d.x) * half.y + abs(d.y) * half.x { return false }
            lo = pointwiseMin(lo, b)
            hi = pointwiseMax(hi, b)
            a = b
        }
        return lo.x <= half.x && lo.y <= half.y && hi.x >= -half.x && hi.y >= -half.y
    }
}

struct Mosaic {
    typealias Point = Facet.Point
    let facets: [Facet]
    let pitch: Double

    static func noise(_ key: Int) -> Double {
        var x = UInt32(truncatingIfNeeded: key) &+ 7517
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        return Double(x ^ (x >> 16)) / 4294967296
    }

    init(size: CGSize, time: Double) {
        let pitch = max(8, min(15, min(size.width, size.height) / 5.1))
        self.pitch = pitch
        let nx = max(1, Int((size.width / pitch).rounded()))
        let ny = max(1, Int((size.height / pitch).rounded()))
        let dx = size.width / Double(nx)
        let dy = size.height / Double(ny)
        var points = [Point]()
        for i in 0..<(nx * ny) {
            func offset(_ key: Int) -> Double {
                let phase = 6.283185307 * Self.noise(key)
                let rate = 0.085 + 0.073 * Self.noise(key + 1)
                return 0.45 * (Self.noise(key + 2) - 0.5) + 0.146 * sin(time * rate + phase)
            }
            func coordinate(_ index: Int, _ count: Int, _ other: Int, _ key: Int) -> Double {
                let drift = offset(key)
                let swap = Self.noise(key + 19511) < 0.19
                let depth = other.isMultiple(of: 2) != swap ? 0.26 : 0.70
                if index == 0 { return depth + drift * 0.55 }
                if index == count - 1 { return Double(count) - depth + drift * 0.55 }
                return Double(index) + 0.5 + drift
            }
            let x = coordinate(i % nx, nx, i / nx, i * 6)
            let y = coordinate(i / nx, ny, i % nx, i * 6 + 3)
            points.append(Point(x * dx, y * dy))
        }

        // Every point has a site in its grid square, at most one diagonal away.
        // A site over two diagonals away cannot bound the current cell.
        let radius = hypot(dx, dy)
        let reach = 2 * radius
        var cells = [Facet]()
        cells.reserveCapacity(points.count)
        var buffer = [Facet.Vertex]()
        for (i, p) in points.enumerated() {
            let left = max(0, p.x - radius), right = min(size.width, p.x + radius)
            let top = max(0, p.y - radius), bottom = min(size.height, p.y + radius)
            var cell = Facet(site: p, corners: [
                .init(point: Point(left, top), across: -1),
                .init(point: Point(right, top), across: -1),
                .init(point: Point(right, bottom), across: -1),
                .init(point: Point(left, bottom), across: -1)
            ])
            let minX = max(0, Int((p.x - reach) / dx))
            let maxX = min(nx - 1, Int((p.x + reach) / dx))
            let minY = max(0, Int((p.y - reach) / dy))
            let maxY = min(ny - 1, Int((p.y + reach) / dy))
            for y in minY...maxY {
                for x in minX...maxX {
                    let j = y * nx + x
                    let d = p - points[j]
                    if i != j && d.x*d.x + d.y*d.y <= reach * reach {
                        cell.trim(against: points[j], index: j, buffer: &buffer)
                    }
                }
            }
            cells.append(cell)
        }
        facets = cells
    }

    // Flood along shared edges only. Start in the middle of the tile and let
    // the final ring wash a little way past its perimeter.
    struct Arrival {
        let hop: Int
        let strength: Double
    }

    func wave(from frame: CGRect) -> [Arrival?] {
        let near = frame.insetBy(dx: -2 * pitch, dy: -2 * pitch)
        var touching = [Bool](repeating: false, count: facets.count)
        var first = -1
        var distance = Double.infinity
        for (i, cell) in facets.enumerated() {
            let p = cell.site
            guard near.contains(CGPoint(x: p.x, y: p.y)), cell.touches(frame) else { continue }
            touching[i] = true
            let d = p - Point(frame.midX, frame.midY)
            let r = d.x*d.x + d.y*d.y
            if r < distance { distance = r; first = i }
        }
        var arrivals = [Arrival?](repeating: nil, count: facets.count)
        guard first >= 0 else { return arrivals }
        var queue = [first]
        arrivals[first] = Arrival(hop: 0, strength: 1)
        var head = 0
        while head < queue.count {
            let i = queue[head]
            head += 1
            let hop = arrivals[i]!.hop + 1
            for v in facets[i].corners {
                let j = v.across
                guard j >= 0, arrivals[j] == nil else { continue }
                if touching[j] {
                    arrivals[j] = Arrival(hop: hop, strength: 1)
                    queue.append(j)
                } else {
                    // Feather just outside the tile so slowly drifting cells
                    // don't switch abruptly as they cross its boundary.
                    let cell = facets[j]
                    let gap = cell.corners.reduce(Double.infinity) { best, v in
                        let x = abs(v.point.x - frame.midX) - frame.width * 0.5
                        let y = abs(v.point.y - frame.midY) - frame.height * 0.5
                        return min(best, max(x, y))
                    }
                    let strength = 1 - Wash.ease(gap / (pitch * 0.64))
                    arrivals[j] = Arrival(hop: hop, strength: strength)
                }
            }
        }
        return arrivals
    }
}
