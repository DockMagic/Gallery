import SwiftUI
import DockMagicKit

for index in 0..<12 {
    let period = 32 + 4 * (index % 3)
    let samples = (0...period*8).map { Border.length(at: Double($0)/8, index: index) }
    expect(samples.min()! >= 0.099 && samples.min()! < 0.101, "Withdraw to the stem")
    expect(samples.max()! > 0.999 && samples.max()! <= 1, "Fully traced each cycle")
    expect(abs(samples.first! - samples.last!) < 0.0001, "No jump on repeat")
    expect(zip(samples, samples.dropFirst()).allSatisfy { abs($0-$1) < 0.012 }, "Slow motion per frame")
}

for edge: DockEdge in [.bottom, .left, .right] {
    let side = edge != .bottom
    for count in [1, 2, 6, 24] {
        var cursor: CGFloat = 10
        var tiles = [CGRect]()
        for i in 0..<count {
            let span = CGFloat([48, 117, 200][i % 3])
            tiles.append(side ? CGRect(x: 4, y: cursor, width: 88, height: span)
                              : CGRect(x: cursor, y: 7, width: span, height: 66))
            cursor += span + 10
        }
        let size = side ? CGSize(width: 96, height: cursor) : CGSize(width: cursor, height: 80)
        let c = SkinContext(size: size, edge: edge, tiles: tiles, hoveredIndex: count-1)
        let layout = Layout(c)
        expect(layout.side == side && layout.clear == (side ? 4 : 7), "Use correct margins")
        expect(layout.focus == tiles.last, "Last tile can take focus")
        expect(layout.gaps.count == count + 1, "Find all openings")
        for gap in layout.gaps {
            let center = CGPoint(x: gap.midX, y: gap.midY)
            let radius = Ornament.radius(gap, vertical: side)
            expect(2*radius <= min(gap.width,gap.height), "Mosaic fits in gap")
            expect(!layout.excluded.contains(center), "Mosaic outside tile")
        }
        let border = Border(layout)
        expect(border.rails.count == 2, "Both edges present")
        for scroll in border.rails {
            let arch = scroll.arch.boundingRect
            var starts = 0
            scroll.arch.forEach { if case .move = $0 { starts += 1 } }
            expect(starts == 1, "Single continuous arch")
            let full = side ? size.height : size.width
            expect(abs((side ? arch.height : arch.width) - full) < 0.01, "Arch spans Dock")
            expect(layout.bounds.insetBy(dx: -0.001, dy: -0.001).contains(arch), "Arch on bar")
            expect(tiles.allSatisfy { !$0.intersects(arch) }, "Arch outside tiles")
        }
        for tile in tiles {
            expect(layout.excluded.contains(CGPoint(x: tile.midX, y: tile.midY)), "No linework on tile")
            for sign: CGFloat in [-1,1] {
                let vine = Vine(tile: tile, sign: sign, layout: layout)
                let box = vine.ribbon(1).boundingRect
                expect(box.minY < tile.minY && box.maxY > tile.maxY, "Wraps full height")
                expect(sign == 1 ? box.maxX > tile.maxX : box.minX < tile.minX, "Reaches past tile side")
                expect(layout.bounds.contains(box), "Hover fits")
                expect(vine.ribbon(0).isEmpty, "Starts at border")
                expect(vine.ribbon(0.5).boundingRect.height < box.height, "Partial growth")
                expect(vine.widths.last! < 0.3 * vine.widths.max()!, "Stem tapers to a fine point")
                expect(sign > 0 ? box.minX > tile.midX : box.maxX < tile.midX, "Vine leaves centre open")
                expect(!vine.leaf.boundingRect.intersects(tile), "Leaf outside tile")
                let points = vine.points
                expect((points[22].x - points[44].x)*sign > 2 &&
                       (points[66].x - points[44].x)*sign > 2, "S bend reverses direction")
                var rotation = 0.0
                for i in (vine.startOfCoil+1)..<(points.count-1) {
                    let a = points[i-1], b = points[i], c = points[i+1]
                    let delta = atan2(c.y-b.y,c.x-b.x) - atan2(b.y-a.y,b.x-a.x)
                    rotation += atan2(sin(delta),cos(delta))
                }
                expect(abs(rotation) > 2.5 * .pi, "At least a turn and a quarter")
            }
        }
        expect(Layout(SkinContext(size: size, edge: edge, tiles: tiles, hoveredIndex: count)).focus == nil,
               "Stale hover after resize")
    }
}

func contrast(_ fg: Color, over bg: Color, tint: Color, alpha: Double, wash: Color, amount: Double) -> Double {
    func components(_ c: Color) -> [Double] {
        let v = c.resolve(in: EnvironmentValues())
        return [Double(v.red), Double(v.green), Double(v.blue)]
    }
    func luminance(_ rgb: [Double]) -> Double {
        let v = rgb.map { $0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055, 2.4) }
        return v[0]*0.2126 + v[1]*0.7152 + v[2]*0.0722
    }
    let base = zip(components(bg), components(wash)).map { $0*(1-amount) + $1*amount }
    let mixed = zip(base, components(tint)).map { $0*(1-alpha) + $1*alpha }
    return (luminance(mixed)+0.05) / (luminance(components(fg))+0.05)
}
var lowest = Double.infinity
for textColor in [Ink.text, Ink.secondary] {
    for paper in [Ink.cream, Ink.paper, Ink.gilt, Ink.edge] {
        for (tint, alpha) in [(Ink.gold, 0.14), (Ink.rose, 0.25), (Ink.olive, 0.15), (Ink.gold, 0)] {
            for (wash, amount) in [(Ink.rose, 0.0), (Ink.olive, 0.105), (Ink.rose, 0.105),
                                   (Ink.olive, 0.18), (Ink.rose, 0.18)] {
                if paper == Ink.edge && amount > 0 { continue }
                let ratio = contrast(textColor, over: paper, tint: tint, alpha: alpha, wash: wash, amount: amount)
                expect(ratio >= 4.5, "Text contrast")
                lowest = min(lowest, ratio)
            }
        }
    }
}
print("Minimum tested contrast", lowest)
