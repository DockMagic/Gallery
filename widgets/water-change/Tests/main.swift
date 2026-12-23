import Foundation
var t=Tank()
expect(t.last==nil && t.due==nil && t.volume==nil, "Empty tank")
t.fields=["Length":"80","Width":"35","Water height":"40","Gravel":"10","Current":"40","Tap":"4"]
expect(t.volume==100.8, "Displacement")
expect(t.remove==25.2, "Litres removed")
expect(t.after==31, "Nitrate mixing")
t.percent=100
expect(t.after==4, "Full exchange")
t.fields["Tap"]="45,5"
expect(t.after==45.5, "Decimal comma")
for s in ["-1","1e999","nan","inf","",String(repeating:"9",count:600),"1.2.3","10001"] {
    t.fields["Tap"]=s
    expect(t.after==nil, "Reject malformed or excessive nitrate")
}
t.fields["Gravel"]="100"
expect(t.volume==nil, "Invalid displacement")
t.fields["Gravel"]="0"
expect(t.volume==112, "Full volume")
t.fields["Length"]="0"
expect(t.volume==nil, "Zero dimension")
let cal=Calendar.current
guard let date=cal.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)),let next=cal.date(from:DateComponents(year:2024,month:3,day:1)) else{fatalError()}
t.log=[Entry(date:date,percent:30,litres:30,nitrate:14)]
t.days=1
expect(t.due==next && t.elapsed(next)==1, "Leap day midnight")
expect(t.dueText(next)=="Due today", "Due today")
expect(t.elapsed(.distantPast)==0, "Future entry")
let back=try Tank.read(t.encoded())
expect(back.last==date && back.log.first?.nitrate==14 && back.fields==t.fields, "Storage round trip")
let old=try Tank.read(String(decoding:JSONEncoder().encode(t.log),as:UTF8.self))
expect(old.last==date && old.days==7, "Legacy history")
expect((try? Tank.read("{broken"))==nil, "Corrupt storage")
t.percent=999
t.days=0
let fixed=try Tank.read(t.encoded())
expect(fixed.percent==100 && fixed.days==1, "Restore bounds")
expect(amount(1.50)=="1.5" && amount(0.001)=="<0.01", "Friendly rounding")
var history=back
history.log.append(Entry(date:next,percent:20,litres:20,nitrate:nil))
expect(history.due != next,"Latest entry advances due date")
history.delete(1)
expect(history.due==next,"Deleting newest restores prior due date")
history.delete(20)
expect(history.log.count==1,"Stale index has no effect")
history.delete(0)
let emptyLog=try Tank.read(history.encoded())
expect(emptyLog.log.isEmpty && emptyLog.due==nil,"Last deletion persists without a reminder date")
let cycle=Cycle(start:date,refill:date.addingTimeInterval(1))
expect(Cycle.depth(0.35,cycle.phase(date))==0,"Starts full")
expect(Cycle.depth(0.35,cycle.phase(date.addingTimeInterval(0.9)))==0.35,"Holds at target")
expect(Cycle.depth(0.35,cycle.phase(date.addingTimeInterval(1.5)))==0.175,"Halfway through refill")
expect(Cycle.depth(0.35,cycle.phase(date.addingTimeInterval(2)))==0,"Refills completely")
expect(Tank.example(false).targetLabel=="35% · 35.3 L","Target label rounds to tenths")
