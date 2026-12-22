import SwiftUI

for period in [1.8,3.6,9.0] {
    for i in -80...800 {
        let t = Double(i)/8
        let u = Shore.phase(t,period)
        expect(u >= 0 && u < 1, "ring bounds")
        expect(abs(sin(u * 6.283185307179586)-sin(Shore.phase(t+period,period)*6.283185307179586)) < 0.00001,"repeat")
    }
}
expectEqual(Shore.step(-1),0,"before")
expectEqual(Shore.step(0.325),0.5,"midpoint")
expectEqual(Shore.step(1),1,"rest")
for width in [28.0,50,180,500] {
    let r = CGRect(x:3,y:12,width:width,height:48)
    expectEqual(Shore.frame(r).boundingRect,r,"full hover")
}
func luminance(_ rgb: Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let n = Double(rgb >> shift & 255)/255
        return n <= 0.04045 ? n/12.92 : pow((n+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for fg in [0xfff4d6,0xe4dfbc] {
    for bg in [0x031e20,0x1b453c,0x405947] {
        let ratio = (luminance(fg)+0.05)/(luminance(bg)+0.05)
        print(ratio)
        expect(ratio > 4.5,"cream contrast")
    }
}
