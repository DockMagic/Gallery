import Foundation

for w in [45.0,90,135,180,225] {
    for side in [true,false] {
        let t = CGRect(x:0,y:0,width:side ? 45:w,height:side ? w:45)
        let pitch: CGFloat = side ? 6.15:6
        var last: CGFloat = -1
        for n in 0...Int(w/2+2*pitch) {
            let pt = side ? CGPoint(x:-3,y:t.midY+CGFloat(n)) : CGPoint(x:t.midX+CGFloat(n),y:-3)
            let d = Mesh.delay(pt,t,pitch)
            expect(d >= last,"rings travel outward")
            if n == 0 { expect(d == 0,"immediate centre") }
            last = d
        }
        expect(last > 0,"outer rings delayed")
        let levels = (0...9).map { Mesh.brightness(CGPoint(x:t.maxX+CGFloat($0)*pitch,y:t.midY),t,pitch) }
        expect(levels == levels.sorted(by: >) && levels[6] > 0 && levels[9] == 0,"extended falloff")
        let rings = (0...7).map { Mesh.brightness(CGPoint(x:t.maxX+(CGFloat($0)+0.5)*pitch,y:t.midY),t,pitch) }
        expect(zip(rings,rings.dropFirst()).allSatisfy { $0 > $1 },"each successive ring dims")
        expect(rings[0] == 1 && rings[1] < 0.8 && rings[7] == 0,"separate lit rows")
        for span in [57.0,77,85,110] {
            func rect(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat) -> CGRect {
                side ? CGRect(x:y,y:x,width:b,height:a) : CGRect(x:x,y:y,width:a,height:b)
            }
            let tiles = [rect(12,3,w,span-6),rect(12+w,3,w,span-6)]
            let control = rect(24+w*2,span/2-11,22,22)
            let m = Mesh(size:rect(0,0,2*w+60,span).size,side:side,tiles:tiles,buttons:[control],separator:nil)
            expect(m.pitch == pitch && abs(2*m.radius-3.5)<0.1,"hole diameter and pitch")
            expect(m.holes.allSatisfy { pt in
                !m.plates.contains { $0.insetBy(dx:-m.radius,dy:-m.radius).contains(pt) }
                && hypot(pt.x-control.midX,pt.y-control.midY) > m.radius+m.discs[0].width/2
            },"clear plates and discs")
            let seam = m.holes.filter { pt in
                abs((side ? pt.x:pt.y)-span/2)<12 && abs((side ? pt.y:pt.x)-12-w)<5
            }
            expect(Set(seam.map { side ? $0.y:$0.x }).count >= 2,"two rows at zero gap")
            let rail = m.holes.filter { pt in
                abs((side ? pt.y:pt.x)-12-w/2)<10
            }
            let inner = rail.map { Mesh.brightness($0,m.plates[0],m.pitch) }
            expect(inner.min() == rings[1] && inner.max() == rings[0],"different light levels across rows")
            expect(Set(rail.map { side ? $0.x:$0.y }).count == 4,"two rows on each rail")
        }
    }
}
for text in [0.125,0.29] {
    let ratio = (pow((0.84+0.055)/1.055,2.4)+0.05)/(pow((text+0.055)/1.055,2.4)+0.05)
    expect(ratio>4.5,"graphite on shaded white")
}
