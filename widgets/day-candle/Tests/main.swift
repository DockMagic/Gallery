import Foundation
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
var p = Plan()
func at(_ day:Int,_ hour:Int,_ minute:Int = 0)->Burn {
    Burn(p,cal.date(from:DateComponents(year:2026,month:3,day:day,hour:hour,minute:minute))!,cal)
}
expectEqual(at(6,7).percent,"100%")
expectEqual(at(6,15).percent,"50%")
expectEqual(at(6,22,59).percent,"1%")
expectEqual(at(6,23).percent,"0%")
expect(at(6,23).weekend,"Friday night uses Saturday")
expect(!at(7,8).lit,"Weekend sleeps in")
expect(at(7,9).lit,"Saturday morning")
let noon = at(6,12)
expectEqual(noon.remaining(noon.mark(750)!),"30 min")
expectEqual(noon.remaining(noon.mark(900)!),"3 hr 0 min")
expectEqual(noon.remaining(noon.mark(600)!),"Passed")
expect(noon.mark(1380) == nil,"Outside")
p.weekdays = Hours(wake:960,bed:120)
expect(at(7,1).lit && !at(7,1).weekend,"Friday overnight")
expectEqual(at(6,23).remaining(at(6,23).mark(60)!),"2 hr 0 min")
p.weekend = Hours(wake:0,bed:240)
expectEqual(at(8,0).remaining(at(8,0).end),"3 hr 0 min")
p.weekend.bed = 0
expect(at(8,23).lit,"Equal times cover full day")
p.marks = [Mark(name:"Tea & cake",minute:15)]
let saved = try p.encoded()
let copy = try Plan.read(saved)
expectEqual(copy.weekdays.bed,120)
expectEqual(copy.weekend.wake,0)
expectEqual(copy.marks.first?.name,"Tea & cake")
expectEqual(copy.marks.first?.id,p.marks.first?.id)
let fresh = try Plan.read(nil)
expect(fresh.marks.isEmpty,"No invented entries")
expect((try? Plan.read("bad")) == nil,"Bad JSON")
p.weekend.wake = 1440
expect((try? Plan.read(p.encoded())) == nil,"Bad minute")
