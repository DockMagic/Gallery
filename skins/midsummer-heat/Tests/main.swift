import Foundation
func luminance(_ n: Int) -> Double {
    func linear(_ byte: Int) -> Double {
        let x = Double(byte & 255)/255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    return 0.2126*linear(n>>16)+0.7152*linear(n>>8)+0.0722*linear(n)
}
for bg in [Noon.cream, Noon.blue, Noon.deep, 0xc9c196] {
    for fg in [Noon.ink, Noon.label] {
        let ratio = (luminance(bg)+0.05)/(luminance(fg)+0.05)
        print(ratio)
        expect(ratio >= 4.5,"text contrast")
    }
}
expectEqual(Noon.angle(48,0),360)
expectEqual(Noon.angle(72,1),-360)
for width in [32.0, 210, 2000] {
    let r = CGRect(x: 20,y: 5,width: width,height: 42)
    expect(Noon.shadeAtBase(r,height: 400,unit: 55,side: true) == nil,"distant tile")
    expect(Noon.shadeAtBase(r,height: 54,unit: 55,side: true) == r,"near tile")
    for x in stride(from: r.minX, through: r.maxX, by: 1) {
        expectEqual(Noon.strength(x,shade: r),0)
    }
    expectEqual(Noon.strength(8,shade: r),1)
    expectEqual(Noon.strength(14,shade: r),0.5)
}
for i in 0...1200 {
    let t = Double(i)/8
    let y = Noon.wave(24,t)
    expect(abs(y)<=1 && abs(y-Noon.wave(24,t+0.125))<0.17,"bounded smooth wave")
}

for length: CGFloat in [110, 420, 1800] {
    for right in [false,true] {
        let size = CGSize(width: 56,height: length)
        let pin = CGRect(x: 21,y: 2,width: 14,height: 14)
        let tile = CGRect(x: 3,y: 18,width: 50,height: length-46)
        let spot = SunSpot.fit(size: size,side: true,preferRight: right,obstacles: [pin,tile])
        expect(spot != nil,"side sun fits")
        if let box = spot?.bounds {
            expect(box.maxY <= tile.minY-3,"above plate")
            expect(right ? box.minX >= pin.maxX+3 : box.maxX <= pin.minX-3,"clear of pin")
        }
    }
    let size = CGSize(width: length,height: 50)
    for gap: CGFloat in [0,8,14,18,30] {
        let plus = CGRect(x: length-34,y: 4,width: 20,height: 20)
        let divider = CGRect(x: plus.minX-gap-1,y: 10,width: 1,height: 30)
        let tile = CGRect(x: 4,y: 4,width: divider.minX-10,height: 42)
        let spot = SunSpot.fit(size: size,side: false,preferRight: false,obstacles: [tile,divider,plus])
        expect((spot != nil) == (gap >= 17),"hide when crowded")
        if let box = spot?.bounds {
            expect(box.minX >= divider.maxX+5 && box.maxX <= plus.minX-5,"divider and plus clearance")
        }
    }
    let full = CGRect(origin: .zero,size: size)
    expect(SunSpot.fit(size: size,side: false,preferRight: false,obstacles: [full]) == nil,"no sky")
}
