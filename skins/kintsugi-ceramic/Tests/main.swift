import Foundation
import SwiftUI

func luminance(_ rgb: Int) -> Double {
    func linear(_ n: Int) -> Double {
        let s = Double(n & 255)/255
        return s < 0.04045 ? s/12.92 : pow((s+0.055)/1.055,2.4)
    }
    return 0.2126*linear(rgb >> 16) + 0.7152*linear(rgb >> 8) + 0.0722*linear(rgb)
}

for background in [Porcelain.cream, Porcelain.honey, 0xFFB825, 0xD9CDB7] {
    for ink in [Porcelain.ink, Porcelain.secondary] {
        let ratio = (luminance(background)+0.05)/(luminance(ink)+0.05)
        print(String(format:"%06X on %06X contrast %.2f",ink,background,ratio))
        expect(ratio >= 4.5, "Legible ink on glaze, gold wash and shaded ceramic")
    }
}

let vein = GoldLine(points:[.zero,CGPoint(x:2,y:32),CGPoint(x:0,y:72)],width:3)
var centers = [CGFloat]()
for tick in 0..<80 {
    let t = Double(tick)/8
    let phase = GoldLine.phase(time:t,index:0)
    expect(abs(phase-GoldLine.phase(time:t+10,index:0)) < 0.00001,"Ten second cycle")
    if let (a,b) = vein.light(at:phase) {
        let center = (a.y+b.y)/2
        if let prior = centers.last { expect(center > prior && center-prior < 2,"Slow forward travel") }
        centers.append(center)
    }
}
expect(centers.first! < -21.6 && centers.last! > 72+20, "Reflection travels the full seam")
expect(centers.count < 65, "Rest between glimmers")
expect(GoldLine.phase(time:0,index:1) != GoldLine.phase(time:0,index:0),"Staggered timing")

func checkBar(side: Bool, depth d: CGFloat, count: Int, padding: CGFloat = 0) {
    let gap: CGFloat = side ? 5 : 10
    let m: CGFloat = side ? 3 : 6
    func rect(_ start: CGFloat, _ cross: CGFloat, _ length: CGFloat, _ width: CGFloat) -> CGRect {
        side ? CGRect(x:cross,y:start,width:width,height:length) :
               CGRect(x:start,y:cross,width:length,height:width)
    }
    var controls = [CGRect]()
    if side { controls.append(rect(4,(d-16)/2,16,16)) }
    var u: CGFloat = side ? 24 : 12
    var tiles = [CGRect]()
    for i in 0..<count {
        let length = d * [0.74,1.05,2.4,0.95][i%4]
        tiles.append(rect(u,m,length,d-2*m))
        u += length + gap
    }
    u += padding
    controls.append(rect(u,8,1,d-16))
    let button = min(22,(d-10)/2)
    controls.append(rect(u+10,d/2-button-2,button,button))
    controls.append(rect(u+10,d/2+2,button,button))
    let a = KilnAxis(side:side,size:rect(0,0,u+button+22,d).size)
    let idle = RepairPlan(axis:a,tiles:tiles,controls:controls,active:nil)
    expect(idle.shard == nil, "No hover by default")
    expect(!idle.ends.isEmpty, "Ceramic continues around controls")
    expect(idle.cuts.count == (count == 0 ? 0 : count+1),"Every gap has a seam")
    for line in idle.cuts + idle.forks + idle.ends {
        var clear = true
        let radius = line.width/2
        for (p,q) in zip(line.points, line.points.dropFirst()) {
            for i in 0...100 {
                let t = CGFloat(i)/100
                let pt = CGPoint(x:p.x+t*(q.x-p.x),y:p.y+t*(q.y-p.y))
                if controls.contains(where: { $0.insetBy(dx:-radius,dy:-radius).contains(pt) }) {
                    clear = false
                }
            }
        }
        if !clear { print(side,d,count,line.points) }
        expect(clear,"Gold clear of control frames")
    }
    for i in Set([0,count/2,count-1]) where tiles.indices.contains(i) {
        let plan = RepairPlan(axis:a,tiles:tiles,controls:controls,active:i)
        let tile = tiles[i]
        let shard = plan.shard!
        expect(plan.cuts.map { $0.points } == idle.cuts.map { $0.points },"Seams remain in place")
        expect(plan.cuts.indices.filter { plan.isHot($0) } == [i,i+1],"Both adjacent seams light up")
        expect(shard.boundingRect.contains(tile.insetBy(dx:1,dy:1)), "Broad hover on both axes")
        expect(a.end(shard.boundingRect) <= a.end(tile)+14, "Hover follows tile even with spare space")
        for x in [tile.minX+2,tile.midX,tile.maxX-2] {
            for y in [tile.minY+2,tile.midY,tile.maxY-2] {
                expect(shard.contains(CGPoint(x:x,y:y)),"Shard surrounds tile")
            }
        }
        for r in controls { expect(!shard.boundingRect.intersects(r), "Hover avoids controls") }
    }
}
for side in [false,true] {
    for depth: CGFloat in [40,55,77,104] {
        for n in [0,1,2,6,24] { checkBar(side:side,depth:depth,count:n) }
        checkBar(side:side,depth:depth,count:1,padding:120)
    }
}
