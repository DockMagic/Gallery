import Foundation
for i in 0..<4 {
    let ticks = (0..<160).map { Double($0)/8 }
    let calm = ticks.map { Fiesta.swing($0,i,false) }
    let hover = ticks.map { Fiesta.swing($0,i,true) }
    expect(calm.allSatisfy { abs($0) <= 4.61 }, "soft breeze")
    expect(calm.min()! < -2 && calm.max()! > 2, "flutter both ways")
    expect(hover.min()! < -14 && hover.max()! > 14, "pronounced swing")
    expect(zip(hover,hover.dropFirst()).allSatisfy { abs($0-$1) < 5.2 }, "smooth steps")
}
expectEqual(Fiesta.paper.count,4)
for width: CGFloat in [10,22,48,76,110,240,1180,2600] {
    for pitch: CGFloat in [16,21,27,35,42] {
        let n = Fiesta.count(width,pitch:pitch)
        expect(n >= 1,"at least one")
        let step = width/CGFloat(n)
        let scale = min(step/30,pitch/28)
        expect((12+16*4.6/57)*scale < step/2,"idle hem fits")
        expect(12*min(scale,step/34)+16*15/57*scale < step/2,"swing fits")
    }
}
