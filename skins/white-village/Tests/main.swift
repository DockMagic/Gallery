import SwiftUI

let motion = (0...960).map { Village.sway(Double($0)/8) }
expect(motion.min()! < -0.9 && motion.max()! > 0.9, "flowers sway both ways")
expect(motion.allSatisfy { abs($0) <= 1.08 }, "bounded movement")
expect(zip(motion,motion.dropFirst()).allSatisfy { abs($0-$1) < 0.21 }, "small steps at 8 fps")
for width in [0,4,9,12,16,22,64] {
    for height in [4,10,17,22,48,120] {
        let box = CGRect(x:0,y:0,width:width,height:height)
        for (w,h) in [(16.0,22.0),(9,54),(21,16)] {
            let k = Village.fit(box,w,h)
            expect(k >= 0 && k*w <= box.width+0.001 && k*h <= box.height+0.001,"whole motif")
        }
    }
}
func luminance(_ rgb:Int) -> Double {
    let parts = [16,8,0].map { Double((rgb >> $0)&255)/255 }
    let linear = parts.map { $0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4) }
    return 0.2126*linear[0]+0.7152*linear[1]+0.0722*linear[2]
}
for ink in [0x082450,0x193964] {
    let ratio = (luminance(0xb0c2d6)+0.05)/(luminance(ink)+0.05)
    print(ratio)
    expect(ratio > 4.5,"navy contrast on shaded plaster")
}
for t in stride(from:0.0,through:60.0,by:0.125) {
    let shift = Double(Village.sway(t))
    let angle = (24+abs(shift)*9)*Double.pi/180
    let leaf = hypot(2.4*cos(angle),4.6*sin(angle))
    let reach = max(3.6,leaf)+abs(shift)*0.28
    expect(reach <= 4.1 && 4.9+reach <= 9,"flower stays inside cascade")
    expect(6-abs(shift)*0.68 > 4.6 && 44+abs(shift)*0.68+4.6 < 54,"vertical clearance")
}
