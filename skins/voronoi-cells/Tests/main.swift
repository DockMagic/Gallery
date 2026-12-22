import Foundation
import SwiftUI

func verifyMesh(_ size: CGSize, _ tile: CGRect, _ t: Double) {
    let mesh = Mosaic(size: size, time: t)
    let next = Mosaic(size: size, time: t + 0.125)
    let wave = mesh.wave(from: tile)
    var area = 0.0
    var reciprocal = true
    var coverage = true
    var spread = true
    var maximumSpeed = 0.0
    var sideCounts = [0,0,0,0]
    let probes = [
        CGRect(x: tile.minX, y: tile.minY, width: 1, height: tile.height),
        CGRect(x: tile.maxX - 1, y: tile.minY, width: 1, height: tile.height),
        CGRect(x: tile.minX, y: tile.minY, width: tile.width, height: 1),
        CGRect(x: tile.minX, y: tile.maxY - 1, width: tile.width, height: 1)
    ]
    for (i, cell) in mesh.facets.enumerated() {
        let step = cell.site - next.facets[i].site
        maximumSpeed = max(maximumSpeed, hypot(step.x, step.y) * 8)
        var a = cell.corners.last!.point
        for v in cell.corners {
            let b = v.point
            area += (a.x*b.y - a.y*b.x) * 0.5
            if v.across >= 0 {
                let other = mesh.facets[v.across]
                let delta = b - cell.site, d2 = b - other.site
                reciprocal = reciprocal && other.corners.contains { $0.across == i }
                reciprocal = reciprocal && abs(hypot(delta.x,delta.y) - hypot(d2.x,d2.y)) < 1e-6
            }
            a = b
        }
        if cell.touches(tile) {
            coverage = coverage && wave[i]?.strength == 1
            for j in probes.indices where cell.touches(probes[j]) { sideCounts[j] += 1 }
        }
        if let arrival = wave[i], arrival.hop > 0 {
            spread = spread && cell.corners.contains { v in
                v.across >= 0 && wave[v.across]?.hop == arrival.hop - 1
            }
        }
    }
    expect(abs(area - size.width * size.height) < 1e-5, "bar fully tiled")
    expect(reciprocal, "bisectors and paired neighbour edges")
    expect(coverage && sideCounts.min()! >= 2, "full contact on four sides")
    expect(spread, "adjacent steps")
    expect(maximumSpeed > 0.05 && maximumSpeed < 0.6, "slow seed drift")
    expect(wave.compactMap { $0 }.filter { $0.hop == 0 }.count == 1, "one wave origin")
    let pulse = Wash(frame: tile, start: 0)
    let elapsed = [0.0, 0.125, 0.25, 0.5, 1.0]
    let totals = elapsed.map { now in wave.reduce(0.0) { $0 + pulse.amount($1, now: now) } }
    expect(totals[0] < totals[1] && totals[1] < totals[2] && totals[2] <= totals[3] && totals[3] <= totals[4], "grows")
    if t == 0 { print(size, "cells", mesh.facets.count, "four edges",sideCounts, "wave",totals.map{ Int($0) }) }
}
for t in [0.0, 11.2, 31.0, 110.3, 9431.0] {
    verifyMesh(CGSize(width: 94,height:32),CGRect(x:6,y:4,width:25,height:24),t)
    verifyMesh(CGSize(width: 873,height:48),CGRect(x:137,y:4,width:171,height:40),t)
    verifyMesh(CGSize(width: 2021,height:76),CGRect(x:1770,y:4,width:195,height:68),t)
    verifyMesh(CGSize(width: 38,height:100),CGRect(x:2,y:14,width:34,height:30),t)
    verifyMesh(CGSize(width: 56,height:420),CGRect(x:2,y:93,width:52,height:51),t)
    verifyMesh(CGSize(width: 86,height:1510),CGRect(x:2,y:820,width:82,height:127),t)
}
for end in [0.07,0.3,2.0] {
    let w = Wash(frame: .zero, start: 0, end: end)
    for h in 0...24 {
        let a = Mosaic.Arrival(hop:h, strength:1)
        let levels = [0,0.1,0.3,0.6,0.9].map { w.amount(a, now: end + $0) }
        expect(levels == levels.sorted(by: >) && levels.last == 0, "drain after exit")
        expect(levels.first == Wash(frame:.zero,start:0).amount(a,now:end), "no jump on exit")
    }
}
func brightness(_ hex: Int) -> Double {
    func linear(_ shift: Int) -> Double {
        let x = Double((hex >> shift) & 255) / 255
        return x < 0.04045 ? x/12.92 : pow((x+0.055)/1.055, 2.4)
    }
    return linear(16)*0.2126 + linear(8)*0.7152 + linear(0)*0.0722
}
for plate in [0x111f2c,0x472d26,0x553328,0x703e29] {
    let contrast = (brightness(0xd9e8f2)+0.05)/(brightness(plate)+0.05)
    expect(contrast >= 4.5, "secondary text on plate")
    print("Contrast",contrast)
}
for tone in Slate.tones {
    for warm in Slate.warm {
        expect(Slate.color(tone,to:warm,amount:1) == Slate.color(warm), "apricot fill")
        expect(Slate.color(tone,to:warm,amount:0) == Slate.color(tone), "original colour restored")
    }
}

let firstTile = CGRect(x: 6,y: 4,width: 50,height: 40)
let secondTile = firstTile.offsetBy(dx: 60, dy: 0)
let firstWash = Wash.moved([], to: firstTile, at: 1)
let both = Wash.moved(firstWash, to: secondTile, at: 1.3)
expectEqual(both.count, 2)
expect(both.first?.end == 1.3 && both.last?.end == nil, "old wave recedes on tile change")
let stopped = Wash.moved(both, to: nil, at: 1.5)
expect(stopped.first?.end == 1.3 && stopped.last?.end == 1.5, "each starts draining once")
expect(Wash.moved(stopped, to: nil, at: 2.5).isEmpty, "expired trail cleared")
var trail = [Wash]()
for i in 0..<50 {
    trail = Wash.moved(trail, to: firstTile.offsetBy(dx: Double(i)*55,dy: 0), at: Double(i)*0.05)
}
expect(trail.count <= 4, "bounded work while moving quickly")
