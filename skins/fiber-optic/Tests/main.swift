import SwiftUI
var shortest: CGFloat = 999
var longest: CGFloat = 0
var clearance: CGFloat = 999
var travel: CGFloat = 999
for side in [false, true] {
    for width: CGFloat in [35, 45, 65, 85, 105] {
        let margin: CGFloat = side ? 3 : 6
        let h = width + 2 * margin
        for count in [1, 3, 12] {
            var tiles: [CGRect] = []
            var x: CGFloat = side ? 21 : 10
            for i in 0..<count {
                let w = CGFloat(1 + i % 5) * width
                tiles.append(CGRect(x: x, y: margin, width: w, height: width))
                x += w + (side ? 5 : 10)
            }
            let loom = Loom(side: side, length: x + 48, span: h, tiles: tiles, buttons: [])
            for tile in tiles {
                let r = loom.lens(tile)
                expect(r.height > 0.65*tile.height,"face")
                if tile.width >= width * 2 {
                    expect(r.minX == tile.minX && r.maxX == tile.maxX,"wide ends")
                }
                for lower in [true, false] {
                    for right in [true, false] {
                        let q = loom.quadrant(r, trailing: right, lower: lower)
                        let a = q.trimmedPath(from: 0, to: 0.001).currentPoint ?? .zero
                        let b = q.currentPoint ?? .zero
                        expect(abs(b.x-r.midX)<0.01,"meet")
                        let distance = hypot(b.x - a.x, b.y - a.y)
                        shortest = min(shortest, distance)
                        longest = max(longest, distance)
                        expect(loom.bed.contains(q.boundingRect.insetBy(dx:-4*loom.scale,dy:-4*loom.scale)),"ring bounds")
                    }
                }
            }
            for lower in [true, false] {
                let rail = loom.pulseRail(lower).path
                let b = rail.boundingRect
                expect(loom.bed.contains(b.insetBy(dx:-3.6*loom.scale,dy:-3.6*loom.scale)), "full pulse")
                for i in 0..<5 {
                    let u = (CGFloat(i) + 0.46) / 5
                    let w = min(5 + u * 3, 1 + u * 14)
                    let j = loom.strand(u, i * 22 + 8, lower, padding: w / 2).path.boundingRect
                    let half = w / 2 * loom.scale - 0.001
                    expect(loom.bed.contains(j.insetBy(dx:-half,dy:-half)), "jacket fits")
                }
                clearance = min(clearance, min(b.minY, h - b.maxY) / loom.scale)
                let idle = loom.strand(0.38, 42, lower).path
                let a = idle.trimmedPath(from: 0.001, to: 0.002).currentPoint ?? .zero
                let z = idle.trimmedPath(from: 0.99, to: 0.991).currentPoint ?? .zero
                travel = min(travel, (z.x - a.x) / loom.length)
                for n in 0..<110 {
                    let id = n + (lower ? 319 : 13)
                    let p = loom.strand((CGFloat(n) + noise(id)) / 110, n, lower).path
                    expect(loom.bed.contains(p.boundingRect.insetBy(dx:-0.35*loom.scale,dy:-0.35*loom.scale)),"strand inside")
                }
            }
        }
    }
}
print("Ring sweep displacement",shortest,longest,"pulse clearance in scale units",clearance,"minimum idle fraction",travel)

let sampleBar = Loom(side: false, length: 440, span: 55, tiles: [], buttons: [])
for lower in [false, true] {
    for down in [false, true] {
        let start = sampleBar.phase(0, pressed: down, lower: lower)
        let mid = sampleBar.phase(0.37, pressed: down, lower: lower)
        let full = sampleBar.phase(1.58, pressed: down, lower: lower)
        expect(start.charge == 0 && mid.charge > 0 && mid.charge < 1,"light collects")
        expect(full.charge == 1,"ring complete")
        if !down {
            expect(full.flight > 0.1 && full.flight < 0.66,"preview in flight")
        }
        var last = 0.0
        for step in 0...90 {
            let state = sampleBar.phase(Double(step) / 16, pressed: down, lower: lower)
            expect(state.charge >= last,"continuous charge")
            expect(state.flight >= 0 && state.flight < 1,"flight phase")
            last = state.charge
        }
    }
}
