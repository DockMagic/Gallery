import SwiftUI

struct Slice {
    let center: CGPoint
    let radius: CGFloat
    let face: Int
    let angle: Double
    let pivot: CGPoint
    let swing: CGFloat
    var exposed: Bool { swing == 0 }
    var tint: Color { Color(cgColor: Cane.color(Cane.colors[face % Cane.colors.count].petal)) }

    func turned(at time: Double) -> (CGPoint, Double) {
        let phase = time * 1.42 + (pivot.x + pivot.y) * 0.038
        let wave = sin(phase)
        let a = swing * wave
        let x = center.x - pivot.x
        let y = center.y - pivot.y
        return (CGPoint(x: pivot.x + x*cos(a) - y*sin(a), y: pivot.y + x*sin(a) + y*cos(a)),
                angle + 0.52 * wave)
    }
}

struct Inlay {
    var pieces = [Slice]()
    let bounds: CGRect
    let side: Bool
    let thickness: CGFloat
    let corner: CGFloat
    let controls: [CGRect]
    let divider: CGRect?

    func plateRadius(_ rect: CGRect) -> CGFloat {
        min(thickness * (side ? 0.24 : 0.215), min(rect.width, rect.height) * 0.29)
    }

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect], divider: CGRect?) {
        bounds = CGRect(origin: .zero, size: size)
        self.side = side
        thickness = side ? size.width : size.height
        corner = min(0.29 * thickness, min(size.width,size.height)/2)
        self.controls = controls
        self.divider = divider
        for (i, tile) in tiles.enumerated() {
            let length = side ? tile.height : tile.width
            let count = max(1, Int((length / max(1,thickness)).rounded()))
            let span = length / CGFloat(count)
            for j in 0..<count {
                let cell = side
                    ? CGRect(x: 2.5, y: tile.minY + CGFloat(j)*span, width: size.width - 5, height: span)
                    : CGRect(x: tile.minX + CGFloat(j)*span, y: 2.5, width: span, height: size.height - 5)
                fill(cell, tile: tile, seed: 7*i + 3*j + (side ? 2 : 0))
            }
        }
        // The widest parts of a gap sit between two rounded shoulders.
        // Size each bright slice against both curves and the glass rim.
        for (index, pair) in zip(tiles, tiles.dropFirst()).enumerated() {
            let a = pair.0, b = pair.1
            let start = side ? a.maxY : a.maxX
            let end = side ? b.minY : b.minX
            guard end > start else { continue }
            let mid = (start + end) / 2
            for j in 0..<3 {
                for step in stride(from: Int(min(12,thickness*0.16)*4), through: 18, by: -1) {
                    let radius = CGFloat(step) / 4
                    let offset = (side ? 2.4 : 3) + radius
                    let cross = [offset, thickness-offset, thickness/2][j]
                    let pt = side ? CGPoint(x: cross, y: mid) : CGPoint(x: mid, y: cross)
                    guard fits(pt, radius), [a,b].allSatisfy({ rect in
                        let curve = plateRadius(rect)
                        return distance(pt, rect.insetBy(dx: curve, dy: curve)) >= curve + radius + 0.45
                    }), !pieces.suffix(j).contains(where: {
                        hypot($0.center.x-pt.x,$0.center.y-pt.y) < $0.radius+radius+0.6
                    }) else { continue }
                    let face = (index*3 + j*5) % 8 + (radius >= 6 ? 8 : 0)
                    pieces.append(Slice(center: pt, radius: radius, face: face, angle: Double(index), pivot: pt, swing: 0))
                    break
                }
            }
        }
        // Add whole discs in the end channels, between the divider and
        // buttons and along the leading edge when the Dock has room.
        if !side, let first = tiles.first {
            let r = (first.minX - 4) / 2
            if r >= 4.4 {
                let pt = CGPoint(x: r+3, y: thickness/2)
                if fits(pt, r) && r < thickness/3 {
                    pieces.append(Slice(center: pt, radius: r, face: 1, angle: 0, pivot: pt, swing: 0))
                }
            }
        }
        // Use only free space beside the hardware for exposed glass ends.
        for (index, r) in controls.enumerated() {
            for sign: CGFloat in [-1,1] {
                let start = (!side && sign < 0) ? (divider?.maxX ?? 0) : 0
                let d = sign < 0 ? r.minX - start : size.width-r.maxX
                let radius = min((d - (start > 0 ? 2.5 : 4))/2, min(r.width,r.height)*0.57)
                guard radius >= 4.4 else { continue }
                let pt = CGPoint(x: sign < 0 ? r.minX-radius-1 : r.maxX+radius+1, y: r.midY)
                guard fits(pt,radius), !tiles.contains(where: { distance(pt,$0) < radius+1 }),
                      !pieces.contains(where: { hypot($0.center.x-pt.x,$0.center.y-pt.y) < $0.radius+radius+1 })
                    else { continue }
                let face = (index*3 + (sign < 0 ? 5 : 1)) % 8 + (radius >= 7 ? 8 : 0)
                pieces.append(Slice(center:pt, radius:radius, face:face, angle:0, pivot:pt, swing:0))
            }
        }
    }

    func fits(_ p: CGPoint, _ r: CGFloat) -> Bool {
        let dx = max(0, abs(p.x - bounds.midX) - bounds.width/2 + corner)
        let dy = max(0, abs(p.y - bounds.midY) - bounds.height/2 + corner)
        let inset = min(bounds.width/2 - abs(p.x-bounds.midX), bounds.height/2 - abs(p.y-bounds.midY))
        guard inset >= r+2.2, (dx == 0 || dy == 0 || hypot(dx,dy)+r+2.2 <= corner) else { return false }
        if let divider, distance(p,divider) <= r+0.8 { return false }
        return !controls.contains { distance(p,$0) <= r+0.8 }
    }

    mutating func fill(_ cell: CGRect, tile: CGRect, seed: Int) {
        // Each group turns as a unit. Reserve enough room for the furthest
        // point to swing past its resting position even in a narrow cell.
        let unit = min(cell.width,cell.height)
        guard unit >= 13 else { return }
        let pivot = CGPoint(x: cell.midX, y: cell.midY)
        let limit = 0.034 * unit
        let swing = limit / (0.5 * hypot(cell.width,cell.height))
        let curve = plateRadius(tile)
        let inset = tile.insetBy(dx: curve, dy: curve)
        let space = cell.intersection(tile).insetBy(dx:limit,dy:limit)
        let start = pieces.count
        let minR = max(4.45, unit * 0.095)
        var random = UInt64(seed + 42) &* 398277213
        func next() -> CGFloat {
            random = random &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(random >> 40) / 16777216
        }
        for k in 0..<10 {
            let cap = max(minR, unit * (k == 0 ? 0.291 : k == 1 ? 0.204 : 0.16))
            var bestR: CGFloat = 0
            var pt = pivot
            for _ in 0..<80 {
                let x = space.minX + next()*space.width
                let y = space.minY + next()*space.height
                var r = min(cap, min(x-space.minX, space.maxX-x), min(y-space.minY,space.maxY-y))
                if r <= bestR { continue }
                for other in pieces[start...] {
                    r = min(r, hypot(x-other.center.x,y-other.center.y)-other.radius-0.52)
                }
                let candidate = CGPoint(x:x,y:y)
                // A submerged face stays entirely beneath its dark plate.
                let dx = abs(x - inset.midX) - inset.width/2
                let dy = abs(y - inset.midY) - inset.height/2
                let outside = hypot(max(0,dx),max(0,dy)) + min(max(dx,dy),0)
                r = min(r, curve - outside - limit - 0.35)
                if r > bestR && r >= minR && fits(candidate, r+limit) {
                    bestR = r
                    pt = candidate
                    if r >= cap { break }
                }
            }
            guard bestR > 0 else { break }
            let shape = (bestR >= 8 || (k == 0 && bestR >= 6.5)) && k < 2 ? (bestR > 10 && seed % 3 == 1 ? 2 : 1) : 0
            let face = shape * 8 + (seed + k*5) % 8
            pieces.append(Slice(center:pt,radius:bestR,face:face,angle:next() * .pi,pivot:pivot,swing:swing))
        }
    }

    static func lights(at t: Double, count: Int) -> [(Int, Double)] {
        guard count > 0 else { return [] }
        let step = t / 2.8
        let base = Int(floor(step))
        var stride = max(1, count / 3)
        func gcd(_ a: Int,_ b: Int) -> Int { b == 0 ? a : gcd(b,a % b) }
        while gcd(count,stride) != 1 { stride += 1 }
        return (0..<min(count,3)).map { offset in
            let i = base - offset
            let phase = (step - Double(i)) / Double(min(3,count))
            let s = sin(phase * .pi)
            let index = (i * stride) % count
            return ((index + count) % count, s*s)
        }
    }
}

func distance(_ p: CGPoint, _ r: CGRect) -> CGFloat {
    hypot(max(abs(p.x-r.midX)-r.width/2,0),max(abs(p.y-r.midY)-r.height/2,0))
}
