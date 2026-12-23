import SwiftUI

func check(_ plan: Masonry, _ size: CGSize, _ tiles: [CGRect], _ gauges: [Int], side: Bool) {
    let mask = WindowLight.brickMask(size:size,plates:plan.stones)
    for i in tiles.indices {
        let tile = tiles[i]
        let center = CGPoint(x:tile.midX,y:tile.midY)
        let runs = plan.runs.filter { $0.owners.contains(i) }
        expect(runs.filter { $0.vertical }.count == 2, "two straight piers")
        expect(runs.filter { !$0.vertical }.count >= 2, "head and sill")
        expect(!mask.contains(center, eoFill:true),"no light at tile centre")
        if gauges.contains(i) {
            let radius = min(tile.width,tile.height) * (side ? 0.37 : 0.375)
            var minGap = CGFloat.greatestFiniteMagnitude
            for r in runs {
                let p = r.point(r.start,r.low)
                let q = r.point(r.end,r.high)
                let dx = max(p.x-center.x,center.x-q.x,0)
                let dy = max(p.y-center.y,center.y-q.y,0)
                minGap = min(minGap,hypot(dx,dy)-radius-0.475)
            }
            expect(minGap >= 8,"gauge gap \(minGap) on \(size), tile \(i)")
        }
    }
    var inOrder = true, ready = true, reachesStop = true, movement = true
    for r in plan.runs {
        let first = r.returnFrom == 0 ? r.count/2 : (r.returnFrom < 0 ? 0 : r.count-1)
        let last = r.returnFrom == 1 ? 0 : r.count-1
        let center = r.point((r.start+r.end)/2,(r.low+r.high)/2)
        expect(mask.contains(center,eoFill:true),"window reaches brickwork")
        expect(r.high-r.low > 2.6, "enough brick depth \(r.high-r.low) in \(size)")
        if r.count > 1 {
            movement = movement && r.lift(first,at:0.57) > r.lift(last,at:0.57)
        }
        for i in 0..<r.count {
            for far in [false,true] {
                inOrder = inOrder && r.joint(i+1,far:far)-r.joint(i,far:far) > 3.5
            }
            reachesStop = reachesStop && r.lift(i,at:1) > 0.999
            ready = ready && r.lift(i,at:0) == 0
            for s in 0...20 where i != first {
                let inner = i < first ? i+1 : i-1
                let phase = CGFloat(s)/20
                movement = movement && r.lift(i,at:phase) <= r.lift(inner,at:phase)
            }
        }
    }
    expect(inOrder,"ordered joints")
    expect(ready && reachesStop,"all bricks reach both stops")
    expect(movement,"middle leads on entry and settles last on exit")
    for plate in plan.stones {
        let rect = plate.insetBy(dx:0.1,dy:0.1)
        for x in [rect.minX,rect.midX,rect.maxX] {
            for y in [rect.minY,rect.midY,rect.maxY] {
                expect(!mask.contains(CGPoint(x:x,y:y),eoFill:true),"exclude entire rectangle from window light")
            }
        }
        expect(!plan.blocks.contains(where:{ $0.intersection(rect).width > 0 }),"coping clear of plaques")
    }
    for seam in plan.seams {
        for i in gauges {
            let t = tiles[i]
            expect(abs(seam.midY-t.midY)-seam.height/2-t.height*0.37 >= 7.999,"stone joint clear of gauge")
        }
    }
    if let band = plan.divider {
        expect(plan.runs.allSatisfy { $0.point($0.end,$0.high).y <= band.minY+0.001 },"divider has separate stone band")
    }
}

for w:CGFloat in [45,63,88] {
    let h = w+14
    let size = CGSize(width:w*6+110,height:h)
    let tiles = [CGRect(x:12,y:6,width:w,height:h-12),CGRect(x:w+22,y:6,width:w*5,height:h-12)]
    let wall = Masonry(size:size,tiles:tiles,side:false,left:false)
    check(wall,size,tiles,[0],side:false)
    let heads = wall.runs.filter { !$0.vertical && $0.direction < 0 }
    expect(heads[0].count < heads[1].count,"wide plaque adds soldiers")
}
for left in [true,false] {
    for w:CGFloat in [69,77,96] {
        let h = (w-6)*0.745
        for compact in [false,true] {
            var y:CGFloat = 24
            var tiles:[CGRect] = []
            for l in (compact ? [h,h,h,h] : [w*0.9,h,w*1.4]) {
                tiles.append(CGRect(x:3,y:y,width:w-6,height:l))
                y += l+5
            }
            let size = CGSize(width:w,height:y+46)
            let separator = CGRect(x:12,y:y+1,width:w-24,height:1)
            let wall = Masonry(size:size,tiles:tiles,side:true,left:left,separator:separator)
            check(wall,size,tiles,compact ? [0,1,2,3] : [1],side:true)
            expect(wall.divider?.contains(separator) == true,"stone contains separator")
        }
    }
}
func lum(_ vals:[Double]) -> Double {
    let rgb = vals.map { pow(($0 + 0.055)/1.055,2.4) }
    return rgb[0]*0.2126+rgb[1]*0.7152+rgb[2]*0.0722
}
let limestone = lum([233/255.0,219/255.0,193/255.0])
for ink in [[0.136,0.126,0.125],[0.283,0.261,0.247]] {
    expect((limestone+0.05)/(lum(ink)+0.05) > 4.5,"text contrast")
}
expect(WindowLight.travel(1) == 12,"12 points per second")
expect(WindowLight.travel(36) == 0,"one seamless window repeat")
expect(WindowLight.travel(35.99) > WindowLight.spacing-0.2,"no jump before repeat")
let projection = WindowLight.projection(length:1388)
expect(projection.gradient.stops.filter { $0.location < 1 }.count > 50,"window repeats along long walls")
