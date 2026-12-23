import Foundation

for width: CGFloat in [40, 48, 56, 80] {
    for length: CGFloat in [80, 420, 876, 1600] {
        let wood = Bark(length,width)
        expect(wood.contour.contains(CGPoint(x:length/2,y:width/2)), "solid centre")
        expect(wood.scales.count == wood.seams.count, "each scale has a seam")
        for x in stride(from:CGFloat(5),to:length-5,by:10) {
            expect(wood.seams.contains { abs($0.1.x-x)<30 }, "crackle reaches both ends")
        }
    }
}
for multiple in 1...5 {
    let r = CGRect(x:30,y:4,width:45*multiple,height:40)
    expectEqual(Embers.band(at:r.midX,tile:r),0)
    expectEqual(Embers.band(at:r.maxX,tile:r),2)
    expectEqual(Embers.band(at:r.minX,tile:r),2)
}
let levels = (0...2).map { Embers.intensity($0,preview:true) }
expect(levels[0] > levels[1] && levels[1] > levels[2] && levels[2] > 0.4, "visible advancing heat")
expect(Embers.cooling > Embers.rise + 2*Embers.delay, "slow cooling")
print(levels)

for group in 0..<3 {
    let values = (0...32).map { Embers.breath(Double($0)/10, group:group) }
    expect(values.allSatisfy { (0.5...1.0).contains($0) }, "bounded ember brightness")
    expect(values.contains { $0 < 0.51 } && values.contains { $0 > 0.99 }, "visible pulse")
    let period = 2.84 + Double(group)*0.16
    expect(abs(Embers.breath(period,group:group)-values[0]) < 0.00001, "cycle closes")
}
expect(Embers.breath(0,group:1) - Embers.breath(0,group:0) > 0.2, "staggered groups")
for cut in Bark(420,56).cuts {
    let xs = cut.map { $0.x }
    let depth = (xs.max() ?? 0) - (xs.min() ?? 0)
    print("Cut depth",depth)
    expect((4...6).contains(depth), "ragged end")
}
let tile = CGRect(x:0,y:0,width:52,height:52)
expectEqual(Cedar.plankBounds(tile,side:true),tile.insetBy(dx:5,dy:7.4))
