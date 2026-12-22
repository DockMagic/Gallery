import Foundation
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func date(_ day:Int,_ hour:Int,_ minute:Int = 0) -> Date {
    cal.date(from:DateComponents(year:2026,month:3,day:day,hour:hour,minute:minute))!
}
var t = Trip()
let start = date(7,21,30)
expectEqual(t.today(start,cal),0)
expectEqual(t.alertDate(cal),nil)
t.start(start,cal)
expectEqual(t.alertDate(cal),date(7,22))
expectEqual(t.remaining(start.addingTimeInterval(59.9)),30)
expectEqual(t.remaining(start.addingTimeInterval(60)),29)
expectEqual(t.progress(start.addingTimeInterval(900)),0.5)
expectEqual(t.progress(start.addingTimeInterval(-900)),0)
expectEqual(t.progress(date(9,1)),1)
expectEqual(t.remaining(date(7,22)),0)
t.start(date(7,21,45),cal)
expectEqual(t.peaks,0)
t.quiet = true
expectEqual(t.alertDate(cal),date(8,8))
t.until = 2
expectEqual(t.alertDate(cal),date(8,3))
t.until = 8
t.setMinutes(15,at:date(7,22))
expectEqual(t.end,date(7,22))
t.start(date(7,23,50),cal)
expectEqual(t.alertDate(cal),date(8,8))
expectEqual(t.today(date(7,23,55),cal),1)
expectEqual(t.today(date(8,0),cal),0)
expectEqual(t.today(date(8,0),{ var utc = cal; utc.timeZone = TimeZone(secondsFromGMT:0)!; return utc }()),1)
expectEqual(Trip.decode(t.encoded!),t)
expectEqual(Trip.decode("broken"),nil)
t.start(date(8,7,45),cal)
expectEqual(t.today(date(8,8),cal),1)
expectEqual(t.alertDate(cal),date(8,8))
t.from = 8
t.until = 11
expectEqual(t.alertDate(cal),date(8,11))
t.alerts = false
expectEqual(t.alertDate(cal),nil)
t.setMinutes(100,at:date(8,7,50))
expectEqual(t.end,date(8,9,20))
t.setMinutes(0,at:date(8,7,50))
expectEqual(t.minutes,1)
for _ in 0..<Trip.hints.count { t.start(t.end!,cal) }
expectEqual(t.index,2)
t.minutes = -2
expectEqual(Trip.decode(t.encoded!),nil)
t.minutes = 30
t.from = t.until
expectEqual(Trip.decode(t.encoded!),nil)
