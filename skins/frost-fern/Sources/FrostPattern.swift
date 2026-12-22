import DockMagicKit
import SwiftUI

// Retain just the current layout. Moving the pointer changes the context,
// but only a geometry change needs new crystal paths.
final class FrostCache {
    private var tiles: [CGRect] = []
    private var controls: [CGRect] = []
    private var pattern: FrostPattern?

    func layout(_ c: SkinContext) -> FrostPattern {
        let frames = [c.addButton, c.settingsButton, c.pinButton, c.separator].compactMap { $0 }
        let side = c.edge != .bottom
        if let pattern, pattern.size == c.size, pattern.side == side,
           tiles == c.tiles, controls == frames { return pattern }
        tiles = c.tiles
        controls = frames
        let result = FrostPattern(size: c.size, side: side, tiles: tiles, controls: controls)
        pattern = result
        return result
    }
}

struct FrostPattern {
    let side: Bool
    let size: CGSize
    var banks = [[Fern]](repeating: [], count: 2)
    var corners = [Fern]()
    var leadingFans = [Fern]()

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect]) {
        self.side = side
        self.size = size
        let w = size.width, h = size.height
        let depth = side ? w : h
        let length = side ? h : w
        guard depth >= 20, length >= 32 else { return }
        let center = tiles.first.map { side ? $0.midY : $0.midX } ?? length / 2
        var low: CGFloat = 0, high = length
        for r in controls {
            let a = side ? r.minY : r.minX
            let b = side ? r.maxY : r.maxX
            if b <= center { low = max(low, b+2) }
            else { high = min(high, a-2) }
        }
        low = max(low, 6)
        high = min(high, length-6)
        let region = side ? CGRect(x: 1, y: low, width: w-2, height: high-low)
                          : CGRect(x: low, y: 1, width: high-low, height: h-2)
        if high-low > 18 {
            let count = max(1, Int((high-low) / (depth * 0.89)))
            let step = (high-low) / CGFloat(count)
            for edge in 0...1 {
                let sign: CGFloat = edge == 0 ? 1 : -1
                let rim = edge == 0 ? 1.85 : depth-1.85
                let inward = side ? CGPoint(x: sign, y: 0) : CGPoint(x: 0, y: sign)
                for i in 0..<count {
                    let seed = CGFloat(i) * 7.73 + CGFloat(edge) * 2.83 + 0.62 + 1.6*sin(CGFloat(i)*1.83)
                    let along = low + (CGFloat(i) + 0.48 + 0.22*sin(seed*2.4)) * step
                    let p = side ? CGPoint(x: rim,y: along) : CGPoint(x: along,y: rim)
                    let direction: CGFloat = sin(seed*2) < (side ? 0.45 : 0) ? -1 : 1
                    for j in 0...2 {
                        let early = j == 0
                        let reach = early ? 0.63 : (j == 1 ? 1.04 : -0.47)
                        let height = early ? 0.155 : (j == 1 ? 0.40 : 0.285)
                        let x = direction * reach * depth * (1 + 0.38*cos(seed*2.67+CGFloat(j)))
                        let y = sign * height * depth * (1 + 0.38*sin(seed*3))
                        let v = side ? CGPoint(x: y,y: x) : CGPoint(x: x,y: y)
                        let offset = 0.5 + 0.5*cos(seed*1.4 + CGFloat(j))
                        if let f = Fern(root: p, vector: v, bounds: region, seed: seed + CGFloat(j),
                                        inward: inward, delay: offset * (early ? 0.04 : 0.24),
                                        finish: early ? 0.39 + 0.36*offset : 1) {
                            banks[edge].append(f)
                        }
                    }
                }
            }
        }

        // Grow fans in screen coordinates, inside the free end pockets beside
        // the pin and control buttons. A rounded corner needs extra clearance.
        for sx: CGFloat in [-1,1] {
            for sy: CGFloat in [-1,1] {
                let x = sx > 0 ? 0 : w
                let y = sy > 0 ? 0 : h
                var freeW = min(0.56*depth, w*0.49)
                var freeH = min(0.48*depth, h*0.49)
                let soft = !side && sx > 0
                for r in controls + (soft ? [] : tiles) {
                    let dx = sx > 0 ? r.minX : w-r.maxX
                    let dy = sy > 0 ? r.minY : h-r.maxY
                    if dx < freeW+1 && dy < freeH+1 {
                        if dx > dy { freeW = dx-1 } else { freeH = dy-1 }
                    }
                }
                guard freeW > 5, freeH > 5 else { continue }
                let box = CGRect(x: sx > 0 ? 2.6 : w-freeW, y: sy > 0 ? 2.6 : h-freeH,
                                 width: freeW-2.6, height: freeH-2.6)
                let spread: [CGFloat] = freeW < freeH*0.55 ? [0.12, 0.34, 0.69, 0.85] : [0.10, 0.32, 0.56, 0.83, 1.05]
                for (i, k) in spread.enumerated() {
                    let v = CGPoint(x: sx*box.width*k, y: sy*box.height*(1.09-0.64*k))
                    let p = CGPoint(x: x+sx*3.5, y: y+sy*3.5)
                    if let f = Fern(root: p, vector: v, bounds: box, seed: CGFloat(i)+sx*sy) {
                        if soft { leadingFans.append(f) }
                        else { corners.append(f) }
                    }
                }
            }
        }
    }

    func draw(_ g: inout GraphicsContext, cycle: FreezeCycle) {
        for edge in 0...1 {
            let d = side ? size.width : size.height
            let a = edge == 0 ? 0 : d
            let b = edge == 0 ? d*0.6 : d*0.4
            let start = side ? CGPoint(x: a, y: 0) : CGPoint(x: 0, y: a)
            let end = side ? CGPoint(x: b, y: 0) : CGPoint(x: 0, y: b)
            let ice = GraphicsContext.Shading.linearGradient(Gradient(stops: [
                .init(color: .white, location: 0),
                .init(color: Color(red: 0.83, green: 0.97, blue: 1).opacity(0.91), location: side ? 0.04 : 0.10),
                .init(color: Color(red: 0.59, green: 0.87, blue: 1).opacity(0.36), location: side ? 0.14 : 0.23),
                .init(color: Color(red: 0.66, green: 0.91, blue: 1).opacity(0.14), location: 0.62),
                .init(color: .white.opacity(0.07), location: 1)
            ]), startPoint: start, endPoint: end)
            var layer = g
            layer.opacity = cycle.opacity
            // Small batches keep path tessellation local even on a long Dock.
            let fronds = banks[edge]
            for i in stride(from: 0, to: fronds.count, by: 3) {
                var cluster = Path()
                for f in fronds[i..<min(i+3, fronds.count)] {
                    f.append(to: &cluster, cycle: cycle)
                }
                layer.fill(cluster, with: ice)
            }
        }
        var fan = Path()
        for f in leadingFans { fan.addPath(f.full) }
        g.fill(fan, with: .linearGradient(Gradient(stops: [
            .init(color: .white, location: 0), .init(color: .white, location: 0.26),
            .init(color: .white.opacity(0.24), location: 0.43),
            .init(color: .cyan.opacity(0.11), location: 1)
        ]), startPoint: .zero, endPoint: CGPoint(x: size.height*0.56,y: 0)))
        for f in corners { g.fill(f.full, with: .color(.white.opacity(0.92))) }
    }
}
