import Foundation
let cal = WaterLog.calendar
let d = cal.date(from:DateComponents(year:2028,month:3,day:1,hour:0))!
let before = d.addingTimeInterval(-1)
expectEqual(WaterLog.key(before),"2028-02-29")
expectEqual(WaterLog.week(d).map(WaterLog.key).first,"2028-02-24")
var a = WaterLog()
expectEqual(try! WaterLog.parse(nil),a)
a.record(before)
expectEqual(a.total(d),0)
a.record(d,undo:true)
a.record(d)
expectEqual(a.percent(d),12)
a.glass = 500
a.record(d)
a.glass = 1000
a.record(d,undo:true)
expectEqual(a.total(d),250)
a.record(d)
a.record(d)
expectEqual(a.percent(d),100)
expectEqual(a.total(d),2250)
expect(a.hours.isEmpty,"off")
a.reminders = true
expectEqual(a.hours,Set([9,12,15,18,21]))
a.start = 0
a.end = 23
expectEqual(a.hours.max(),21)
a.start = 23
expectEqual(a.hours,Set([23]))
a.fish = 3
let saved = try! a.encoded()
expectEqual(try! WaterLog.parse(saved),a)
expect((try? WaterLog.parse("broken")) == nil,"reject damaged data")
a.goal = 0
expect((try? WaterLog.parse(a.encoded())) == nil,"invalid goal")
a.goal = 100
for i in 0...12 { a.record(cal.date(byAdding:.day,value:i,to:d)!) }
expectEqual(a.days.count,7)
expectEqual(a.total(d),0)
