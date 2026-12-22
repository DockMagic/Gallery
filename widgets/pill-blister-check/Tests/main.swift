import Foundation
let leap = Calendar.current.date(from:DateComponents(year:2024,month:3,day:1))!
expectEqual(day(shifted(leap,-1)),20240229)
expectEqual(day(shifted(leap,-61)),20231231)
for n in 0..<1440 {expectEqual(minutes(clock(n)) ?? -1,n)}
for s in ["-1:00","24:00","11:60","",":15","3:2","10:05:"] {expect(minutes(s) == nil,"invalid time")}
expectEqual(minutes("7:05") ?? -1,425)
var l = StripLog()
let d = day(leap)
l.draft = "  "
l.add(d)
expect(l.doses.isEmpty,"no blank names")
for i in [9,7,10,12,14] {
    l.draft = " Test "
    l.time = clock(i*60)
    l.add(d)
}
expectEqual(l.rows(d).count,4)
expectEqual(l.rows(20240229).count,0)
expectEqual(l.next(d)!.time,420)
for dose in l.rows(d).reversed(){l.toggle(dose.id,d)}
expect(l.next(d) == nil,"complete")
expectEqual(l.undoTarget(d)!.time,420)
expectEqual(l.rows(20240302).filter{$0.taken.isEmpty}.count,0)
expect(l.undoTarget(20240302) == nil,"midnight")
l.doses[0].alert = true
let encoded = try! JSONEncoder().encode(l)
var copy = try! JSONDecoder().decode(StripLog.self,from:encoded)
expect(copy.doses[0].alert && copy.draft == " Test ","saved settings")
copy.toggle(copy.undoTarget(d)!.id,d)
expectEqual(copy.next(d)!.time,420)
copy.doses[0].end = 20240302
expectEqual(copy.rows(d).count,4)
expectEqual(copy.rows(20240302).count,3)
copy.prune(shifted(leap,38))
expectEqual(copy.doses.count,3)
expect(copy.doses.allSatisfy{$0.taken.isEmpty},"pruned")
