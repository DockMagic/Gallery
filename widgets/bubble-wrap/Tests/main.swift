import Foundation
var s = try Sheet.read(nil)
expectEqual(s.total,0)
let midnight = Calendar.current.startOfDay(for: Date())
expect(s.pop(0,at:midnight.addingTimeInterval(-1)), "first")
expectEqual(s.today(midnight),0)
var shifted = Calendar.current
shifted.timeZone = TimeZone(secondsFromGMT:(Calendar.current.timeZone.secondsFromGMT()+3600)%43200)!
expectEqual(s.today(midnight,calendar:shifted),1)
expect(!s.pop(0,at:midnight), "duplicate")
expect(!s.pop(-1) && !s.pop(81), "bounds")
for i in 1..<81 { expect(s.pop(i,at:midnight),"pop") }
expectEqual(s.daily,80)
expectEqual(s.total,81)
expectEqual(s.holes.count,81)
let saved = try s.encoded()
let restored = try Sheet.read(saved)
expectEqual(restored,s)
let gold = s.gold
s.fresh()
expect(s.gold != gold && s.holes.isEmpty && s.total == 81 && s.daily == 80,"fresh")
s.gold = 81
let invalid = try s.encoded()
expect((try? Sheet.read(invalid)) == nil && (try? Sheet.read("oops")) == nil,"invalid")
let a = CGPoint(x:25,y:25)
expectEqual(crossed(a,a,pitch:50),[0])
expectEqual(crossed(a,CGPoint(x:425,y:425),pitch:50),Array(stride(from:0,through:80,by:10)))
expectEqual(crossed(CGPoint(x:525,y:25),a,pitch:50),Array(0..<9))
expect(crossed(.zero,.zero,pitch:50).isEmpty,"gap")
