import Foundation

// Preview fixtures. Along the tile, text begins 4 pt in and the gauge
// radius is 15 pt on the bottom, 14 pt on either side.
for i in 0...100 {
    let phase = Opening(t:CGFloat(i)/100)
    expect(phase.fall == 0 || phase.release == 1, "release before fall")
    expect(phase.lift == 0 || phase.fall == 1, "fall before lift")
    for side in [false,true] {
        let depth: CGFloat = side ? 50 : 40
        let unit: CGFloat = side ? 1.16 : 1
        for span in [side ? depth*0.8 : depth,depth,depth*1.5,depth*5] {
            for far in [false,true] {
                let mid = depth/2 - phase.lift*2
                let fit = Fastening(span:span,depth:depth,unit:unit,mid:mid,side:side,far:far,phase:phase)
                let p = fit.screenCentre
                let along = side ? p.y : p.x
                expect((side ? p.x : p.y) == (side ? depth-mid : mid), "centred across short end")
                expect((along > span/2) == far, "opposite ends")
                expect(abs(along-(far ? span : 0)) < 6, "on end rim")
                expect(fit.ring.midY == 0, "buckle centred on strap")
                let clearance = fit.compact ? span/2-(side ? 14 : 15) : (side ? (span-28)/2 : 4)
                let tail = max(fit.keeper,fit.bend.x,fit.tip.x)+fit.tailWidth/2+0.35
                let hardware = max(fit.bandEnd+0.25,fit.ring.maxX,fit.tongue.x+1,fit.hinge.x+1)
                if !side && !fit.compact {
                    expect(fit.ring.maxX+3 <= clearance, "three points between clock and brass")
                }
                expect(max(hardware,tail)*unit < clearance, "leather and brass outside content")
                if i == 100 {
                    expect(fit.tip.y >= 12 && fit.tongue.y < fit.ring.minY, "tail and tongue open")
                    expect(side || fit.tip.x < fit.keeper, "falls outwards")
                }
            }
        }
    }
}
expect(Opening(t:1).lift > 0.999, "opens fully")
expect(Opening(t:0.88).lift*6.4 > 4.5, "visible preview lining")

// Test both canvas axes in screen coordinates, including the part beyond
// the original tile. The quadratic tail stays inside its control hull.
for side in [false,true] {
    for scale: CGFloat in [0.8,1,1.16,2] {
        let depth: CGFloat = (side ? 43 : 40)*scale
        for span in [side ? depth*0.8 : depth,depth,depth*1.5,depth*5] {
            let tile = CGRect(x:0,y:0,width:side ? depth : span,height:side ? span : depth)
            let extra = Fastening.padding*scale
            let canvas = tile.insetBy(dx:-extra,dy:-extra)
            for far in [false,true] {
                for step in 0...100 {
                    let phase = Opening(t:CGFloat(step)/100)
                    let mid = depth/2 - phase.lift*2.1*scale
                    let fit = Fastening(span:span,depth:depth,unit:scale,mid:mid,side:side,far:far,phase:phase)
                    func box(_ p: CGPoint, _ radius: CGFloat) -> CGRect {
                        let x = fit.origin.x + (far ? -1 : 1)*p.x*scale
                        let y = mid+p.y*scale
                        let r = radius*scale
                        return CGRect(x:(side ? depth-y : x)-r,y:(side ? x : y)-r,width:2*r,height:2*r)
                    }
                    var ink = box(CGPoint(x:fit.bandStart,y:-fit.bandHeight/2),0.25)
                    ink = ink.union(box(CGPoint(x:fit.bandEnd,y:fit.bandHeight/2),0.25))
                    ink = ink.union(box(CGPoint(x:fit.ring.minX,y:fit.ring.minY),0.05))
                    ink = ink.union(box(CGPoint(x:fit.ring.maxX,y:fit.ring.maxY),0.05))
                    ink = ink.union(box(fit.tongue,1)).union(box(fit.hinge,1))
                    for point in [CGPoint(x:fit.keeper,y:0),fit.bend,fit.tip] {
                        ink = ink.union(box(point,fit.tailWidth/2+0.35))
                    }
                    expect(canvas.contains(ink), "whole fastening within padded canvas")
                    if !side && step == 100 {
                        expect(!tile.contains(ink), "fixture catches original clipping")
                    }
                }
            }
        }
    }
}
