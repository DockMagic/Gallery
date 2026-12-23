import SwiftUI
import Foundation
import DockMagicKit
func inspect(side: Bool, length: CGFloat, cross: CGFloat) {
    let scale = cross/76
    let tile = side
        ? CGRect(x:4*scale,y:12*scale,width:cross-8*scale,height:length)
        : CGRect(x:12*scale,y:6*scale,width:length,height:cross-12*scale)
    let size = side ? CGSize(width:cross,height:length+24*scale) : CGSize(width:length+24*scale,height:cross)
    let tray = Tray(tile,bar:size,side:side,seed:137)
    let p = tray.mold
    let n = p.lobes.count
    let s = tray.unit
    let protected = tile.insetBy(dx:6,dy:6)
    for x in [protected.minX,protected.maxX] {
        for y in [protected.minY,protected.maxY] {
            expect(tray.clearance.contains(.init(x:x,y:y)), "6 pt inset stays flat at each corner \(tile)")
        }
    }
    if !side && length >= tile.height*1.35 {
        let bar = Press.bar(size,unit:s)
        let border = bar.lobes.filter { $0.a.y == $0.b.y && $0.a.y < size.height/2 }
        let innerEdge = (border.map { $0.a.y }.max() ?? size.height) + 0.8*s
        for lift in [0.0,tray.travel*0.18,tray.travel] {
            let lip = tray.raised(lift)
            let topGap = lip.lip.boundingRect.minY - 0.55*s - innerEdge
            let bottomGap = size.height-lip.lip.boundingRect.maxY - 0.85*s - innerEdge
            // The raised rim travels into the upper band by the full lift.
            expect(topGap + lift >= 1.94*s && bottomGap >= 1.94*s && topGap > 0,"Diamond band survives lift \(topGap) \(bottomGap)")
        }
    }
    let pt = p.catchLight(0)
    let end = p.catchLight(1)
    expect(hypot(pt.x-end.x,pt.y-end.y)<0.001,"lap closes")
    expect(tray.travel == 2.75,"lift")
    expect(tray.shadowDrop == 4.5,"Rosy shadow falls below the raised glass")
    for lift in [0.18*tray.travel,0.5*tray.travel,tray.travel] {
        let lifted = tray.raised(lift)
        let uniform = zip(p.lobes,lifted.lobes).allSatisfy { a,b in
            a.a.shift(0,-lift) == b.a && a.b.shift(0,-lift) == b.b &&
            a.crest.shift(0,-lift) == b.crest && a.u == b.u && a.v == b.v
        }
        expect(uniform,"Every crest and join lifts equally and the floor stays put")
    }
    expect(p.catchWeight(0) == 1 && p.catchWeight(1) == 0 && p.catchWeight(-1) == 0,
           "Only the scallop under a catch lights up")
    expect(abs(p.catchWeight(0.5) + p.catchWeight(-0.5) - 1) < 0.001,
           "No flash or dark interval over a seam")
    let height = p.bounds.height
    if cross == 77 && length < tile.height*1.15 {
        expect(p.basin.minX-p.bounds.minX >= 4 && p.bounds.maxX-p.basin.maxX >= 4,
               "Square tile has four point walls at the sides")
    }
    if cross == 77 && length > tile.height*1.4 && !side {
        expect(min(p.basin.minY-p.bounds.minY,p.bounds.maxY-p.basin.maxY) >= 4,
               "Wide tray has a four point wall on both long edges")
    }
    if side && cross == 77 && height > tile.width {
        expect(p.basin.minX-p.bounds.minX >= 4 && p.bounds.maxX-p.basin.maxX >= 4,
               "Long side trays have a four point wall on both long edges")
    }
    var minReach = 100.0, minHeight = 100.0, minSpan = 100.0
    var inBounds = true
    var complete = true
    var strokeClear = true
    var pathLength = 0.0
    for (i,l) in p.lobes.enumerated() {
        let next = p.lobes[(i+1)%n]
        if hypot(l.b.x-next.a.x,l.b.y-next.a.y)>0.001 { complete = false }
        let step = hypot(l.light.x-next.light.x,l.light.y-next.light.y)
        pathLength += step
        minSpan = min(minSpan,step)
    }
    for j in 0..<n*12 {
        let t = CGFloat(j)/CGFloat(n*12)
        for lift in [0.0,tray.travel*0.18,tray.travel*0.5,tray.travel] {
            let (a,angle,room) = tray.glint(at:t,lift:lift)
            let (span,out,inner) = tray.flareSize(a,angle:angle,scale:s,beat:cos(t*CGFloat(n)*2 * .pi),room:room)
            minReach = min(minReach,span)
            minHeight = min(minHeight,out+inner)
            let bounds = tray.roomForLight.insetBy(dx:-0.01,dy:-0.01)
            for (x,y) in [(-span,0.0),(span,0.0),(0.0,-out),(0.0,inner)] {
                let b = a.shift(x*cos(angle)-y*sin(angle),x*sin(angle)+y*cos(angle))
                // Even the stroke fits on the outer side of the tangent plane.
                let projectedGap = room-y
                if projectedGap < tray.flashStroke-0.001 { strokeClear = false }
                if !bounds.contains(b) || tray.clearance.contains(b) { inBounds = false }
            }
        }
    }
    expect(pathLength > 2*length && minSpan > 6, "Distinct catches around the perimeter")
    expect(complete,"contiguous mould")
    expect(strokeClear,"Star outline clears the flat base")
    expect(inBounds,"all rays outside content and within tile area")
    expect(minReach > 0 && minHeight>0,"continuous visible light")

    if abs(length/cross-(side ? 0.91 : 0.83)) < 0.001 {
        let ring = (side ? 20.0 : 23.6)*s
        let clearance = min(tray.safe.width,tray.safe.height)*0.5-ring
        expect(clearance>=8,"gauge clearance \(clearance) at \(cross)")
    }
}
for edge in [true,false] {
    for cross: CGFloat in [54,64,76,77,90,100] {
        for ratio: CGFloat in [1,1.25,1.4,1.5,2,4.25,5] {
            inspect(side:edge,length:cross*(edge ? 0.91 : 0.83)*ratio,cross:cross)
        }
    }
}
func luminance(_ rgb: Int) -> Double {
    func channel(_ x: Int) -> Double {
        let s = Double(x & 255)/255
        return s < 0.04045 ? s/12.92 : pow((s+0.055)/1.055,2.4)
    }
    return 0.2126*channel(rgb >> 16)+0.7152*channel(rgb >> 8)+0.0722*channel(rgb)
}
for ink in [0x491f2a,0x69313e] {
    let contrast = (luminance(0xfff1f1)+0.05)/(luminance(ink)+0.05)
    expect(contrast>7,"text contrast")

}

for side in [true,false] {
    let size = side ? CGSize(width:78,height:580) : CGSize(width:1386,height:76)
    let context = SkinContext(size:size,edge:side ? .left : .bottom)
    let cuts = Glimmer(c:context).cuts
    expect(!cuts.isEmpty,"visible idle sparkle")

}
