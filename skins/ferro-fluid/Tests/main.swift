import DockMagicKit
import SwiftUI

func luminance(_ gray: Double) -> Double {
    pow((gray + 0.055) / 1.055, 2.4)
}
for text in [Bath.ink, Bath.label] {
    let ratio = (luminance(Bath.frost * 0.955) + 0.05) / (luminance(text) + 0.05)
    print("Contrast over black with selection", ratio)
    expect(ratio >= 4.5, "Readable on the darkest part of a plate")
}

let on = Field().changing(to: 2, at: 8)
expect(on.strength(2, 8) == 0, "Rise starts at zero")
expect(abs(on.strength(2, 8.255) - 0.5) < 0.001, "Halfway through the rise")
expect(on.strength(2, 8.52) == 1, "Full rise")
let move = on.changing(to: 3, at: 9)
expect(move.strength(2, 9) == 1 && move.strength(3, 9) == 0, "Continuous on handoff")
let back = move.changing(to: 2, at: 9.2)
for i in [2, 3] {
    expect(abs(move.strength(i, 9.2) - back.strength(i, 9.2)) < 0.001, "Continuous on reversal")
}
let away = back.changing(to: nil, at: 10)
expect(away.strength(2, 10.45) > 0 && away.strength(2, 10.93) == 0, "Slow release")
expect(away.changing(to: nil, at: 11).residual.isEmpty, "Old state cleared")
for i in -100...100 {
    let x = Double(i)
    let p = Bath.pull(x, to: 0, scale: 75, strength: 1)
    expect(abs(x + p) <= abs(x) && x * (x + p) >= 0, "Pull toward tile, no overshoot")
}

for width in [16.0, 23.0, 28, 38, 60, 170, 310] {
    for height in [4.0, 5, 7, 11, 16] {
        let lane = CGRect(x: 4, y: 2, width: width, height: height)
        let joined = Bath.pair(lane, phase: 0, attraction: 0)
        let apart = Bath.pair(lane, phase: .pi, attraction: 0)
        let lifted = Bath.pair(lane, phase: .pi, attraction: 1)
        expect(joined.1.width == 0 && joined.0.width > apart.0.width, "Two drops merge into one larger drop")
        expect(apart.1.minX - apart.0.maxX > apart.1.height * 0.35, "Drops separate beyond the neck")
        expect(lifted.1.maxX <= lifted.0.maxX, "Drops gather under attraction")
        var contained = true
        for i in 0...240 {
            let (a,b) = Bath.pair(lane, phase: Double(i) * 0.09, attraction: 0)
            if a.width != a.height || b.width != b.height || !lane.contains(a) || (b.width > 0 && !lane.contains(b)) { contained = false }
        }
        expect(contained, "Crawling droplets stay whole")
    }
}

func layout(_ edge: DockEdge, _ count: Int, _ k: CGFloat) -> SkinContext {
    let bottom = edge == .bottom
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x:x*k,y:y*k,width:w*k,height:h*k)
    }
    var start: CGFloat = bottom ? 12 : 24
    var tiles: [CGRect] = []
    for i in 0..<count {
        let w = CGFloat([48, 171, 95, 232][i % 4])
        let h = CGFloat([54, 70, 108, 96][i % 4])
        tiles.append(bottom ? rect(start, 6, w, 55) : rect(3, start, 72, h))
        start += bottom ? w + 9 : h + 5
    }
    let size = bottom ? rect(0,0,start+72,67).size : rect(0,0,78,start+46).size
    var c = SkinContext(size: size, edge: edge, tiles: tiles)
    if bottom {
        c.separator = rect(start+3, 13, 1, 40)
        c.addButton = rect(start+26, 6, 26, 26)
        c.settingsButton = rect(start+26, 35, 26, 26)
    } else {
        c.pinButton = rect(31, 3, 16, 16)
        c.separator = rect(15,start+2,48,1)
        c.addButton = rect(15,start+13,21,21)
        c.settingsButton = rect(42,start+13,21,21)
    }
    return c
}
func checkCrown(_ bath: Bath, _ tile: CGRect) {
    let bounds = CGRect(origin: .zero, size: bath.c.size)
    let full = bath.fans(tile, 1)
    expect(full.count == 2 && full[0].sign != full[1].sign, "Two open fans")
    expect(abs(full[0].rise - full[1].rise) > 1, "Uneven shoulders")
    expect(bath.plate(tile, strength: 0) == tile, "Natural plate at rest")
    for s in [0.1, 0.36, 0.55, 0.85, 1] {
        let white = bath.plate(tile, strength: s)
        let fans = bath.fans(tile, s)
        let left = fans[0].silhouette.boundingRect
        let right = fans[1].silhouette.boundingRect
        expect(right.minX - left.maxX > tile.width * 0.1, "Pools leave the middle open")
        if let crest = bath.middle(fans) {
            let box = crest.boundingRect
            expect(box.minX > left.maxX && box.maxX < right.minX, "Separate central cluster")
            expect(box.minY > white.maxY && box.maxY <= bounds.maxY, "Short tips below plate")
        } else if bath.bottom && tile.width > 150 * bath.unit {
            expect(false, "Wide tile needs a center cluster")
        }
        for f in fans {
            let points = [f.point(0,0), f.tall, f.short, f.small, f.last, f.point(f.reach, f.apron * 0.24)]
            for point in points {
                expect(bounds.insetBy(dx:-0.001,dy:-0.001).contains(point), "Crown within Dock")
                expect(!white.contains(point), "Tips outside the white plate")
                expect(point.y > tile.minY + tile.height * 0.2, "Top stays open")
                expect(!bath.controls.contains { $0.insetBy(dx:0.001,dy:0.001).contains(point) }, "Crown clears controls")
            }
            if s == 1 {
                expect(f.rise > f.gutter * 2 && f.rise < f.gutter * 4.4, "Height follows available base width")
                expect(f.small.y < f.last.y && f.small.y > white.maxY, "Two shorter spikes under plate")
                let pool = f.silhouette
                for x in [0.12, 0.29, 0.46] {
                    expect(pool.contains(f.point(f.gutter * x, f.apron * 0.92)), "Solid broad flank")
                }
                expect(pool.contains(f.point(f.gutter * 0.27, f.rise * 0.49)), "Inset reflection")
                expect(pool.contains(f.point(f.gutter * 0.91, f.second * 0.49)), "Second reflection inside")
                expect(!pool.contains(f.point(f.reach * 0.87, f.apron * 0.05)), "Underside curves up")
                expect(f.tall.y < f.short.y && f.short.y < white.maxY, "Unequal heights")
                expect(f.tall.y < bath.fans(tile, 0.55)[f.sign > 0 ? 0 : 1].tall.y, "Tip rises from the pool")
            }
        }
    }
}

for edge in [DockEdge.bottom, .left, .right] {
    for count in [0, 1, 2, 6, 18] {
        for scale in [0.70, 1, 1.4] {
            let c = layout(edge, count, scale)
            let bath = Bath(c:c, time:0)
            let bounds = CGRect(origin:.zero, size:c.size)
            expect(bath.basins().count >= 2, "End artwork")
            if count == 1 && edge != .bottom {
                expect(bath.pinLane != nil, "Short side Docks have room for merging")
            }
            for box in bath.basins() + [bath.pinLane].compactMap({ $0 }) {
                expect(bounds.contains(box), "End drops within bounds")
                expect(!bath.controls.contains { $0.intersects(box) }, "End drops clear all controls")
            }
            for r in c.tiles {
                let room = bath.space(around:r)
                expect(min(room.left,room.right,room.above,room.below) > 0, "Room on every side")
                checkCrown(bath, r)
                let mid = bath.center(r)
                let p = bath.point(mid, bath.margin(r))
                expect(p.x == r.minX || p.x == r.maxX || p.y == r.maxY, "Outer shore aligns with tile")
            }
            if edge != .bottom {
                for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
                    let x = bath.unit * 5.6
                    let radius = bath.pocketRadius(a,b,anchor:x)
                    expect(radius >= 3 && radius < x, "Visible whole side drop")
                }
            }
        }
    }
}


// Sample a full pulse at the smallest tray size, including the side clearances.
for edge in [DockEdge.bottom, .left, .right] {
    let c = layout(edge, 4, 0.70)
    for frame in 0...36 {
        let bath = Bath(c: c, time: Double(frame) / 9)
        for r in c.tiles { checkCrown(bath, r) }
        for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
            let anchor = bath.unit * (6.2 + 1.6 * Double(frame) / 36)
            let radius = bath.pocketRadius(a,b,anchor:anchor,inner:true)
            let p = bath.point((bath.hi(a) + bath.lo(b)) / 2, bath.breadth - anchor)
            expect(radius < anchor, "Inside the rim")
            for tile in [a,b] {
                let curve = bath.radius(tile)
                let dx = max(0,abs(tile.midX - p.x) - tile.width/2 + curve)
                let dy = max(0,abs(tile.midY - p.y) - tile.height/2 + curve)
                expect(hypot(dx,dy) >= radius + curve - 0.001, "Bead clear of both plates")
            }
        }
    }
}

for edge in [DockEdge.left, .right] {
    let c = layout(edge, 3, 0.7)
    let bath = Bath(c:c, time:0)
    for tile in c.tiles {
        var previous = 0.0
        for frame in 1...81 {
            let s = Double(frame) / 100
            guard let drop = bath.transfer(tile,s) else {
                expect(false, "Transfer visible during flow")
                continue
            }
            let x = edge == .left ? drop.midX : c.size.width - drop.midX
            expect(x > previous, "Flow from outer edge to far corner")
            expect(drop.width < c.size.width * 0.35, "Transfer cannot span the Dock")
            expect(drop.minY >= bath.plate(tile, strength:s).maxY, "Flow below plate")
            expect(!bath.controls.contains { $0.intersects(drop) }, "Flow clears controls")
            previous = x
        }
        expect(bath.transfer(tile, 1) == nil, "Transfer merges at full hover")
    }
}
