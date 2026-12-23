import Foundation

var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
let now = cal.date(from:DateComponents(year:2026,month:6,day:12,hour:14,minute:32,second:48))!
func parseDay(_ raw:String) -> Date? { LifeTime.parse(raw,now:now,cal:cal) }
for raw in ["", "2001-02-29","1900-02-29","2000-00-01","2026-06-13","2027-01-01","1999-13-01","2000-12-00","2021-04-31","2000-2-29","2020/01/02","1799-12-31","2020-01-02 ","abcd-01-01"] {
    expect(parseDay(raw) == nil,"reject \(raw)")
}
let leap = parseDay("2000-02-29")!
expectEqual(LifeTime(leap,parseDay("2001-02-28")!,cal:cal).days,365)
let zero = LifeTime(leap,leap,cal:cal)
expectEqual(zero.days,0)
expectEqual(zero.target,1000)
expectEqual(zero.seconds,0)
let sampleAge = LifeTime(parseDay("1999-10-01")!,now,cal:cal)
expectEqual(sampleAge.days,9751)
expectEqual(sampleAge.weeks,1393)
expectEqual(sampleAge.target,10000)
expectEqual(sampleAge.remaining,249)
expectEqual(sampleAge.milestone,cal.date(from:DateComponents(year:2027,month:2,day:16))!)
for n in [999,1000,9999,10000,75000] {
    let current = cal.date(byAdding:.day,value:n,to:leap)!
    let age = LifeTime(leap,current,cal:cal)
    expectEqual(age.days,n)
    expectEqual(age.remaining,n%1000 == 0 ? 1000 : 1)
}
let spring = LifeTime(parseDay("2024-03-10")!,parseDay("2024-03-11")!,cal:cal)
expectEqual(spring.days,1)
expectEqual(spring.hours,23)
expectEqual(spring.seconds,82800)
let fall = LifeTime(parseDay("2024-11-03")!,parseDay("2024-11-04")!,cal:cal)
expectEqual(fall.hours,25)
expectEqual(fall.days,1)
expectEqual(LifeTime(parseDay("2026-06-12")!,now,cal:cal).seconds,52368)
expect(LifeTime(parseDay("1800-01-01")!,now,cal:cal).seconds > Int(Int32.max),"64-bit seconds")
let first = try! Record.decode(nil)
expectEqual(first,Record())
for record in [Record(birthday:"2000-02-29"),Record(birthday:"2000-02-29",draft:"1998-"),Record(draft:"20")] {
    let loaded = try! Record.decode(record.encoded())
    expectEqual(loaded,record)
}
expect((try? Record.decode("{")) == nil,"corrupt storage")

// The Dock computes calendar days independently of popup milestone dates.
let beforeMidnight = now.addingTimeInterval(-52369)
expectEqual(LifeTime.dayCount(leap, beforeMidnight, cal:cal) + 1, LifeTime.dayCount(leap, now, cal:cal))
expectEqual(LifeTime.dayCount(now, leap, cal:cal), 0)
let restored = try! Record.decode(Record(birthday:"1999-10-01",draft:"2026-").encoded())
expectEqual(LifeTime.dayCount(parseDay(restored.birthday)!, now, cal:cal), sampleAge.days)
expectEqual(try! Record.decode("{\"birthday\":\"2000-02-29\"}"), Record(birthday:"2000-02-29"))

expectEqual(Wheel.digit(0,row:-1),9)
expectEqual(Wheel.digit(9,row:1),0)
expectEqual(Wheel.phase(at:now.addingTimeInterval(0.375),from:now),0.375)
expectEqual(Wheel.phase(at:now.addingTimeInterval(2),from:now),1)
expectEqual(Wheel.phase(at:now.addingTimeInterval(-1),from:now),0)
for row in -1...1 {
    let end = Wheel.projection(row:row+1,phase:1)
    let start = Wheel.projection(row:row,phase:0)
    expectEqual(end.offset,start.offset)
    expectEqual(end.scale,start.scale)
    expectEqual(Wheel.digit(9,row:row+1),Wheel.digit(0,row:row))
}
let upper = Wheel.projection(row:0,phase:0.5)
let lower = Wheel.projection(row:1,phase:0.5)
expectEqual(upper.offset,-lower.offset)
expect(upper.scale < 1 && upper.scale > Wheel.projection(row:1,phase:0).scale,"foreshorten at edges")
for date in ["2024-03-11","2024-11-04","2025-01-01"] {
    let midnight = parseDay(date)!
    expectEqual(Wheel.dayRoll(at:midnight.addingTimeInterval(-0.5),cal:cal),midnight.addingTimeInterval(-1))
    expect(Wheel.dayRoll(at:midnight,cal:cal) == nil,"rest after midnight")
    expect(Wheel.dayRoll(at:midnight.addingTimeInterval(-2),cal:cal) == nil,"rest before final second")
}
