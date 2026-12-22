import SwiftUI
for length in [120.0, 380, 1400, 2400] {
    for span in [36.0, 56, 80, 104] {
        for vertical in [false,true] {
            let size = vertical ? CGSize(width:span,height:length) : CGSize(width:length,height:span)
            let bounds = CGRect(origin:.zero,size:size)
            for fraction in [0.0,0.5,1.0] {
                let extent = min(length,span*2)
                let start = fraction*(length-extent)
                let frame = vertical ? CGRect(x:2,y:start,width:span-4,height:extent) : CGRect(x:start,y:2,width:extent,height:span-4)
                let f = flourFrame(frame,size)
                expect(bounds.contains(f),"inside board")
                expect(f.contains(frame),"covers entire tile")
                expect(abs(f.midX-frame.midX)+abs(f.midY-frame.midY)<2.01,"centered")
                for step in 0..<90 {
                    let point = flourPoint(f.size,CGFloat(step)*CGFloat.pi/45,1)
                    expect(CGRect(origin:.zero,size:f.size).contains(point),"ragged edge inside frame")
                }
                expect(flourPoint(f.size,0,1).x > f.width*0.95,"reaches right end")
                expect(flourPoint(f.size,.pi/2,1).y > f.height*0.93,"reaches bottom end")
            }
        }
    }
}
var a = Sift(), b = Sift()
for _ in 0..<10000 {
    let n = a.next()
    expect(n >= 0 && n < 1 && n == b.next(),"stable flour texture")
}
func light(_ n:Int)->Double {
    let c = tone(n).resolve(in:EnvironmentValues())
    return Double(c.linearRed)*0.2126 + Double(c.linearGreen)*0.7152 + Double(c.linearBlue)*0.0722
}
for ink in [0x351906,0x47230e] {
    for backing in [0xffe6bb,0xe5a15b,0xfff8df,0xd58338] {
        let ratio = (light(backing)+0.05)/(light(ink)+0.05)
        print(ink,backing,ratio)
        expect(ratio >= 4.5,"legible")
    }
}
