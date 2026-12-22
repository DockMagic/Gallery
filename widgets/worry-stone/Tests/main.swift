import Foundation
import DockMagicKit
var trail = Warmth()
trail.rub(.zero, at: 0)
expect(trail.marks.isEmpty,"outside")
trail.rub(CGPoint(x:0,y:0.5),at:1)
trail.rub(CGPoint(x:1,y:0.5),at:2)
expect(trail.marks.count == 30,"fast stroke interpolation")
expect(trail.marks[0].strength(1)==1 && trail.marks[0].strength(4)==0.5 && trail.marks[0].strength(7)==0,"cooling")
trail.rub(CGPoint(x:1,y:0.5),at:3)
expect(trail.marks.count == 30,"still")
trail.rub(.zero,at:4)
trail.rub(CGPoint(x:0.2,y:0.5),at:5)
expect(trail.marks.count == 31,"no bridge")
for i in 0...500 { trail.rub(CGPoint(x:Double(i%2),y:0.5),at:6) }
expect(trail.marks.count == 160,"cap")
trail.previous=nil
trail.rub(CGPoint(x:0.5,y:0.5),at:12)
expect(trail.marks.count == 1,"expiry")
expect(Mineral.read(nil) == .jade && Mineral.read("bad") == .jade,"defaults")
for stone in Mineral.allCases {
    expect(Mineral.read(stone.rawValue) == stone,"roundtrip")
}
@MainActor func checkStorage() async {
    var saved: String? = nil
    let model = SelectionModel(read: {saved}, write: {saved=$0})
    model.choose(.obsidian)
    model.choose(.rose)
    await model.save?.value
    expect(saved == "Rose quartz","ordered writes")
    let next = SelectionModel(read:{saved})
    await next.load()
    expect(next.stone == .rose,"restored")
}
await checkStorage()
