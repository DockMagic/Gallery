import SwiftUI

let bottom = Ceramic(size: CGSize(width: 1388, height: 77), side: false)
let side = Ceramic(size: CGSize(width: 77, height: 575), side: true)
let horizontal = [(12, 196), (218, 273), (501, 63), (575, 274), (858, 353), (1221, 71)].map {
    CGRect(x:$0.0, y: 6, width:$0.1, height: 65)
}
let vertical = [(24, 98), (128, 69), (202, 53), (260, 107), (371, 82), (458, 69)].map {
    CGRect(x: 3, y:$0.0, width: 71, height:$0.1)
}
func check(_ plate: Ceramic, _ tiles: [CGRect]) {
    var previous = CGRect.zero
    for (index, r) in tiles.enumerated() {
        let limits = plate.limits(for: index, in: tiles, occupied: tiles)
        let z = Zone(tile: r, side: plate.side, limits: limits)
        expect(limits.contains(z.outer.box), "Ring on glass")
        expect(!previous.intersects(z.outer.box), "Neighbouring zones separate")
        previous = z.outer.box
        expect(z.inner.box.contains(z.protected.box), "Heat stays at edge")
        expect(z.outer.box.contains(z.inner.box), "Nested rings")
        expect(z.inner.radius > 0 && z.protected.radius > 0, "Rounded corners")
        for track in [z.inner, z.outer] {
            let halves = track.halves(vertical: z.vertical)
            expectEqual(halves.count, 2)
            let both = halves.reduce(CGRect.null) { $0.union($1.boundingRect) }
            expect(both.insetBy(dx: -0.01, dy: -0.01).contains(track.box), "Both fronts cover track")
            expect(track.box.insetBy(dx: -0.01, dy: -0.01).contains(both), "Front stays on track")
        }
        if tiles.count == 6 {
            if index == 2 {
                let size: CGFloat = plate.side ? 40 : 48
                let gapX = z.protected.box.width / 2 - size / 2 - abs(r.midX - z.protected.box.midX)
                let gapY = z.protected.box.height / 2 - size / 2 - abs(r.midY - z.protected.box.midY)
                expect(min(gapX, gapY) >= 8, "Gauge clearance")
            }
            if plate.side && index == 1 {
                expect(z.protected.box.width >= 56 && z.protected.box.height >= 48, "8pt around 40 × 32 clock")
            }
            if !plate.side && r.width > 120 {
                expect(z.protected.box.minX <= r.minX + 1.0 && z.protected.box.maxX >= r.maxX - 1.0, "5pt clear at both ends")
            }
        }
    }
}

check(bottom, horizontal)
check(side, vertical)
for width in [24, 34, 45, 55, 65, 80, 108] {
    for count in 1...5 {
        let w = width * count
        check(Ceramic(size: CGSize(width: w + 24, height: width + 12), side: false),
              [CGRect(x: 12, y: 6, width: w, height: width)])
        check(Ceramic(size: CGSize(width: width + 6, height: w + 48), side: true),
              [CGRect(x: 3, y: 24, width: width, height: w)])
    }
}
expectEqual(HeatLayer.travel(0, outer: false), 0)
expectEqual(HeatLayer.travel(0.3, outer: true), 0)
expectEqual(HeatLayer.travel(0.7, outer: false), 1)
expectEqual(HeatLayer.travel(1, outer: true), 1)
for frame in 1...29 {
    let t = Double(frame) / 30
    expect(HeatLayer.travel(t, outer: false) > HeatLayer.travel(t, outer: true), "Inside first")
}
