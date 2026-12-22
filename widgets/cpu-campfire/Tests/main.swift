import Foundation
expectEqual(Reading(0,-1,0).value,"0%")
expectEqual(Reading(0,99.9,105).value,"100%")
expectEqual(Reading(0,.nan,100).logs,4)
expectEqual(Reading(0,.nan,0).cpu,0)
expectEqual([0.0,24.9,25,50,75,100].map { Reading(0,0,$0).logs }, [1,1,2,3,4,4])
for s in ["", "110","-10","25%","57"] { expectEqual(Monitor.parse(s),80) }
for n in stride(from:5,through:100,by:5) { expectEqual(Monitor.parse(String(n)),n) }
var low = History(), high = History()
let midnight = 1735689600.0
for i in 0...10 {
    let t = midnight - 20 + Double(i*4)
    low.add(Reading(t,0,30))
    high.add(Reading(t,100,60))
}
expect(high.toast > low.toast,"heat speeds toasting")
expectEqual(high.stage,"Charred")
expectEqual(low.stage,"Fresh")
let saved = try JSONEncoder().encode(low.last!)
let restored = try JSONDecoder().decode(Reading.self,from:saved)
expectEqual(restored.time,midnight+20)
expectEqual(restored.memory,30)
let before = low.toast
low.add(Reading(midnight+160,70,40))
expectEqual(low.points.count,12)
expectEqual(low.toast,before)
low.add(Reading(midnight+164,70,40))
expectEqual(low.points.count,12)
low.add(Reading(midnight+400,70,40))
expectEqual(low.points.count,1)
low.add(Reading(midnight,0,0))
expectEqual(low.points.count,1)
