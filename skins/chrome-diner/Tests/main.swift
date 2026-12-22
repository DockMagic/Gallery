import Foundation

for side in [true,false] {
    for length in [90.0,420,872,2400] {
        for width in [32.0,48,56,96] {
            let size = side ? CGSize(width:width,height:length) : CGSize(width:length,height:width)
            let t = Trim(size,side:side)
            expectEqual(t.rect(0,0,length,width).size,size)
            let check = (length-2*t.cap)/CGFloat(t.count)
            expect(abs(check-t.check)<0.25,"whole square checks")
            expect(t.rail/2 >= 1.5,"two visible ridges")
            expect(t.cap >= t.rail && t.cap <= length/6,"caps fit")
            expect(t.rail*2 + t.check < width*0.30,"mint space")
            expect(t.shine(0)! < -width,"starts off bar")
            expect(abs(t.shine(2.25)!-length/2)<0.001,"crosses middle")
            expect(t.shine(4.4)! > length+t.span,"leaves bar")
            expect(t.shine(4.5)==nil && t.shine(16.99)==nil,"rests")
            expectEqual(t.shine(17),t.shine(0))
        }
    }
}
func luminance(_ rgb:Int) -> Double {
    let channels = [rgb >> 16, (rgb >> 8)&255,rgb&255].map { Double($0)/255 }
    let linear = channels.map { $0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4) }
    return linear[0]*0.2126 + linear[1]*0.7152 + linear[2]*0.0722
}
for surface in [0x80dfc3,0xff8990,0x55bca8] {
    for ink in [0x071e24,0x22383b] {
        let ratio = (luminance(surface)+0.05)/(luminance(ink)+0.05)
        print(ratio)
        expect(ratio >= 4.5,"text contrast")
    }
}
