import Foundation
var stalls = 0, spins = [0,0], slots = Set<Int>()
for x in 10...350 {
    let a = V(Double(x%6)*0.26,-0.3)
    let run = Run(Double(x),a)
    let f = run.frames.last!
    stalls += run.nudges
    expect(f.p.y==344 && f.p.x>=9 && f.p.x<=351 && (1...4).allSatisfy { abs(f.p.x-Double($0*72))>=11.99 },"landing \(x)")
    slots.insert(run.slot)
    for i in 0...1 where abs(f.angles[i]-a[i])>0.01 { spins[i]+=1 }
}
print(stalls,spins,slots)
expect(slots.count==5 && spins.min()!>0,"coverage")
var r = Round()
for i in 1...10 {
    let old = r.cups
    r.land(old.firstIndex(of:50)!)
    expect(zip(old,r.cups).allSatisfy{$0 != $1},"all move")
    expectEqual(r.score,i*50,"points")
}
r.land(0)
expectEqual(r.score,500,"ten only")
let restored = try! Round.parse(r.encoded)
expect(restored.left==0 && restored.best==500 && restored.cups==r.cups,"save")
expect((try? Round.parse("bad"))==nil,"bad JSON")
r.left = -1
expect((try? Round.parse(r.encoded))==nil,"invalid count")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:7*3600)!
r.day = Date(timeIntervalSince1970:61198)
r.rollover(Date(timeIntervalSince1970:61199),calendar:cal)
expectEqual(r.best,500,"same day")
r.rollover(Date(timeIntervalSince1970:61200),calendar:cal)
expectEqual(r.best,0,"local midnight")
for i in 0...1 {
    let x = Run.hubs[i].x
    var tilted = V(0.4,-0.3)
    let initial = Run(x,tilted)
    tilted[i] += .pi/12
    let changed = Run(x,tilted)
    expect(initial.frames.map{$0.p} != changed.frames.map{$0.p},"mill changes path")
}
