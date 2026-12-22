import Foundation
for second in 0...36 {
    let t = Double(second)
    expect(abs(Stage.sway(t)) <= 0.85, "gentle sway")
    expect(abs(Stage.sway(t+18)-Stage.sway(t)) < 0.00001, "18 second cycle")
}
expect(Stage.sway(4.5) > 0.8 && Stage.sway(13.5) < -0.8, "moves both ways")
for width in [40.0,58,84,120,320,880,2000] {
    let side = width < 120
    let pitch = width / Double(Stage.count(width,side: side))
    expect(pitch >= 14 && pitch <= 38, "fold spacing")
    let occupied = side ? CGRect(x:width/2-6,y:4,width:12,height:12) : CGRect(x:9,y:5,width:width-24,height:40)
    for x in [side ? 9 : 4.5, width-(side ? 9 : 7)] {
        let r = Stage.tassel(x,width:width,obstacles:[occupied]) ?? .zero
        expect(r.width >= 6 && r.minX >= 1 && r.maxX <= width-1 && !r.intersects(occupied), "whole tassels")
    }
}
func luminance(_ rgb:Int) -> Double {
    func linear(_ n:Int) -> Double {
        let x = Double(n & 255)/255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    return 0.2126*linear(rgb>>16)+0.7152*linear(rgb>>8)+0.0722*linear(rgb)
}
for bg in [0x943667,0x99431d,0x994819,0x9f345b] {
    let contrast = (luminance(0xf9e6cf)+0.05)/(luminance(bg)+0.05)
    print(contrast)
    expect(contrast >= 4.5, "secondary ivory on plum and amber")
}
for h in [32.0,40,52,80,140] {
    let cap = Stage.openingWidth(CGSize(width:240,height:h))
    expect(cap <= 92 && cap <= 1.42*h, "limited curtain span")
    expectEqual(Stage.openingWidth(CGSize(width:900,height:h)),cap)
    expectEqual(Stage.openingWidth(CGSize(width:40,height:h)),40)
}
let pin = CGRect(x:22,y:3,width:14,height:13)
let first = CGRect(x:3,y:18,width:52,height:72)
for x in [9.0,49] {
    let fan = Stage.tassel(x,width:58,obstacles:[pin,first],height:420) ?? .zero
    expect(fan.width >= 12 && fan.height >= 14, "broad fringe on side Dock")
    expect(!fan.intersects(pin) && !fan.intersects(first), "clear of pin and first tile")
}
let buttons = CGRect(x:838,y:4,width:20,height:40)
let tiles = CGRect(x:9,y:5,width:805,height:40)
for x in [4.5,866] {
    let fan = Stage.tassel(x,width:873,obstacles:[buttons,tiles]) ?? .zero
    expect(fan.height == 26 && fan.width >= 8, "long fringe on bottom Dock")
    expect(!fan.intersects(buttons) && !fan.intersects(tiles), "clear of buttons and tiles")
}
