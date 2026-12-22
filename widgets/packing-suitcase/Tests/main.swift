import Foundation
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func when(_ year:Int,_ month:Int,_ day:Int,_ hour:Int = 0) -> Date {
    cal.date(from:DateComponents(year:year,month:month,day:day,hour:hour))!
}
var t = Trip(3)
expect(!t.done,"blank isn't packed")
t.draft = "  \n"
t.add()
expectEqual(t.left,0)
t.draft = "  A & B 🌊  "
t.add()
expectEqual(t.items.first?.name,"A & B 🌊")
expectEqual(t.draft,"")
expectEqual(t.left,1)
t.items[0].packed = true
expect(t.done,"complete")
expectEqual(t.countdown(Date()),"Set date")
expect(t.alarm() == nil,"no date")
t.depart(when(2026,3,9,14),cal)
expectEqual(t.countdown(when(2026,3,7,23),cal),"2 days")
expectEqual(t.countdown(when(2026,3,8,23),cal),"1 day")
expectEqual(t.countdown(when(2026,3,9,21),cal),"Today")
expectEqual(t.countdown(when(2026,3,10),cal),"Past")
expectEqual(t.alarm(cal),when(2026,3,8,19))
t.depart(when(2028,3,1),cal)
expectEqual(t.alarm(cal),when(2028,2,29,19))
t.depart(when(2027,1,1),cal)
expectEqual(t.alarm(cal),when(2026,12,31,19))
t.remind = false
expect(t.alarm(cal) == nil,"off")
t.draft = "unfinished"
let lists = [t,Trip(0),Trip(1),Trip(2)]
let saved = try JSONEncoder().encode(lists)
let restored = try JSONDecoder().decode([Trip].self,from:saved)
expectEqual(restored,lists)
expectEqual(restored.map(\.left),[0,7,9,8])
expect((try? JSONDecoder().decode([Trip].self,from:Data("bad".utf8))) == nil,"reject corrupt state")
