import SwiftUI

extension CGPoint {
    static func + (p: Self, q: Self) -> Self { Self(x: p.x + q.x, y: p.y + q.y) }
    static func - (p: Self, q: Self) -> Self { Self(x: p.x - q.x, y: p.y - q.y) }
    static func * (p: Self, k: CGFloat) -> Self { Self(x: p.x * k, y: p.y * k) }
    var length: CGFloat { hypot(x, y) }
    var normal: Self { Self(x: y, y: -x) * (1 / max(0.001, length)) }
}

// Closed curves indexed by distance in points, starting at the west pole.
struct Isobar {
    let points: [CGPoint]
    let distances: [CGFloat]
    var length: CGFloat { distances.last ?? 0 }

    init(_ vertices: [CGPoint]) {
        points = vertices + vertices.prefix(1)
        var d: [CGFloat] = [0]
        for (p,q) in zip(points, points.dropFirst()) {
            d.append((d.last ?? 0) + (p-q).length)
        }
        distances = d
    }

    func at(_ offset: CGFloat) -> CGPoint {
        guard length > 0 else { return .zero }
        let s = offset - floor(offset / length) * length
        var lo = 0
        var hi = points.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if distances[mid] > s { hi = mid } else { lo = mid }
        }
        let part = (s - distances[lo]) / max(0.00001, distances[hi] - distances[lo])
        return points[lo] + (points[hi]-points[lo]) * part
    }

    func arc(_ start: CGFloat, _ span: CGFloat) -> Path {
        var path = Path()
        let n = max(1, Int(ceil(abs(span) / 1.6)))
        path.move(to: at(start))
        for i in 1...n {
            path.addLine(to: at(start + span * CGFloat(i) / CGFloat(n)))
        }
        return path
    }

    var loop: Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

struct Cell {
    let inner: Isobar
    let outer: Isobar
    let limits: CGRect
    let scale: CGFloat
    let compact: Bool
    let topGauge: Bool
    let bottomGauge: Bool

    init(_ tile: CGRect, side: Bool, index: Int, size: CGSize, tiles: [CGRect] = []) {
        let s = max(0.25, (side ? size.width : size.height) / 77)
        scale = s
        let short = side && tile.height < 0.88 * tile.width
        let square = !side && tile.width < 1.32 * tile.height
        compact = short || square
        let phase = CGFloat(index) * 2.39 + 0.45
        // Short side gauges borrow vertical space from the adjacent margins.
        let tall = tile.height > 1.25 * tile.width
        let insetX: CGFloat = side ? (short || tall ? 5.6 : 5.4) : (square ? -0.1 : -0.35)
        let insetY: CGFloat = side ? (short ? -2.65 : (tall ? 10 : 8.1)) : (square ? -0.1 : 6.05)
        let face = tile.insetBy(dx: min(tile.width*0.19, insetX*s),
                                dy: min(tile.height*0.18, insetY*s))
        let half = min(face.height, face.width) * 0.5
        let radius = half * (short ? 0.99 : (square ? 0.996 : (side ? (tall ? 0.71 : 0.525) : 0.52)))
        let a = max(0, face.width - 2*radius)
        let b = max(0, face.height - 2*radius)
        let quarter = radius * .pi / 2
        let total = 2*(a+b) + 4*quarter
        let count = max(80, Int(ceil(total / (1.6*s))))
        var eye: [CGPoint] = []
        var edge: [CGPoint] = []
        for i in 0..<count {
            let u = CGFloat(i) / CGFloat(count)
            let d = u*total
            let angle = u * 2 * .pi
            // Progress round four tangents and four arcs, with a small
            // long-wave deflection shared by both passes of the pen.
            var travel = d + b/2
            var p = CGPoint(x: face.minX, y: face.maxY-radius)
            var n = CGPoint(x: -1, y: 0)
            for j in 0..<4 {
                let theta = CGFloat(j-2) * .pi/2
                let len = j.isMultiple(of: 2) ? b : a
                let tangent = CGPoint(x: -sin(theta), y: cos(theta))
                p = p + tangent * min(travel,len)
                if travel <= len { break }
                travel -= len
                let center = p - n * radius
                let alpha = theta + min(travel,quarter) / max(0.001,radius)
                n = CGPoint(x: cos(alpha), y: sin(alpha))
                p = center + n * radius
                if travel <= quarter { break }
                travel -= quarter
                if j == 3 { p.y -= travel }
            }
            let rhythm = sin(angle*3 + phase) * 0.56 + cos(angle*5 - phase)*0.29
            let sweep = sin(d/(21*s) + phase) * 0.8 + sin(d/(37*s) - phase)*0.64
            let endDistance = min(p.x-face.minX, face.maxX-p.x)
            let bow = min(1, endDistance / (36*s))
            let sway = compact ? rhythm*0.35 : (side ? rhythm*(tall ? 1.32 : 0.80) : abs(n.y)*sweep*bow*1.66)
            let tooth = 0.09 * sin(angle*13 + phase) + 0.05 * sin(angle*21 - phase)
            let point = p + n * (s * (sway + tooth))
            eye.append(point)
            let band: CGFloat = compact ? 3.05 : 3.49 + (side ? 1.0 : 1.12)*abs(n.y)
            let wave = cos(angle*4 + phase)
            let gap: CGFloat
            if side && !compact {
                gap = 3.25 + 0.56*wave + 1.03*abs(n.x*n.y)
            } else {
                gap = band + (compact ? 0.4 : 0.93) * wave + 0.26*sin(angle*7 + phase)
            }
            let margin = side ? 0 : 3.45
            var border = point + n * (gap*s)
            if !compact {
                border.x = min(tile.maxX+margin*s, max(tile.minX-margin*s,border.x))
            }
            edge.append(border)
        }
        inner = Isobar(eye)
        outer = Isobar(edge)
        var room = CGRect(origin: .zero, size:size)
        topGauge = side && tiles.indices.contains(index-1) && tiles[index-1].height < tiles[index-1].width*0.88
        bottomGauge = side && tiles.indices.contains(index+1) && tiles[index+1].height < tiles[index+1].width*0.88
        if side {
            // Allow extra projection into the clear space above and below
            // a side tile, except where a neighbouring gauge uses it.
            let extra: CGFloat = (short ? 8.2 : 2.7)*s
            var top = tile.minY - extra
            var bottom = tile.maxY + extra
            if topGauge { top = tiles[index-1].maxY + 6.9*s }
            if bottomGauge { bottom = tiles[index+1].minY - 6.9*s }
            room = room.intersection(CGRect(x:0,y:top,width:size.width,height:bottom-top))
        } else {
            room = room.intersection(tile.insetBy(dx:-5.25*s,dy:-size.height))
        }
        limits = room.insetBy(dx:0.9*s,dy:0.9*s)
    }

    // Follow the shoulder of a neighbouring circular gauge instead of
    // reserving a rectangular gap across the whole width of the map.
    func clearance(atX x: CGFloat) -> CGRect {
        guard topGauge || bottomGauge else { return limits }
        let r = 37 * scale
        let dx = max(0, abs(x-limits.midX) - 3*scale)
        let relief = min(6*scale, r - sqrt(max(0,r*r-dx*dx)))
        var box = limits
        if topGauge {
            box.origin.y -= relief
            box.size.height += relief
        }
        if bottomGauge { box.size.height += relief }
        return box
    }
}
