import SwiftUI

extension Bath {
    // Collapse the satellite into the larger bead as their centres converge.
    static func pair(_ lane: CGRect, phase: Double, attraction: Double) -> (CGRect, CGRect) {
        let r = min(lane.height * 0.45, lane.width * 0.163)
        let spacing = (1 - cos(phase)) * 0.5
        let d = min(5.9 * r, lane.width * 0.40) * spacing * (1 - attraction * 0.92)
        let split = min(1, d / (2.0 * r))
        let big = r * sqrt(1 - 0.18 * split * split)
        let small = r * 0.81 * split
        let room = max(0, lane.width * 0.5 - 1.01 * r - d * 0.72)
        let x = lane.midX + room * sin(phase * 0.73) * (1 - attraction)
        func circle(_ px: Double, _ size: Double) -> CGRect {
            return CGRect(x: px - size, y: lane.midY - size, width: 2 * size, height: 2 * size)
        }
        return (circle(x - d * 0.28, big), circle(x + d * 0.72, small))
    }

    // Only transpose the track and the neck. Keep the lighting upright.
    func merging(_ g: inout GraphicsContext, lane: CGRect, phase: Double,
                 target: Double = 0, vertical: Bool = false) {
        let swap = CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)
        let track = vertical ? lane.applying(swap) : lane
        let (a, b) = Self.pair(track, phase: phase, attraction: target)
        var drops = g
        if !bottom { drops.opacity = 1 - target }
        let gap = b.minX - a.maxX
        if gap > -b.width * 0.45, gap < b.height * 0.35 {
            let left = a.midX, right = b.midX
            let neck = min(0.9, max(0, 0.4 + 1.7 * gap / b.height))
            let join = a.maxX + gap * 0.5
            var p = Path()
            p.move(to: CGPoint(x: left, y: a.minY))
            p.addCurve(to: CGPoint(x: right, y: b.minY),
                       control1: CGPoint(x: join, y: a.minY + a.height * neck * 0.6),
                       control2: CGPoint(x: join, y: b.minY + b.height * neck * 0.55))
            p.addLine(to: CGPoint(x: right, y: b.maxY))
            p.addCurve(to: CGPoint(x: left, y: a.maxY),
                       control1: CGPoint(x: join, y: b.maxY - b.height * neck * 0.55),
                       control2: CGPoint(x: join, y: a.maxY - a.height * neck * 0.6))
            drops.fill(vertical ? p.applying(swap) : p, with: .color(.black))
        }
        // Let the rim of the small drop emerge as part of the pool before
        // giving it its own reflection.
        if b.maxX > a.maxX {
            let satellite = vertical ? b.applying(swap) : b
            drops.fill(Path(ellipseIn: satellite), with: .color(.black))
            var shine = drops
            shine.opacity *= min(1, (b.maxX - a.maxX) / 4)
            bead(&shine, satellite)
        }
        bead(&drops, vertical ? a.applying(swap) : a)
    }

    func drift(_ g: inout GraphicsContext, _ magnets: [(CGRect, Double)]) {
        let tiles = c.tiles
        func drawPair(_ lane: CGRect, _ phase: Double, atPin: Bool = false) {
            guard lane.height >= 6.5, lane.width >= 17 else { return }
            var target = 0.0
            for (r, s) in magnets where !atPin {
                let d = abs(center(lane) - center(r))
                target = max(target, s * max(0, 1 - d / (112 * unit)))
            }
            merging(&g, lane: lane, phase: phase, target: target)
        }
        if bottom, let first = tiles.first, let last = tiles.last {
            let width = last.maxX - first.minX
            let count = max(1, Int(width / (205 * unit)))
            let step = width / Double(count)
            for i in 0..<count {
                let lane = CGRect(x: first.minX + step * (Double(i) + 0.1), y: 0,
                                  width: step * 0.8, height: min(first.minY, 9 * unit))
                drawPair(lane, time * 0.29 + Double(i) * 2.42 + 2.75)
            }
        }
        if let lane = pinLane { drawPair(lane, time * 0.4 + 2.6, atPin: true) }
        for (i, (a, b)) in zip(tiles, tiles.dropFirst()).enumerated() {
            let gap = lo(b) - hi(a)
            let mid = (lo(b) + hi(a)) / 2
            let strength = magnets.filter { $0.0 == a || $0.0 == b }.map { $0.1 }.max() ?? 0
            let phase = time * 0.42 + Double(i) * 1.85 + 2.6
            if !bottom && gap >= 6.5 {
                let w = breadth * 0.72
                let lane = CGRect(x: (breadth - w) / 2, y: hi(a), width: w, height: gap)
                drawPair(lane, phase)
                continue
            }
            // The rounded corners give a round bead more clearance than the
            // straight gap. Skip shallow lanes instead of flattening a drop.
            let inner = bottom || i % 2 == 0
            let travel = gap >= 7 ? breadth * 0.4 : 1.6 * unit
            let anchor = 6.2 * unit + travel * (0.5 + 0.5 * sin(phase))
            let size = min(6.8 * unit, pocketRadius(a,b,anchor:anchor,inner:inner))
            guard size >= 2.7 else { continue }
            let p = point(mid, inner ? breadth - anchor : anchor)
            var drop = g
            drop.opacity = 1 - strength
            bead(&drop, CGRect(x: p.x - size, y: p.y - size, width: 2 * size, height: 2 * size))
        }
    }

    func pocketRadius(_ a: CGRect, _ b: CGRect, anchor: Double, inner: Bool = false) -> Double {
        let halfGap = max(0, (lo(b) - hi(a)) / 2)
        func distance(_ tile: CGRect) -> Double {
            let radius = radius(tile)
            let inset = inner ? breadth - margin(tile) - (bottom ? tile.height : tile.width) : margin(tile)
            let x = max(0, inset + radius - anchor)
            return hypot(x, radius + halfGap) - radius
        }
        return min(anchor - 0.5, distance(a), distance(b))
    }

    var pinLane: CGRect? {
        guard !bottom, c.tiles.count < 2, let pin = c.pinButton else { return nil }
        let left = c.edge == .left
        let inset = 4 * unit
        let w = (left ? breadth - pin.maxX : pin.minX) - inset - 1
        let h = min(pin.height, (c.tiles.first?.minY ?? pin.maxY) - inset * 2)
        guard w >= 17, h >= 6.5 else { return nil }
        return CGRect(x: left ? pin.maxX + 1 : inset, y: inset, width: w, height: h)
    }

    // The space next to the controls is wide enough for the largest beads.
    func basins() -> [CGRect] {
        var result: [CGRect] = []
        let group = [c.addButton, c.settingsButton].compactMap { $0 }.reduce(CGRect.null) { $0.union($1) }
        if bottom {
            let lead = c.tiles.first?.minX ?? (c.separator?.minX ?? group.minX)
            result.append(CGRect(x: 0, y: 8, width: min(lead, 25 * unit), height: breadth - 20 * unit))
            if !group.isNull {
                let x = c.separator?.maxX ?? c.tiles.last?.maxX ?? 0
                result.append(CGRect(x: x, y: 4, width: group.minX - x, height: breadth - 16 * unit))
                result.append(CGRect(x: group.maxX, y: 6, width: length - group.maxX, height: breadth - 13 * unit))
            }
        } else {
            if let pin = c.pinButton {
                let h = c.tiles.first?.minY ?? pin.maxY
                if pinLane == nil || c.edge == .left {
                    result.append(CGRect(x: 5, y: 1, width: pin.minX - 5, height: h - 2))
                }
                if pinLane == nil || c.edge == .right {
                    result.append(CGRect(x: pin.maxX, y: 1, width: breadth - pin.maxX - 5, height: h - 2))
                }
            }
            if !group.isNull {
                let top = c.separator?.maxY ?? group.minY
                result.append(CGRect(x: 1, y: top, width: group.minX - 1, height: length - top - 5))
                result.append(CGRect(x: group.maxX, y: top, width: breadth - group.maxX - 1, height: length - top - 5))
            }
        }
        return result.filter { $0.size.width >= 6 && $0.size.height >= 8 }
    }

    func ends(_ context: inout GraphicsContext, firstPull: Double) {
        for (i, box) in basins().enumerated() {
            var g = context
            if bottom, let first = c.tiles.first, box.maxX <= first.minX {
                g.opacity = 1 - firstPull
            }
            let t = Double(i) * 2.7 + time * 0.38
            if box.height >= 21, box.width >= 7, box.height > 1.55 * box.width {
                merging(&g, lane: box, phase: t + 1.8, vertical: true)
                continue
            }
            let diameter = min(box.width - 1, box.height * 0.86, 20 * unit)
            let w = diameter * (i % 2 == 0 ? 0.95 : 0.82)
            let h = min(w * (1.12 + 0.1 * sin(t)), box.height * 0.88)
            let x = box.midX + (box.width - w) * 0.42 * sin(0.75 * t)
            let y = box.midY + (box.height - h) * 0.37 * cos(t)
            bead(&g, CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
        }
    }

    // Reflections stay in screen space on every edge.
    func bead(_ g: inout GraphicsContext, _ r: CGRect) {
        let ellipse = Path(ellipseIn: r)
        let d = min(r.width, r.height)
        func p(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
        }
        g.fill(ellipse.offsetBy(dx: 0, dy: d * 0.09), with: .color(.black.opacity(0.16)))
        g.fill(ellipse, with: .radialGradient(Gradient(colors: [Color(white: 0.36), Color(white: 0.045), .black, Color(white: 0.1), .black]),
                                              center: p(0.32, 0.23), startRadius: 0, endRadius: d * 0.81))
        var flash = Path()
        flash.move(to: p(0.18, 0.38))
        flash.addQuadCurve(to: p(0.56, 0.145), control: p(0.29, 0.09))
        flash.addQuadCurve(to: p(0.18, 0.38), control: p(0.32, 0.34))
        g.fill(flash, with: .color(.white))
        var reflection = Path()
        reflection.move(to: p(0.51, 0.88))
        reflection.addQuadCurve(to: p(0.89, 0.51), control: p(0.84, 0.84))
        g.stroke(reflection, with: .color(.white.opacity(0.69)), lineWidth: 0.057 * d)
    }
}
