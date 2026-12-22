import Foundation

let clock = RainClock()
_ = clock.tick(0, active: 1)
for i in 1...8 { _ = clock.tick(Double(i)/8, active: 1) }
expect(abs(clock.extra(1) - 0.38) < 0.00001, "38% hover boost")
_ = clock.tick(2, active: nil)
expect(clock.extra(0) == 0 && abs(clock.extra(1)-0.38) < 0.00001, "no phase reset or spill")
expect(clock.tick(500, active: 2) <= 0.096, "pause bounded")
for i in 0..<400 {
    expect((6...11.1).contains(Rain.speed(i)), "drift speed")
    let phase = Rain.cycle(Double(i-200)*7.123, 42)
    expect(phase >= 0 && phase < 42, "phase in period")
    let reach = Rain.reach(48, phase/42)
    expect(reach >= 20 && reach <= 40, "ripple inside tile")
}
expectEqual(Rain.fade(0,48), 0)
expectEqual(Rain.fade(24,48), 0.5)
expectEqual(Rain.fade(48,48), 1)
for count in [1,2,30] {
    let stacked = (0..<count).map { CGRect(x: 3,y: 3+60*$0,width: 48,height: 54) }
    let height = Double(count*60)
    for k in stacked.indices {
        let band = Rain.band(stacked,k,height)
        expectEqual(band, Double(k*60)..<Double((k+1)*60))
    }
    let row = stacked.map { CGRect(x:$0.minY,y:3,width:54,height:48) }
    let lanes = Rain.lanes(CGSize(width:height,height:54),row)
    expect(lanes.allSatisfy { $0 > 0 && $0 < height }, "in bounds")
    for k in 1..<count { expect(lanes.contains(Double(k*60)), "gap stream") }
}
let frames = [CGRect(x: 4, y: 4, width: 40, height: 40),
              CGRect(x: 4, y: 48, width: 40, height: 40)]
expectEqual(Rain.visibility(24,46,frames), 1)
expectEqual(Rain.visibility(2,24,frames), 1)
expectEqual(Rain.visibility(24,24,frames), 0.26)
for step in 0..<60 {
    let d = Double(step)/10
    let value = Rain.visibility(4+d,24,frames)
    expect(value >= Rain.visibility(4+d+0.1,24,frames), "smooth inward fade")
    expect(abs(value - Rain.visibility(24,44-d,frames)) < 0.00001, "same fade on either axis")
}
