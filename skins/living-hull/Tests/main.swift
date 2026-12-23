import SwiftUI
import DockMagicKit

let rest = Aperture(0,0)
let preview = Aperture(0.60,0)
let hover = Aperture(1,0)
let press = Aperture(1,1)
expect(abs(hover.travel(23)-9) < 0.001, "9 point iris travel")
expect(abs(hover.travel(23)-press.travel(23)-3.78) < 0.001, "press recoils by 3.78 points")
expect(preview.travel(23)>6 && preview.spread>0.5 && preview.spread<0.75, "preview is in motion")
expect(rest.spread == 0 && hover.spread == 1 && press.swell < hover.swell, "veins complete and pressure compresses")
for half: CGFloat in [12,20,22.5,23,26,39,62,87,112.5,130] {
    var previous: CGFloat = 0
    for step in 0...30 {
        let phase = CGFloat(step)/30
        let a = Aperture(phase,0)
        let sweep = a.travel(half)
        expect(sweep >= previous && sweep < half*0.42,"bounded opening")
        expect((0...1).contains(a.spread) && (0...1).contains(a.lift),"bounded progress")
        previous = sweep
    }
}
for edge: DockEdge in [.bottom,.left,.right] {
    let vertical = edge != .bottom
    let gap: CGFloat = vertical ? 4 : 6
    var tiles: [CGRect] = []
    var base: CGFloat = vertical ? 18 : 8
    for extent: CGFloat in (vertical ? [72,50,38,78,60,50] : [124,172,40,172,221,45]) {
        let r = vertical ? CGRect(x:2,y:base,width:52,height:extent) : CGRect(x:base,y:4,width:extent,height:40)
        tiles.append(r)
        base += extent + gap
    }
    let size = vertical ? CGSize(width:56,height:base+32) : CGSize(width:base+54,height:48)
    let plan = HullLayout(SkinContext(size:size,edge:edge,tiles:tiles))
    expect(plan.cells.count == 6, "one membrane per frame")
    expect(plan.throat(2) >= (vertical ? 14.5 : 15)+8,"gauge clearance")
    for (i, rect) in plan.cells.enumerated() {
        expect(rect.contains(tiles[i]),"tile remains in chamber")
        expect(plan.contour.contains(CGPoint(x:rect.midX,y:rect.midY)), "chamber inside shell")
        if i > 0 { expect(!rect.intersects(plan.cells[i-1]),"seams meet without overlap") }
    }
    let bounds = plan.contour.boundingRect
    expect(CGRect(origin:.zero,size:size).contains(bounds),"scallops inside canvas")
    for count in [0,1,4,16] {
        let run = CGFloat(56 * count + 54)
        let size = vertical ? CGSize(width:56,height:run) : CGSize(width:run,height:48)
        let tiles = (0..<count).map { i in
            let a = CGFloat(56*i)
            return vertical ? CGRect(x:2,y:a+18,width:52,height:52) : CGRect(x:a+8,y:4,width:50,height:40)
        }
        let layout = HullLayout(SkinContext(size:size,edge:edge,tiles:tiles))
        expect(layout.cells.count == count && CGRect(origin:.zero,size:size).contains(layout.contour.boundingRect),"short and long")
    }
}
func luma(_ rgb:Int) -> Double {
    func channel(_ i:Int) -> Double {
        let a = Double(i & 255) / 255
        return a <= 0.04045 ? a/12.92 : pow((a+0.055)/1.055,2.4)
    }
    return 0.2126*channel(rgb>>16) + 0.7152*channel(rgb>>8) + 0.0722*channel(rgb)
}
for ink in [0xfff3d9,0xdecfbd] {
    for base in [0x112d39,0x156068,0x125059] {
        expect((luma(ink)+0.05)/(luma(base)+0.05) >= 4.5, "ivory and cream against face")
    }
}

expect(abs(hover.angle * 180 / .pi + 42) < 0.001, "42 degree swing")
expect(press.angle > hover.angle && preview.angle < rest.angle, "open and press directions")
for length: CGFloat in [20,23,28,32,88,112] {
    var prior = length
    for frame in 0...24 {
        let p = Aperture(CGFloat(frame)/24,0).swing(length:length,inset:4.5,scale:1)
        expect(p.x <= prior && p.x > 0 && p.y > 1 && p.y <= 4.5, "tip stays in frame and retreats")
        prior = p.x
    }
    expect(abs(length-prior-hover.travel(length))<0.001, "total travel includes rotation")
}

func orient(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGFloat {
    (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x)
}
func crosses(_ a: [CGPoint], _ b: [CGPoint]) -> Bool {
    for (p,q) in zip(a,a.dropFirst()) {
        for (r,s) in zip(b,b.dropFirst()) {
            if orient(p,q,r)*orient(p,q,s) < -0.000001 && orient(r,s,p)*orient(r,s,q) < -0.000001 {
                return true
            }
        }
    }
    return false
}
let sizes: [(CGFloat,CGFloat,Bool,Bool)] = [(23,24,false,true),(89,24,false,false),(112,24,false,false),(40,20,false,false),(28,27,true,false),(28,21,true,true),(28,39,true,false)]
for (w,h,side,compact) in sizes {
    for variant in 0...10 {
        for m in [preview,hover,press] {
            let veins = Vein.network(w:w,h:h,scale:min(w,h)/23,wide:!side && w>1.45*h,side:side,compact:compact,variation:CGFloat(variant)/10,motion:m)
            var paths: [[CGPoint]] = []
            for v in veins {
                for daughter in [false,true] {
                    let start: CGFloat = daughter ? v.fork : 0
                    let points = (0...16).map { v.position(start+(1-start)*CGFloat($0)/16,daughter:daughter) }
                    paths.append(points)
                }
            }
            let inside = paths.joined().allSatisfy { p in p.x > 0.9 && p.y > 0.9 && p.x < w && p.y < h }
            expect(inside, "roots and tips inside quadrant")
            // Same-tree forks share their initial point analytically.
            var overlap = false
            for i in paths.indices {
                for j in 0..<i where i/2 != j/2 {
                    if crosses(paths[i],paths[j]) { overlap = true }
                }
            }
            expect(!overlap, "veins on separate ribs never intersect")
            expect(veins.allSatisfy { v in
                (1...32).allSatisfy { i in
                    let t = v.fork + (1-v.fork)*CGFloat(i)/32
                    let a = v.position(t,daughter:false), b = v.position(t,daughter:true)
                    return v.vertical ? b.x < a.x : (b.x > a.x && b.y < a.y)
                }
            }, "each fork grows outward")
        }
    }
}
