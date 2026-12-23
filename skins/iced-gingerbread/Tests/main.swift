import SwiftUI

for size: CGFloat in [24,40,56,80] {
    let s = min(1.25,size/40)
    var previous = 0
    for factor in 1...5 {
        let length = size*CGFloat(factor)
        for vertical in [false,true] {
            let tile = CGRect(x:0,y:0,width:vertical ? size : length,height:vertical ? length : size)
            let rim = Border(tile.insetBy(dx:1.35*s,dy:2.05*s),corner:4*s,pitch:11.4*s,amplitude:2.14*s)
            expectEqual(rim.pearls.count,4)
            expectEqual(rim.counts[0],rim.counts[2])
            expectEqual(rim.counts[1],rim.counts[3])
            expect(tile.insetBy(dx:-s,dy:-s).contains(rim.line.boundingRect),"rim stays close to tile")
            let count = rim.counts[vertical ? 1 : 0]
            expect(count > previous,"more scallops on longer tiles")
            if vertical { previous = count }
        }
    }
}
expectEqual(Piping(seconds:-1).progress,0)
expectEqual(Piping(seconds:0.625).progress,0.5)
expectEqual(Piping(seconds:1.25).progress,1)
expect(Piping(seconds:1.25).gloss > 0.99,"fresh until complete")
expect(Piping(seconds:1.7).gloss < 0.51,"sets gradually")
expectEqual(Piping(seconds:2.2).gloss,0)
