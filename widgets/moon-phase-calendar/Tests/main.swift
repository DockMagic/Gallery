import Foundation

var utc = Calendar(identifier:.gregorian)
utc.timeZone = TimeZone(secondsFromGMT:0)!
func at(_ y:Int,_ m:Int,_ d:Int,_ hour:Int = 0,_ minute:Int = 0) -> Date {
    utc.date(from:DateComponents(year:y,month:m,day:d,hour:hour,minute:minute))!
}
// Reference instants from USNO, Universal Time
for (target,reference) in [(0.0,at(2026,12,9,0,52)),(0.5,at(2026,12,24,1,28)),(0.25,at(2026,12,17,5,42)),(0.75,at(2026,12,1,6,8)),(0.5,at(2026,5,31,8,45))] {
    let event = Lunar.next(target,after:reference.addingTimeInterval(-5*86400))
    print(event,event.timeIntervalSince(reference))
    expect(abs(event.timeIntervalSince(reference)) < 240,"event within four minutes")
    let following = Lunar.next(target,after:event.addingTimeInterval(1))
    expect((29...30).contains(following.timeIntervalSince(event)/86400),"next lunation")
}
let today = at(2026,12,22,16)
print(Lunar.phase(today),Lunar.name(Lunar.phase(today)))
expectEqual(Lunar.name(Lunar.phase(today)),"Waxing Gibbous")
expectEqual(Lunar.name(0.999),"New Moon")
expectEqual(Lunar.name(0.85),"Waning Crescent")
expectEqual(Lunar.month(at(2100,2,1),utc).count,28)
let leap = Lunar.month(at(2024,2,2),utc)
expectEqual(leap.count,29)
expectEqual(Lunar.interpolate(0,leap),leap[0])
expectEqual(Lunar.interpolate(31,leap),leap[28])
expectEqual(Lunar.interpolate(1.5,leap),at(2024,2,2))
var local = utc
local.timeZone = TimeZone(identifier:"America/Los_Angeles")!
expectEqual(Lunar.days(at(2026,3,8,8),at(2026,3,9,7),local),1)
expectEqual(Lunar.days(at(2026,12,22),at(2026,12,24,1,28),local),2)
expectEqual(Lunar.days(at(2026,12,23,12),at(2026,12,24,1,28),local),0)
expectEqual(Lunar.days(at(2026,12,31,23),at(2027,1,1),utc),1)
expectEqual(Lunar.label(at(2026,12,15,12),"MMMM yyyy"),"December 2026")

// Calendar cells stay at local noon on both clock changes.
expectEqual(Lunar.month(at(2026,3,15),local)[7],at(2026,3,8,19))
expectEqual(Lunar.month(at(2026,11,15),local)[0],at(2026,11,1,20))
for (index,name) in ["New Moon","Waxing Crescent","First Quarter","Waxing Gibbous",
                     "Full Moon","Waning Gibbous","Last Quarter","Waning Crescent"].enumerated() {
    expectEqual(Lunar.name(Double(index)/8),name)
}
let bounds = CGRect(x:0,y:0,width:100,height:100)
for (phase,left,right) in [(0.0,false,false),(0.25,false,true),(0.5,true,true),(0.75,true,false)] {
    let mask = Light(phase:phase).path(in:bounds)
    expectEqual(mask.contains(CGPoint(x:25,y:50)),left)
    expectEqual(mask.contains(CGPoint(x:75,y:50)),right)
}
