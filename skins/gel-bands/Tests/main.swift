import DockMagicKit
import SwiftUI
var closest = CGFloat.infinity
var whereClose = ""
var edge = CGFloat.infinity
var minimumDelta = CGFloat.infinity
for h: CGFloat in [24, 32, 34, 39, 45, 47, 56, 58, 65, 71, 88, 98, 124, 210] {
    for seed in 0..<40 {
        let l = Lane(x: 0, top: 0, height: h, width: 10, seed: seed, active: true, pressed: false)
        var previous = [CGFloat](repeating: 0, count: l.count)
        for tick in 0...42 {
            var end: CGFloat = 0
            for i in 0..<l.count {
                let b = l.trace(i, phase: CGFloat(tick)/42, pressure: 1)
                let half = b.thickness * 0.55 + abs(b.tilt * b.length) * 0.5
                if i > 0 && b.y - half - end < closest {
                    closest = b.y - half - end
                    whereClose = "h \(h), seed \(seed), tick \(tick), i \(i)"
                }
                end = b.y + half
                edge = min(edge, h - end, b.y - half)
                minimumDelta = min(minimumDelta, b.y - previous[i])
                previous[i] = b.y
            }
        }
    }
}
print("minimum gap \(closest) at \(whereClose), edge \(edge) delta \(minimumDelta)")
expect(closest >= 0, "pressed bands keep separate")
expect(edge >= 0, "bands within frame")
expect(minimumDelta >= 0, "monotonic movement")
for i in 0..<6 {
 let l = Lane(x: 0,top: 0,height: 45,width: 8,seed: 0,active:true,pressed:false)
 let at = { (p: CGFloat) in l.trace(i,phase:p,pressure:0).y }
 print("band", i, at(0), at(0.55),at(1),at(1)-at(0))
 let tenths: CGFloat = [10,10,12,14,14,10][i]
 expect(abs(at(1)-at(tenths/14)) < 0.01, "correct settling time")
 expect(at(0)<at(0.55) && at(0.55)<at(1),"preview in motion")
}
for size: CGFloat in [45, 65, 80] {
 let tiles = [CGRect(x:12,y:6,width:size,height:size), CGRect(x:22+size,y:6,width:5*size,height:size)]
 let c = SkinContext(size:CGSize(width:34+6*size,height:size+12),edge:.bottom,tiles:tiles,hoveredIndex:1)
 let lanes = PlateLayout(c).lanes
 expectEqual(lanes.count,3)
 expect(lanes.contains { $0.x == tiles[0].maxX+5.5 && $0.width == 11 },
        "full shared gap plus 1 pt on the wide side")
 expectEqual(lanes.filter { $0.active }.count,2)
 for l in lanes {
    let x0 = l.x - l.width/2
    let x1 = l.x + l.width/2
    for tile in tiles {
        let margin: CGFloat = tile.width > tile.height * 1.4 ? 1 : 0
        expect(x1 <= tile.minX + margin || x0 >= tile.maxX - margin,
               "band respects square bounds and the outer 1 pt of the wide margin")
    }
 }
}
for side in [DockEdge.left, .right] {
 for width: CGFloat in [69,77,90,105] {
    let tiles = [CGRect(x:3,y:24,width:width-6,height:47),CGRect(x:3,y:77,width:width-6,height:65)]
    let c = SkinContext(size:CGSize(width:width,height:187),edge:side,tiles:tiles,pressedIndex:0)
    let lanes = PlateLayout(c).lanes
    expectEqual(lanes.count,4)
    expectEqual(lanes.filter { $0.pressed && $0.active }.count,2)
    for l in lanes {
        let spare = abs(l.x-width/2)-l.width/2
        expect(spare >= 8 + width*0.255, "clear of centred ring")
        expect(l.width >= 6 && l.x-l.width/2>1 && l.x+l.width/2<width-1, "fits side tray")
    }
 }
}
expect(PlateLayout(SkinContext(size:CGSize(width:65,height:56),edge:.bottom,tiles:[])).lanes.isEmpty,"controls only")

for seed in 0..<8 {
    for h: CGFloat in [45, 65, 98] {
        let lane = Lane(x: 0, top: 0, height: h, width: 11, seed: seed, active: true, pressed: false)
        let rest = (0..<lane.count).map { lane.trace($0, phase: 0, pressure: 0) }
        let settled = (0..<lane.count).map { lane.trace($0, phase: 1, pressure: 0) }
        let gaps = zip(rest, rest.dropFirst()).map { $1.y - $0.y }
        let changes = zip(rest, settled).map { ($1.y - $0.y) / h }
        let differential = zip(changes, changes.dropFirst()).map { abs($1 - $0) }
        let thick = rest.map { $0.thickness }
        expect((gaps.max() ?? 0) > 2.2 * (gaps.min() ?? 1), "tight group and wide interval")
        expect((rest.last?.y ?? 0) - (rest.first?.y ?? h) > 0.70*h, "runs down most of the lane")
        expect((thick.max() ?? 0) > 2 * (thick.min() ?? 1), "strong weight differences")
        expect(rest.filter { $0.intensity < 0.6 }.count >= 3, "several faint bands")
        expect((differential.max() ?? 0) >= 0.14, "neighbours separate visibly")
        for i in 0..<lane.count where rest[i].intensity > 0.8 {
            expect(changes[i] < 0.10, "heavy band moves slowly")
        }
        expect(changes.contains { $0 > 0.28 }, "fast band travels")
    }
}
for s in [CGSize(width: 29.7,height: 6.1), CGSize(width: 46,height: 6.1), CGSize(width: 96,height: 8.2)] {
    let bubbles = Bubble.form(in:s, charge:1, pressure:0)
    let diameters = bubbles.map { $0.diameter }
    expect((diameters.min() ?? 0) >= 1 && (diameters.max() ?? 5) <= 4, "bubble size range")
    expectEqual(bubbles.filter { s.height - 2.15 - $0.center.y > 2 }.count, 2)
    let gaps = zip(bubbles, bubbles.dropFirst()).map { $1.center.x - $0.center.x }
    expect((gaps.max() ?? 0) > 2 * (gaps.min() ?? 1), "irregular clusters")
    for tick in 0...24 {
        let row = Bubble.form(in:s, charge:CGFloat(tick)/24, pressure:1)
        expect(row.allSatisfy { b in
            let r = b.diameter / 2
            return min(b.center.x, b.center.y, s.width-b.center.x, s.height-b.center.y) >= r
        }, "bubble stays in electrode canvas")
    }
}
