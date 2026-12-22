import Foundation

expectEqual(TeaMotion.lift(-0.1),0)
expectEqual(TeaMotion.lift(0.4),1)
expectEqual(TeaMotion.lift(0.8),0)
expect(abs(TeaMotion.lift(1.025)-0.24)<0.001,"small rebound")
expectEqual(TeaMotion.lift(1.25),0)
expectEqual(TeaMotion.lift(50),0)
for i in 0...300 {
    let t = Double(i)/100
    expect((0...1).contains(TeaMotion.lift(t)), "bounded lift")
    for side in [true,false] {
        for left in [true,false] {
            for scale in [0.65,1.0,1.6] {
                let width = (side ? 56.0 : 650.0)*scale
                let r = CGRect(x:(side ? 3 : 85)*scale,y:(side ? 75 : 5)*scale,width:(side ? 50 : 160)*scale,height:(side ? 50 : 40)*scale)
                let (start,end) = TeaMotion.strawPoints(r,width,side,left,t)
                expect(side ? start.x == (left ? width : 0) : start.y == 0,"starts at edge")
                expect(r.contains(end),"stirs inside hovered tile")
                expect(hypot(end.x-start.x,end.y-start.y)>min(r.width,r.height)*0.8,"long straw")
                if side {
                    let x = start.x+(end.x-start.x)*(r.midY-start.y)/(end.y-start.y)
                    expect(abs(x-r.midX)>r.width*0.34,"clear of clock center")
                }
            }
        }
    }
}
for length in [0.0, 40, 82, 350, 1650, 3200] {
    for diameter in [4.0, 6, 8, 10] {
        let xs = TeaMotion.centers(12,length-18,diameter)
        if length > 45 { expect(!xs.isEmpty,"visible row") }
        for x in xs {
            expect(x-0.62*diameter >= 12 && x+0.62*diameter <= length-18,"ends clear")
        }
        for (a,b) in zip(xs,xs.dropFirst()) {
            expect(b-a > 1.24*diameter,"room for jostling")
        }
    }
}
func luminance(_ rgb: Int) -> Double {
    let c = [16,8,0].map { Double((rgb >> $0)&255)/255 }
    let v = c.map { $0 < 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4) }
    return 0.2126*v[0]+0.7152*v[1]+0.0722*v[2]
}
for ink in [0x30150e,0x502514] {
    for milk in [0xfff4da,0xf9bc76,0xffcc89] {
        expect((luminance(milk)+0.05)/(luminance(ink)+0.05)>4.5,"brown on milk tea")
    }
}
