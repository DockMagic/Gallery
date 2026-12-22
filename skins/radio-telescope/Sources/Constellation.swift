import SwiftUI

struct Figure {
    let stars: [CGPoint]
    let radii: [CGFloat] = [1.32, 1.78, 1.12, 2.18, 1.24, 1.05, 1.72, 1.14]
    let links: [(Int, Int)]
    let ticks = [0, 2]

    init(stars: [CGPoint], spread: Bool) {
        self.stars = stars
        links = [(0,1), (1,2), (2,3), (3,4), (3,5), (5,6), (spread ? 4 : 6,7)]
    }
}

extension Chart {
    func figure(_ i: Int) -> Figure {
        let r = tiles[i]
        let bounds = obstacles + dishes
        // Fit a little fork in a free corner. Keep its scale independent of tile length.
        func cluster(leading: Bool, outer: Bool) -> Figure {
            let x = leading ? r.minX : r.maxX
            let margin = outer ? CGFloat(depth) - r.maxY : r.minY
            let height = min(margin < 4 ? 25 : 31, r.height * 0.68)
            var gap: CGFloat = 11
            for box in bounds {
                let near = outer ? CGFloat(depth) - box.maxY : box.minY
                if near > height + margin + 2 { continue }
                let space = leading ? x - box.maxX : box.minX - x
                if space >= 0 { gap = min(gap, space) }
            }
            gap = min(gap, leading ? x : CGFloat(length) - x)
            let reach = min(margin < 4 ? 13 : 16, r.width * 0.46)
            let spread = leading ? i > 0 : i < tiles.count - 1
            func point(_ dx: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: leading ? x + dx : x - dx, y: outer ? CGFloat(depth) - y : y)
            }
            let low = min(1.25, margin * 0.26)
            let high = margin - low
            let tip = spread ? point(-gap - 6, low) : point(reach, high)
            return Figure(stars: [
                point(-0.84 * gap, margin + height),
                point(-0.24 * gap, margin + height * 0.71),
                point(-0.82 * gap, margin + height * 0.53),
                point(-0.38 * gap, margin + height * 0.24),
                point(-0.89 * gap, high),
                point(-0.12 * gap, spread ? low : high),
                point(0.49 * reach, spread ? high : low),
                tip
            ], spread: spread)
        }

        // At the head of a side Dock the pin and its dish can occupy the first gap.
        let choices = [(false, true), (false, false), (true, true)]
        var best = cluster(leading: true, outer: false)
        var widest = abs(best.stars[0].x - best.stars[1].x)
        for (leading, outer) in choices {
            if widest >= 3.4 { break }
            let candidate = cluster(leading: leading, outer: outer)
            let width = abs(candidate.stars[0].x - candidate.stars[1].x)
            if width > widest {
                best = candidate
                widest = width
            }
        }
        return best
    }

    func constellation(_ g: inout GraphicsContext, _ i: Int) {
        let shape = figure(i)
        var lines = Path(), marks = Path()
        for (index, link) in shape.links.enumerated() {
            let a = shape.stars[link.0], b = shape.stars[link.1]
            lines.rule(a.x, a.y, b.x, b.y)
            guard shape.ticks.contains(index) else { continue }
            let dx = b.x - a.x, dy = b.y - a.y
            let scale = 1.45 / max(1, hypot(dx, dy))
            let x = a.x + dx * 0.46, y = a.y + dy * 0.46
            marks.rule(x + dy * scale, y - dx * scale, x - dy * scale, y + dx * scale)
        }

        var reserved = Path()
        for box in obstacles + dishes { reserved.addRect(box) }
        g.clip(to: reserved, options: .inverse)
        g.stroke(lines, with: .color(Atlas.gold), lineWidth: 1.05)
        g.stroke(marks, with: .color(Atlas.ivory), lineWidth: 0.8)
        for (j, p) in shape.stars.enumerated() {
            let radius = shape.radii[j]
            if radius > 1.7 {
                let light = Gradient(colors: [Atlas.gold.opacity(0.43), Atlas.gold.opacity(0)])
                let halo = CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14)
                g.fill(Path(ellipseIn: halo), with: .radialGradient(light, center: p, startRadius: 1, endRadius: 7))
            }
            star(&g, p, radius, j == 1 || j == 6 ? Atlas.gold : Atlas.ivory, rays: j == 3)
        }
    }
}
