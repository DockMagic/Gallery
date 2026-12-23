import SwiftUI
import Foundation

for side in [true,false] {
    for length in [32.0,40,45,50,60,76,96] {
        for aspect in [1.0,1.2,1.25,2.0,3.0,4.0,5.0] {
            let long = length * aspect
            let size = CGSize(width: side ? length : long, height: side ? long : length)
            let d = Dish(rect: CGRect(origin: .zero, size: size), side: side)
            let loop = Rim(d)
            let center = CGPoint(x: size.width/2,y:size.height/2)
            let band = d.cultureMask.cgPath
            expect(!band.contains(center,using:.evenOdd),"no growth in centre")
            expect(d.inner < length*0.18 && d.end < length*0.18, "clear centre")
            if !side && aspect >= 1.25 { expect(d.end < 3.5, "ends clear") }
            var inBand = true
            var continuous = true
            var previous = loop.point(0)
            for i in 1...512 {
                let t = Double(i)/512
                let p = loop.point(t)
                inBand = inBand && band.contains(p,using:.evenOdd)
                let step = hypot(p.x-previous.x,p.y-previous.y)
                continuous = continuous && abs(step-loop.quarter/128)<0.05
                previous = p
            }
            expect(inBand,"rim clearance \(size)")
            expect(continuous, "arc step \(size)")
            expect(loop.point(0)==loop.point(1), "closed")
            expect(loop.point(0.25).y==loop.point(0.75).y, "symmetry")

            for index in 0..<12 {
                let patches = Patch.group(loop, unit:d.unit, index:index)
                let points = patches.map { $0.location }
                let intervals = zip(points,points.dropFirst()+[1.0]).map { ($1-$0)*4*loop.quarter/d.unit }
                let radii = patches.map { $0.radius }
                expect(Set(patches.map { $0.pigment }) == [0,1,2], "all three pigments")
                expect((intervals.max() ?? 0) > 30 && Set(intervals).count > 2,"irregular gaps")
                expect((radii.min() ?? 0) >= 2 && (radii.max() ?? 0) < 4.5 && Set(radii).count > 2,"varied radii")
                expect(patches.allSatisfy { $0.growth(0)==0 && $0.growth(1)==1 }, "full growth and return")
                expect(patches.allSatisfy {
                    let p = loop.surface($0.location, $0.offset*min(d.unit,1.45))
                    return band.contains(p,using:.evenOdd)
                }, "centres on glass \(size) index \(index)")
                expect(points == Patch.group(loop,unit:d.unit,index:index).map { $0.location }, "no jitter")
            }
        }
    }
}
let up = Growth(from:0,to:1,start:10)
expect(up.value(at:9)==0 && up.value(at:12)==1,"bounds")
let down = Growth(from:1,to:0,start:12)
expect(down.duration>up.duration,"slower decay")
expect(down.value(at:16)==0,"complete")
for i in 0...100 {
    let t = 10+Double(i)*0.0185
    let value = up.value(at:t)
    let reverse = Growth(from:value,to:0,start:t)
    expect(abs(reverse.value(at:t)-value)<0.00001, "reverse without jump")
    let progress = reverse.value(at:t+0.1)
    expect(progress<=value && progress>=0,"shrinks")
    expect(up.value(at:t+0.001)>=value,"grows")
}

func luminance(_ rgb:Int) -> Double {
    let c = [rgb>>16,rgb>>8 & 255,rgb & 255].map { channel -> Double in
        let v = Double(channel)/255
        return v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
}
for text in [0x381c12,0x5c3521] {
    for bg in [0xf7d7ad,0xfff8e8,0xffedcc] {
        let contrast = (luminance(bg)+0.05)/(luminance(text)+0.05)
        expect(contrast>4.5, "contrast")
        print(String(format:"%06X on %06X %.2f",text,bg,contrast))
    }
}
