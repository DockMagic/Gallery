import SwiftUI

// Preview geometry in points, with an additional compact side-button fixture below.
let bottom = Optics(side: false, size: CGSize(width: 872, height: 48), tiles: [
    CGRect(x: 8, y: 4, width: 123, height: 40), CGRect(x: 137, y: 4, width: 172, height: 40),
    CGRect(x: 315, y: 4, width: 40, height: 40), CGRect(x: 361, y: 4, width: 173, height: 40),
    CGRect(x: 540, y: 4, width: 221, height: 40), CGRect(x: 767, y: 4, width: 45, height: 40)
])
let upright = Optics(side: true, size: CGSize(width: 56, height: 420), tiles: [
    CGRect(x: 2.5, y: 18, width: 51, height: 71), CGRect(x: 2.5, y: 93, width: 51, height: 50),
    CGRect(x: 2.5, y: 146, width: 51, height: 39), CGRect(x: 2.5, y: 188, width: 51, height: 80),
    CGRect(x: 2.5, y: 271, width: 51, height: 59), CGRect(x: 2.5, y: 333, width: 51, height: 51)
])

func checkFace(_ o: Optics, _ i: Int, _ dx: CGFloat, _ dy: CGFloat) {
    let r = o.slots[i].insetBy(dx: dx, dy: dy)
    let core = o.shell(i, 1)
    for x in [r.minX, r.maxX] {
        for y in [r.minY, r.maxY] {
            expect(core.contains(CGPoint(x: x, y: y)), "Face clearance at \(x), \(y) in bay \(i)")
        }
    }
}
for i in 0..<6 {
    checkFace(bottom, i, i == 2 ? 6 : 4, 10)
    checkFace(upright, i, i == 2 ? 6 : 10, i == 4 ? 10 : 11)
}

for side in [true, false] {
    for depth in [CGFloat(32), 40, 48, 56, 68, 80, 96] {
        var tiles: [CGRect] = []
        var x: CGFloat = side ? 18 : 8
        let pad: CGFloat = side ? 2.5 : 4
        let gap: CGFloat = side ? 3 : 6
        for multiple in 1...5 {
            let width = (depth-2*pad)*CGFloat(multiple)
            let slot = CGRect(x: x, y: pad, width: width, height: depth-2*pad)
            tiles.append(Optics.axis(slot, side))
            x += width+gap
        }
        let size = Optics.axis(CGRect(x: 0, y: 0, width: x+60, height: depth), side).size
        let o = Optics(side: side, size: size, tiles: tiles)
        expect(o.posts.count == tiles.count+1, "Shared bars")
        for i in tiles.indices {
            let r = o.slots[i]
            let crop = Optics.axis(o.litBounds(i), side)
            expect(crop.minX <= o.posts[i]-4 && crop.maxX >= o.posts[i+1]+4, "Room for rivets")
            expect(o.shell(i, 1).contains(CGPoint(x: r.midX, y: r.midY)), "Open face")
            if !side && i > 0 {
                expect(o.posts[i]+o.endInset(i) <= r.minX+0.01 && o.posts[i+1]-o.endInset(i) >= r.maxX-0.01,
                       "Wide face clear to ends")
            }
            expect(o.glassDepth(i) <= depth/4, "Safe crown")
            let length = o.posts[i+1] - o.posts[i]
            let fraction = 2 * Optics.beamRadius(length, pressed: false) / length
            expect(fraction >= 0.15 && fraction <= 0.20001, "Narrow beam across sizes")
            expect(abs(2 * Optics.beamRadius(length, pressed: true) / length - 0.25) < 0.001, "Press width")
            let crest = Optics.crestLength(length)
            expect((0.25...0.30).contains(crest / length), "Faded crest length")
            let skirt = Optics.bloomRadius(length, pressed: false)
            expect(skirt > crest/2 && skirt < 0.3 * length, "Soft edge around a narrow core")
            expect(crop.minX < o.posts[i] - o.haloRadius &&
                   crop.maxX > o.posts[i+1] + o.haloRadius, "Post halos fit inside the light canvas")
        }
    }
}
expect(Optics(side: false, size: CGSize(width: 75, height: 48), tiles: []).posts.isEmpty, "Controls alone")

// Protect every corner of the short slot, including the last letter and the icon.
// Exercise both exterior posts and the ones shared with taller tiles.
for width in [CGFloat(48), 56, 67.81579, 80, 96] {
    for height in [CGFloat(25), 30, 32, 36] {
        var y: CGFloat = 18
        let tiles = [height, 76, height, 55, height].map { h in
            defer { y += h+3 }
            return CGRect(x: 2.5, y: y, width: width-5, height: h)
        }
        let o = Optics(side: true, size: CGSize(width: width, height: y+32), tiles: tiles)
        for i in [0, 2, 4] {
            let slot = o.slots[i]
            checkFace(o, i, 0, 0)
            for j in o.slots.indices where abs(i-j) <= 1 {
                let mask = o.lightMask(j, includeNeighbors: true)
                let xs = [slot.minX, slot.midX, slot.maxX]
                let ys = [slot.minY, slot.midY, slot.maxY]
                let clear = xs.allSatisfy { x in
                    ys.allSatisfy { y in !mask.contains(CGPoint(x: x, y: y), eoFill: true) }
                }
                expect(clear, "Even the next post's halo clears the entire short button")
            }
            expect(o.ribs(i) == 1 && o.endInset(i) == 0, "Single short rib and no end inset")
            expect(o.posts[i] + o.postWidth(i)/2 < slot.minX && o.posts[i+1] - o.postWidth(i+1)/2 > slot.maxX,
                   "Both posts clear of the short slot")
            expect(o.rail(i) < slot.minY && o.glassDepth(i) < slot.minY, "Rail and glass in gutter")
            for t in [0.0, 0.37, 0.55, 0.69, 0.784, 1] {
                let edge = o.shell(i, t)
                let protected = slot.insetBy(dx: -0.2, dy: -0.15)
                expect(edge.contains(CGPoint(x: protected.minX, y: protected.minY))
                    && edge.contains(CGPoint(x: protected.maxX, y: protected.maxY)), "Light clears full slot")
            }
        }
    }
}

for count in [1, 2] {
    var times = [Double]()
    for k in 0..<(count*2) {
        var last: CGFloat = -1
        var monotone = true
        var peak: Double = 0
        for frame in 0...195 {
            let sec = Double(frame)/30
            let p = Optics.swing(sec)
            let q = Optics.focus(p, rib: k/2, far: k%2 == 1, count: count)
            if q < last || q < 0 || q > 1 { monotone = false }
            if last < 0.5 && q >= 0.5 { peak = sec }
            last = q
        }
        times.append(peak)
        expect(monotone && abs(last-1) < 0.001, "Full sweep")
    }
    for i in times.indices.dropFirst() { expect(times[i-1]-times[i] > 0.25, "Distinct flashes") }
}
expect(abs(Optics.swing(13)) < 0.001 && abs(Optics.swing(3.25)-0.5) < 0.001, "Round trip and preview")
for pressed in [false, true] {
    expect(Optics.glint(0, pressed: pressed) == 1, "Post catches beam")
    expect(Optics.glint(0.5, pressed: pressed) == 0 && Optics.glint(1, pressed: pressed) == 0,
           "Distant brass remains unlit")
}
func luminance(_ rgb: Int) -> Double {
    func lin(_ c: Int) -> Double {
        let x = Double(c)/255
        return x < 0.04045 ? x/12.92 : pow((x+0.055)/1.055, 2.4)
    }
    return 0.2126*lin(rgb>>16) + 0.7152*lin((rgb>>8)&255) + 0.0722*lin(rgb&255)
}
for ink in [0xfff6df, 0xf1e7cf] {
    let ratio = (luminance(ink)+0.05)/(luminance(0x061e21)+0.05)
    expect(ratio > 7, "Face contrast")
}
for o in [bottom, upright] {
    for i in o.slots.indices {
        let glass = o.lightMask(i, includeNeighbors: false)
        let spill = o.lightMask(i, includeNeighbors: true)
        for j in o.slots.indices where abs(i-j) <= 1 {
            let face = o.shell(j, 1)
            let tile = o.slots[j]
            var masked = true
            for x in stride(from: tile.minX, through: tile.maxX, by: 1) {
                for y in stride(from: tile.minY, through: tile.maxY, by: 1) {
                    let point = CGPoint(x: x, y: y)
                    if face.contains(point) && (spill.contains(point, eoFill: true) ||
                                               glass.contains(point, eoFill: true)) { masked = false }
                }
            }
            expect(masked, "Lens centre excludes light from this bay and its neighbours")
        }
        for y in [o.glassDepth(i) / 2, o.depth - o.glassDepth(i) / 2] {
            expect(glass.contains(CGPoint(x: o.slots[i].midX, y: y), eoFill: true),
                   "Light reaches both glass flanks")
            if i > 0 {
                let adjacent = o.glassDepth(i - 1) / 2
                let reflected = CGPoint(x: o.posts[i] - 0.4 * o.haloRadius,
                                        y: y < o.depth / 2 ? adjacent : o.depth - adjacent)
                expect(spill.contains(reflected, eoFill: true), "Post halo reaches nearby glass")
            }
        }
        var clean = true
        let paths = [0.0, 0.185, 0.275, 0.345, 0.392, 0.50, 0.685, 0.775, 0.845, 0.892, 1].map { o.shell(i, $0) }
        for a in stride(from: o.posts[i], through: o.posts[i+1], by: 0.5) {
            for b in stride(from: CGFloat(1), through: o.depth/2, by: 0.5) {
                var outside = false
                for path in paths {
                    let inside = path.contains(CGPoint(x: a, y: b))
                    if inside && outside { clean = false }
                    if !inside { outside = true }
                }
            }
        }
        expect(clean, "Nested glass and light masks")
    }
}
