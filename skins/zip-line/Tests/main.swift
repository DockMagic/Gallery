let fixtures: [(Double,Double,Bool)] = [
    (45,45,false), (225,45,false), (65,65,false), (274,65,false),
    (325,65,false), (450,90,false), (62.8,46.8,true), (66,50,true), (66,92,true)
]
for (w,h,side) in fixtures {
    let tile = CGRect(x:0,y:0,width:w,height:h)
    let coil = Coil(rect:tile,vertical:side,number:1)
    let k = coil.scale
    let path = coil.at(coil.length-0.00001)
    expect(hypot(path.point.x-coil.at(0).point.x,path.point.y-coil.at(0).point.y)<0.0001, "coil returns to the start")
    expect(abs(Double(coil.count)*coil.pitch-coil.length)<0.0001,"no broken pitch")
    let middle = coil.head(0.79,0)
    expect(middle > coil.across + coil.arc && middle < coil.finish, "preview shows the turn")
    var previous = coil.start
    var smooth = true
    var inside = true
    var deepest = 0.0
    for i in 0...240 {
        let t = Double(i)/240
        let d = coil.head(t,0)
        if d < previous-0.00001 { smooth = false }
        previous = d
        for force in [0.0,1.0] {
            let s = coil.head(t,force)
            let part = coil.hardware(s,force)
            let room = side ? tile.insetBy(dx:-3,dy:-4) : tile.insetBy(dx:-8,dy:-6)
            for b in [-1.0,1.0] {
                for x in [-5.2,5.8] {
                    let p = part.nose.offset(x*min(k,part.span*1.25),b*4.95*part.width)
                    if !room.contains(p) { inside = false }
                }
                for x in [-18.1,1.5] {
                    let p = part.tab.offset(x*part.span,b*3.95*part.width)
                    if !room.contains(p) { inside = false }
                }
            }
        }
    }
    let stop = coil.head(1,1)
    for j in 0..<(2*coil.count) {
        let s = coil.pitch*Double(j)/2
        let site = coil.at(s)
        let spread = coil.separation(s,stop,1,site.angle)
        if s > stop && spread != 0 { smooth = false }
        if coil.opening(s,coil.head(0,0)) != 0 { smooth = false }
        let extent = coil.breadth(site.angle)*(2.55+spread)+0.37*k
        let p = site.offset(0,-extent)
        let bounds = side ? tile.insetBy(dx:-3,dy:-4) : tile.insetBy(dx:-8,dy:-6)
        if !bounds.contains(p) { inside = false }
        if coil.wide && site.point.x == coil.rect.minX {
            deepest = max(deepest,site.point.x+2.55*coil.breadth(site.angle))
        }
    }
    expect(smooth,"moves forward, opens only behind the pull and closes completely")
    expect(inside,"hardware and teeth fit bar for \(w)x\(h)")
    expect(deepest <= 1.0,"wide tile left inset")
    let gap = coil.separation(coil.across,coil.finish,0,0)*k*2
    expect(gap > 4,"visible opening")
    expect(stop-coil.finish >= 4,"visible press")
    print(Int(w),Int(h),"travel",coil.finish-coil.start,"press",stop-coil.finish,"spread",gap)
}
