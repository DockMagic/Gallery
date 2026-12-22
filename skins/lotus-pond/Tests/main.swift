import SwiftUI
import DockMagicKit

// Include compressed squares, wide widgets, and a full run of neighbouring tiles.
for side in [true, false] {
    for b: CGFloat in stride(from: 40, through: 108, by: 1) {
        for count in [0, 1, 2, 3, 6, 18, 35] {
            let label = "side=\(side) breadth=\(b) tiles=\(count)"
            var tiles: [CGRect] = []
            var u: CGFloat = side ? 21 : 12
            for n in 0..<count {
                let l = b * [0.77, 1.18, 2.9, 0.71][n % 4]
                tiles.append(side ? CGRect(x: 3, y: u, width: b-6, height: l)
                                  : CGRect(x: u, y: 6, width: l, height: b-12))
                u += l + (side ? 5 : 10)
            }
            let length = u + (side ? 40 : 54)
            var c = SkinContext(size: side ? CGSize(width: b, height: length) : CGSize(width: length, height: b),
                                edge: side ? .right : .bottom, tiles: tiles, hoveredIndex: nil, pressedIndex: nil)
            if side {
                c.pinButton = CGRect(x:b/2-8,y:4,width:16,height:14)
                c.separator = CGRect(x:12,y:u+3,width:b-24,height:1)
                c.addButton = CGRect(x:b/2-22,y:u+10,width:20,height:22)
                c.settingsButton = CGRect(x:b/2+2,y:u+10,width:20,height:22)
            } else {
                c.separator = CGRect(x:u+5,y:10,width:1,height:b-20)
                c.addButton = CGRect(x:u+15,y:4,width:29,height:b/2-5)
                c.settingsButton = CGRect(x:u+15,y:b/2+1,width:29,height:b/2-5)
            }
            let water = Shore(c)
            let protected = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
            let sites = water.decor + [water.visitor].compactMap { $0 }
            if count > 0 {
                expect(!water.decor.isEmpty, "Buds \(label)")
                expect(water.visitor != nil, "Dragonfly \(label)")
            }
            for (i,site) in sites.enumerated() {
                let d = site.diameter
                let box = CGRect(x: site.point.x-d/2, y: site.point.y-d/2, width:d, height:d)
                expect(d >= 13, "Readable size \(label)")
                expect(!protected.contains(where: { box.intersects($0) }), "Controls \(label)")
                for x in [box.minX,box.maxX] {
                    for y in [box.minY,box.maxY] {
                        expect(water.bank.contains(CGPoint(x:x,y:y)), "Round bank \(label)")
                    }
                }
                for other in sites.prefix(i) {
                    let separation = hypot(site.point.x - other.point.x, site.point.y - other.point.y)
                    expect(separation >= (d+other.diameter)/2, "Decorations separated \(label)")
                }
            }
            for i in tiles.indices {
                let radius = water.spread(tiles:tiles,focus:i)
                expect(radius > 0 && radius <= b * 2.7, "Bounded wave \(label)")
                if i + 3 < count {
                    let gap = side ? tiles[i+3].minY-tiles[i].maxY : tiles[i+3].minX-tiles[i].maxX
                    expect(radius < gap, "Third neighbour undisturbed \(label)")
                }
                expect(protected.allSatisfy { !$0.intersects(water.clearWater) }, "Wave misses controls \(label)")
            }
        }
    }
}
expect(Tide.phase(1, delay:1.1) == nil, "Second crest waits")
expect(Tide.phase(2.21,delay:2.2) != nil, "Third crest starts")
expect(Tide.pose(age:0.5,distance:0).lift < 0, "Hovered leaf lifts")
expect(Tide.pose(age:0.7,distance:1).tilt == 0, "Nearest waits")
expect(Tide.pose(age:1.5,distance:1).tilt > 0, "Nearest rocks")
expect(Tide.pose(age:1.5,distance:2).tilt == 0, "Second waits")
expect(Tide.pose(age:2.4,distance:2).tilt > 0, "Second rocks")
expect(Tide.pose(age:2.4,distance:3).tilt == 0, "Distant leaves stay still")
expect(Tide.pose(age:2.4,distance:1).tilt == -Tide.pose(age:2.4,distance:-1).tilt, "Opposite banks")
expect(Tide.visit(3) == 1 && Tide.visit(20) == 0 && Tide.visit(39) == 1, "Visitor returns after stillness")
for i in 0...576 {
    let t = Double(i)/8
    let a = Tide.visit(t)
    expect(a >= 0 && a <= 1 && abs(Tide.visit(t+0.125)-a) < 0.07, "Slow fade")
    for d in 0...2 {
        let p = Tide.pose(age:t,distance:d)
        let q = Tide.pose(age:t+0.125,distance:d)
        expect(abs(p.lift-q.lift) < 0.005 && abs(p.tilt-q.tilt) < 0.012, "Smooth motion at 8 fps")
    }
}
for hex in [Lily.heart, Lily.edge, Lily.sunlit, 0x0B635C, 0x053C42] {
    let components = [16,8,0].map { Double((hex >> $0) & 255)/255 }
    func luminance(_ values: [Double]) -> Double {
        let linear = values.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0+0.055)/1.055,2.4) }
        return linear[0]*0.2126 + linear[1]*0.7152 + linear[2]*0.0722
    }
    let foreground = components.map { 0.94 + $0*0.06 }
    let contrast = (luminance(foreground)+0.05)/(luminance(components)+0.05)
    print(String(hex,radix:16),contrast)
    expect(contrast >= 4.5, "Secondary type over leaf and water")
}
