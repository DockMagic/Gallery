import Foundation
import SwiftUI

expect(!Paint.alternate(179.99), "steady before three minutes")
expect(Paint.alternate(180), "second position")
expect(!Paint.alternate(360), "return")
expectEqual(Paint.interval, 180)
let yellow = Paint.yellow.resolve(in: EnvironmentValues())
expect(abs(yellow.red - 1) < 0.00001 && yellow.green > 0.8 && yellow.blue == 0, "flat yellow")
let paper = Paint.paper.resolve(in: EnvironmentValues())
expect(paper.blue > 0.9 && paper.red > paper.blue, "warm white")
expect(Paint.red.resolve(in: EnvironmentValues()).red > 0.9, "red")
expect(Paint.blue.resolve(in: EnvironmentValues()).blue > 0.75, "blue")
for side in [true,false] {
    for count in [1, 2, 6, 40] {
        let length = CGFloat(count*90+60)
        let g = Grid(side: side, size: side ? CGSize(width: 80,height: length) : CGSize(width: length,height: 80))
        expectEqual(g.length,length)
        for i in 0..<count {
            let x = CGFloat(i*90+10)
            let t = CGRect(x:x,y:4,width:84,height:72)
            let r = g.swap(t)
            expectEqual(g.swap(r),t)
            for end in [true,false] {
                let m = g.margin(t,end:end)
                expect(m.height == 4 && m.width <= t.width && (m.maxY <= t.minY || m.minY >= t.maxY),"clear margin")
            }
            let line = g.gap(x-6,x)
            expect(line.minX >= x-6 && line.maxX <= x && line.height == 80,"division")
            let bar = Paint.bar(r,pressed:false)
            expect(bar.width == r.width && bar.maxY == r.maxY && bar.height == 7,"lower edge")
            expect(Paint.bar(r,pressed:true).height > bar.height,"press")
        }
    }
}

for w in [0.0, 4, 6, 8.99, 9, 10, 12, 24] {
    for h in [0.0, 4, 6, 8.99, 9, 16, 77] {
        let slot = CGRect(x: 20, y: 10, width: w, height: h)
        let fits = w >= 9 && h >= 9
        expect((Grid.pigment(slot) != nil) == fits, "border clearance")
        for phase in [false, true] {
            let slider = Grid.slider(slot, phase: phase)
            expect((slider != nil) == fits, "skip undersized moving blocks")
            if let slider {
                expect(slot.contains(slider), "motion stays in gap")
                for rect in [slot, slider] {
                    let ink = Grid.pigment(rect)
                    expect((ink?.width ?? 0) >= 5 && (ink?.height ?? 0) >= 5, "minimum visible rectangle")
                }
            }
        }
    }
}
