import Foundation

let bottom = CGSize(width:1393,height:77)
let side = CGSize(width:77,height:578)
let tiles = [
    CGRect(x:12,y:6,width:196,height:65), CGRect(x:218,y:6,width:276,height:65),
    CGRect(x:504,y:6,width:64,height:65), CGRect(x:856,y:6,width:353,height:65),
    CGRect(x:12,y:6,width:45,height:45), CGRect(x:12,y:6,width:225,height:45),
    CGRect(x:3,y:24,width:71,height:98), CGRect(x:3,y:128,width:71,height:69),
    CGRect(x:3,y:202,width:71,height:53), CGRect(x:3,y:260,width:71,height:107),
    CGRect(x:3,y:371,width:71,height:82), CGRect(x:3,y:458,width:71,height:69),
    CGRect(x:1221,y:6,width:71,height:65)
]
for (i,r) in tiles.enumerated() {
    let vertical = i>=6 && i<12
    let size = vertical ? side : CGSize(width:bottom.width,height:r.height+12)
    let l = Pour.ring(r,side:vertical,index:i%6,size:size)
    let first = l.samples.first?.p ?? .zero, last=l.samples.last?.p ?? .zero
    expect((first-last).length<0.01,"closed outline")
    var maxStep=0.0, dial=1000.0, edge=1000.0, textGap=1000.0
    var prev=first
    for s in l.samples {
        let p=s.p, radius=s.limit
        let d=(p-CGPoint(x:r.midX,y:r.midY)).length-radius-min(r.height,r.width)*0.37
        dial=min(d,dial)
        edge=min(edge,p.x-radius,p.y-radius,size.width-p.x-radius,size.height-p.y-radius)
        maxStep=max(maxStep,(p-prev).length)
        prev=p
        let dx=max(abs(p.x-r.midX)-r.width/2+6.6,0)
        let dy=max(abs(p.y-r.midY)-r.height/2+16,0)
        textGap=min(textGap,hypot(dx,dy)-radius)
    }
    var lastFraction = 0.0
    for k in 1...99 {
        let f=Double(k)*0.01
        expect(abs(l.prefix(f).length-l.length*f)<0.015,"arc length")
        let state = l.state(at:f*l.duration)
        expect(state.fraction>lastFraction && state.fraction<=1,"continuous forward motion")
        expect((l.prefix(state.fraction).samples.last?.time ?? 0)>0,"moving tip retains finish")
        lastFraction = state.fraction
    }
    expect(edge>=0,"room for paint")
    expect(maxStep<3.5,"continuous \(i) step \(maxStep)")
    expect(l.state(at:0).fraction == 0,"empty")
    expect(l.state(at:l.duration).fraction == 1,"one lap")
    expect(l.state(at:l.duration).wet==1,"still wet")
    expect(abs(l.state(at:l.duration+0.4).wet-0.5)<0.001,"drying")
    expect(l.state(at:l.duration+0.8).wet<0.001,"matte")
    if [2,4,8,11,12].contains(i) {expect(dial>=8,"gauge clearance \(i) \(dial)")}
    if [0,1,3,5].contains(i) {expect(textGap>=5,"wide clearance")}
    let radii = l.samples.map { $0.radius }
    expect((radii.min() ?? 1)<0.56,"fine run")
    expect((radii.max() ?? 0)>2,"pool")
    expect(l.samples.contains { ($0.branch?.length ?? 0)>0.1 },"dividing stroke \(i)")
}
for seed in [762,959,935,1132] {
    let arcs=Cloth.sweeps(from:7,to:1381,seed:seed)
    for a in arcs {
        expect(a.start>=7 && a.start+a.span<=1381.001,"sweep fits")
        expect(a.span<=300 && a.span>0,"throw length")
    }
}
for i in 0..<32 {
    for k in [4,2,8,11] {
        let r = tiles[k], vertical = k>=6
        let p = Pour.ring(r,side:vertical,index:i,size:vertical ? side : CGSize(width:600,height:r.height+12))
        let center = CGPoint(x:r.midX,y:r.midY)
        let clear = min(r.width,r.height)*0.37+8
        expect(p.samples.allSatisfy { ($0.p-center).length-$0.limit>=clear }, "round gauge room \(i) tile \(k)")
        expect(p.samples.allSatisfy { $0.radius > 0 && $0.radius <= $0.limit }, "positive stroke")
        var crossings = 0
        for j in p.samples.indices.dropFirst().dropLast() {
            if p.samples.prefix(j).contains(where:{ ($0.p-p.samples[j].p).length < 0.001 }) { crossings += 1 }
        }
        let kinds = Pour.corners(i)
        expect(kinds.contains(1) && kinds.contains(-1) && kinds.contains(0),"both directions and a tail")
        expect(crossings == kinds.filter { $0 != 0 }.count, "seeded curls")
    }
}
