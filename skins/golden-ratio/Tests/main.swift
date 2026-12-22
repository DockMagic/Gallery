import SwiftUI

for (time, length, opacity) in [(0.0,0.0,1.0),(2,0.5,1),(4,1,1),(6.5,1,0.5),(8,1,0),(15,1,0),(16,0,1)] {
    let phase = Measure.phase(time)
    expectEqual(phase.length,length)
    expectEqual(phase.alpha,opacity)
}
for side in [true,false] {
    let room = side ? CGRect(x:4,y:3,width:24,height:19) : CGRect(x:2,y:4,width:22,height:70)
    let (grid,curl) = Measure.engraving(room,portrait:!side)
    expect(room.insetBy(dx:-0.01,dy:-0.01).contains(grid.boundingRect),"fits margin")
    expect(grid.boundingRect.insetBy(dx:-0.01,dy:-0.01).contains(curl.boundingRect),"spiral stays in grid")
    for length: CGFloat in [36,72,360,1200] {
        let tile = CGRect(x:3,y:6,width:side ? 71 : length,height:side ? length : 65)
        let next = tile.offsetBy(dx:side ? 0 : length+10,dy:side ? length+6 : 0)
        let bounds = CGRect(x:0,y:0,width:next.maxX+3,height:next.maxY+6)
        let arc = Focus(r:tile,side:side,bounds:bounds,obstacles:[tile,next]).quarter
        let frame = arc.boundingRect.insetBy(dx:-0.65,dy:-0.65)
        expect(!arc.isEmpty && bounds.contains(frame),"visible quarter")
        expect(!frame.intersects(tile) && !frame.intersects(next),"clear gap")
    }
}
func luminance(_ rgb:[Double]) -> Double {
    zip(rgb,[0.2126,0.7152,0.0722]).reduce(0) { $0 + $1.1 * pow(($1.0+0.055)/1.055,2.4) }
}
let bright = zip([0.065,0.137,0.223],[0.96,0.83,0.61]).map { 0.8*$0 + 0.2*$1 }
for ink in [[1.0,0.97,0.89],[0.89,0.85,0.77]] {
    let ratio = (luminance(ink)+0.05)/(luminance(bright)+0.05)
    print(ratio)
    expect(ratio > 4.5,"pressed contrast")
}
