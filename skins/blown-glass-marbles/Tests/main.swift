import Foundation
import SwiftUI

// Test every lamp, including the overlap from one fade to the next.
for n in 0...120 {
    var seen = Set<Int>()
    var good = true
    for step in 0..<max(1,n) {
        let lights = Inlay.lights(at:(Double(step)+0.5)*2.8,count:n)
        let ids = lights.map { $0.0 }
        seen.formUnion(ids)
        good = good && Set(ids).count == min(3,n) && ids.count == min(3,n)
        good = good && lights.allSatisfy { (0..<n).contains($0.0) && (0...1).contains($0.1) }
        let end = Double(step)*2.8
        let before = Dictionary(uniqueKeysWithValues:Inlay.lights(at:end-0.001,count:n))
        let after = Dictionary(uniqueKeysWithValues:Inlay.lights(at:end+0.001,count:n))
        for id in Set(before.keys).union(after.keys) {
            good = good && abs((before[id] ?? 0)-(after[id] ?? 0)) < 0.002
        }
    }
    expect(good && seen.count == n, "smooth cycle for \(n) discs")
}

func checkBar(side: Bool, width: CGFloat, count: Int) {
    let tag = "\(side ? "vertical" : "horizontal") \(width) x \(count)"
    func frame(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        side ? CGRect(x:y,y:x,width:h,height:w) : CGRect(x:x,y:y,width:w,height:h)
    }
    var tiles = [CGRect]()
    var controls = [CGRect]()
    if side { controls.append(frame(3,width*0.4,12,width*0.2)) }
    var x: CGFloat = side ? 18 : 8
    for i in 0..<count {
        let length = width * (side ? [0.9,1.4,0.7][i%3] : [1,2.4,3.6,4.6][i%4])
        tiles.append(frame(x,3,length,width-6))
        x += length + (side ? 3 : 6)
    }
    let divider = frame(x+1,6,1,width-12)
    let button = min(19,(width-10)*0.37)
    let end = x + 6
    controls.append(frame(end,width/2-button-1,button,button))
    controls.append(frame(end,width/2+1,button,button))
    let size = frame(0,0,end+button+(side ? 7 : 15),width).size
    let design = Inlay(size:size,side:side,tiles:tiles,controls:controls,divider:divider)
    let pieces = design.pieces
    var clear = true, apart = true
    var largest: CGFloat = 0
    for (i,p) in pieces.enumerated() {
        largest = max(largest,2*p.radius)
        let phase = (p.pivot.x+p.pivot.y)*0.038
        for sign in [-1.0,1.0] {
            let (point,a) = p.turned(at:(sign * .pi/2 - phase)/1.42)
            clear = clear && design.fits(point,p.radius) && p.radius >= 4.4
            clear = clear && abs(a-p.angle-sign*0.52) < 0.0001
            for q in pieces.prefix(i) where abs(q.center.x-p.center.x) < width && abs(q.center.y-p.center.y) < width {
                let d = hypot(q.center.x-p.center.x, q.center.y-p.center.y)
                apart = apart && d >= p.radius+q.radius
            }
        }
    }
    let gapsClear = pieces.filter { $0.exposed }.allSatisfy { p in
        tiles.allSatisfy { tile in
            let r = design.plateRadius(tile)
            return distance(p.center,tile.insetBy(dx:r,dy:r)) >= p.radius + r
        }
    }
    expect(gapsClear,"full-color discs outside the plates on \(tag)")
    expect(clear && apart, "whole, spaced and clear of hardware \(tag)")
    if count > 0 {
        expect(largest > width*0.36,"largest disc \(largest) in \(tag)")
        expect(tiles.allSatisfy { tile in
            let nearby = Slab(layout:design,focus:tile,pressed:false).movingPieces
            return nearby.contains { tile.contains(pieces[$0].center) }
        },"lamp on every tile \(tag)")
    }
    if width >= 42 && count > 0 {
        expect(pieces.contains { $0.face >= 8 && $0.swing > 0 }, "flowers \(tag)")
        expect(pieces.contains { $0.face < 8 }, "rings \(tag)")
    }
}
for side in [false,true] {
    for width: CGFloat in [28,32,42,48,55,64,88] {
        for n in [0,1,3,6,20] { checkBar(side:side,width:width,count:n) }
    }
}

// Real-size groups, with all the pieces that would move on a hover.
for side in [false,true] {
    let widths: [CGFloat] = side ? [71,108,55,93,71] : [195,273,64,354,71]
    var x: CGFloat = side ? 25 : 13
    var tiles = [CGRect]()
    for w in widths {
        tiles.append(side ? CGRect(x:3,y:x,width:70,height:w) : CGRect(x:x,y:6,width:w,height:65))
        x += w + (side ? 5 : 10)
    }
    let buttons = side
        ? [CGRect(x:30,y:4,width:16,height:16),CGRect(x:14,y:x+12,width:22,height:22),CGRect(x:41,y:x+12,width:22,height:22)]
        : [CGRect(x:x+27,y:6,width:30,height:30),CGRect(x:x+27,y:40,width:30,height:30)]
    let size = side ? CGSize(width:77,height:x+43) : CGSize(width:x+81,height:77)
    let divider = side ? CGRect(x:14,y:x+3,width:49,height:1) : CGRect(x:x+4,y:14,width:1,height:49)
    let layout = Inlay(size:size,side:side,tiles:tiles,controls:buttons,divider:divider)
    let ps = layout.pieces
    expect(ps.contains { $0.swing == 0 && $0.center.y > size.height-42 },"control end inlay")
    for (a,b) in zip(tiles,tiles.dropFirst()) {
        let mid = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
        let gap = ps.indices.filter {
            ps[$0].exposed && abs((side ? ps[$0].center.y : ps[$0].center.x) - mid) < 0.1
        }
        let hover = Slab(layout: layout,focus: a,pressed: false).movingPieces
        expect(gap.count >= 2 && gap.allSatisfy(hover.contains), "gap lights on both sides of the rim")
    }
    for tile in tiles {
        let lit = Set(Slab(layout:layout,focus:tile,pressed:false).movingPieces)
        var safe = true
        var moved = false
        for step in 0..<40 {
            let t = Double(step)/8
            let positions = ps.indices.map { lit.contains($0) ? ps[$0].turned(at:t).0 : ps[$0].center }
            for i in lit {
                let p = positions[i]
                if hypot(p.x-ps[i].center.x,p.y-ps[i].center.y) > 0.5 { moved = true }
                safe = safe && layout.fits(p,ps[i].radius)
                for j in ps.indices where j != i {
                    let d = hypot(p.x-positions[j].x,p.y-positions[j].y)
                    if d < ps[i].radius + ps[j].radius { safe = false }
                }
            }
        }
        expect(moved && safe,"visible, collision-free swirl on \(tile)")
    }
}

func contrast(_ pigment: CGColor, _ ink: Int, _ opacity: Double) -> Double {
    let rgb = pigment.components!
    let base = Cane.color(ink).components!
    var luma = 0.0
    for i in 0...2 {
        let c = Double(rgb[i])*(1-opacity) + Double(base[i])*opacity
        let channel = c <= 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4)
        luma += [0.2126,0.7152,0.0722][i]*channel
    }
    return 1.05/(luma+0.05)
}
var lowest = 21.0
for g in Cane.colors {
    for hex in [g.body,g.edge,g.core,g.eye,g.petal] {
        lowest = min(lowest,contrast(Cane.submerged(hex),Slab.quietPlate.ink,Slab.quietPlate.opacity))
    }
}
let lamp = contrast(Cane.color(0xffffff),Slab.litPlate.ink,Slab.litPlate.opacity)
print("Minimum base pigment contrast",lowest,"White lamp contrast",lamp)
let quiet = contrast(Cane.color(0xffffff),Slab.quietPlate.ink,Slab.quietPlate.opacity)
expect(lowest > 15 && quiet > 14 && lamp > 15, "strong contrast even at peak brightness")
expect(Slab.quietPlate.opacity >= 0.90 && Slab.litPlate.opacity >= Slab.quietPlate.opacity,
       "at most ten percent of the mosaic shows through a tile, including hover")
expect(Cane.faces.count == 48 && Cane.faces.allSatisfy { $0.width == 96 && $0.height == 96 },"all cut faces cached")
