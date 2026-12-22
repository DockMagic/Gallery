import SwiftUI
for (t,d) in [(0.0,0.0),(3,3),(6,0),(9,-3),(12,0)] {
    expect(abs(PrintInk.drift(t)-d)<0.001,"12 second easing")
}
expect(PrintInk.flight > 0 && PrintInk.flight < 0.3,"short flight")
for length: CGFloat in [60,130,800,2500] {
    for side in [true,false] {
        let size = side ? CGSize(width:50,height:length) : CGSize(width:length,height:50)
        for x in [0,(length-50)/2,length-50] {
            let r = CGRect(x:side ? 0:x,y:side ? x:0,width:50,height:50)
            let offset = PrintInk.travel(r,size:size,side:side)
            expect(abs(offset)==min(x+50,length-x),"nearest end")
            expect(x+offset+50<=0 || x+offset>=length,"retract completely")
        }
    }
}
func linear(_ x:Double)->Double { pow((x+0.055)/1.055,2.4) }
let paper = NSColor(PrintInk.plate).usingColorSpace(.sRGB)!
expect(paper.alphaComponent == 1, "opaque cream")
let lum = 0.2126*linear(paper.redComponent)+0.7152*linear(paper.greenComponent)+0.0722*linear(paper.blueComponent)
expect((lum+0.05)/(linear(0.19)+0.05)>4.5,"secondary contrast")
expect((lum+0.05)/0.05>4.5,"black contrast")
for length: CGFloat in [80, 360, 2400] {
    for side in [true,false] {
        for left in [true,false] {
            let size = side ? CGSize(width:58,height:length) : CGSize(width:length,height:58)
            for x in [0,length-64] {
                let r = side ? CGRect(x:4,y:x,width:50,height:64) : CGRect(x:x,y:4,width:64,height:50)
                let plate = PrintInk.landing(r,side:side,left:left)
                let arrow = PrintInk.pointer(r,size:size,side:side,left:left).boundingRect
                expect(CGRect(origin:.zero,size:size).contains(arrow),"inside bar")
                let gap = side ? (left ? arrow.minX - plate.maxX : plate.minX - arrow.maxX) : arrow.minY - plate.maxY
                // Path bounds can round fractional coordinates to single precision.
                expect(abs(gap) < 0.0001,"tip touches plate")
                expect(side ? arrow.midY == r.midY : arrow.midX == r.midX,"centered")
                expect(side ? arrow.width >= 10 : arrow.height >= 10,"visible depth")
            }
        }
    }
}

for width: CGFloat in [44, 58, 80, 110] {
    let pin = CGRect(x:width*0.39,y:1,width:width*0.22,height:14)
    for d: CGFloat in [-3,0,3] {
        for rail: CGFloat in [0,3] {
            let box = PrintInk.sideWedge(width:width-rail, top:24, pin:pin, drift:d).boundingRect
            expect(box.minX >= pin.maxX && box.maxX <= width-rail, "clear of pin and base")
            expect(box.minY >= 0 && box.maxY < 24, "above tiles")
            expect(box.width > 10 && box.height > 20, "bold wedge")
        }
    }
}
