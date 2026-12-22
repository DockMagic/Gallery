import SwiftUI
import AppKit

func luminance(_ color: Color) -> Double {
    let rgb = NSColor(color).usingColorSpace(.sRGB)!
    func linear(_ v:Double) -> Double {
        v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*linear(rgb.redComponent)+0.7152*linear(rgb.greenComponent)+0.0722*linear(rgb.blueComponent)
}
for color in [Snow.ink,Snow.label] {
    let ratio = (luminance(Snow.sky)+0.05)/(luminance(color)+0.05)
    print(ratio)
    expect(ratio >= 4.5,"navy contrast")
}
for size in [CGSize(width:90,height:40),CGSize(width:40,height:90),CGSize(width:3000,height:100),CGSize(width:100,height:3000)] {
    expect((9...115).contains(Snow.count(size)),"bounded particles")
    let rect = CGRect(origin:.zero,size:size)
    expect(Snow.focus(rect).contains(rect),"hover covers full frame")
}
expectEqual(Snow.depth(54,0,0),0,"brushed clear")
expectEqual(Snow.depth(54,0,2),0,"brief hold")
expectEqual(Snow.depth(54,0,9),0.5,"half restored")
expectEqual(Snow.depth(54,0,16),1,"fully restored")
expectEqual(Snow.depth(72,0,20),Snow.depth(0,0,20),"reset")
for i in 0..<1000 {
    let seed = Snow.hash(i)
    expect((0..<1).contains(seed),"seed range")
    let t = Double(i)/8
    let d = Snow.depth(t,seed,100)
    expect((0.53...1).contains(d),"bank bounds")
    expect(abs(d-Snow.depth(t+0.125,seed,100))<0.006,"quiet change")
}

for width in [140.0, 780, 2200] {
    for gap in [12.0, 18, 27, 40] {
        let bar = CGSize(width:width,height:77)
        let button = CGRect(x:width-50,y:40,width:30,height:30)
        let divider = CGRect(x:button.minX-gap-1,y:15,width:1,height:46)
        let m = Snow.mitten(bar,side:false,divider:divider,buttons:[button],last:nil)
        expect(m.x-9.5*m.scale > divider.maxX,"clear of divider")
        expect(m.x+9.5*m.scale < button.minX,"clear of control")
        expect(Snow.plank(bar,side:false) >= 8,"painted front")
    }
}
for width in [40.0, 60, 77, 100] {
    let bar = CGSize(width:width,height:576)
    let add = CGRect(x:width*0.18,y:545,width:width*0.28,height:22)
    let m = Snow.mitten(bar,side:true,divider:nil,buttons:[add],last:nil)
    expect(m.x-6.5*m.scale > 0,"inside side bar")
    expect(m.x+9.5*m.scale < add.minX,"clear of add")
    expect(Snow.plank(bar,side:true) >= 6,"side board")
}
