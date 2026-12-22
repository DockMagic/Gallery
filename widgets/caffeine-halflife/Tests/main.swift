import Foundation
let now = Journal.noon
var j = Journal()
expectEqual(j.amount(now),0)
expectEqual(j.low(now),now)
j.add(0,at:now)
j.doses[0] = 140
expectEqual(j.amount(now),96)
expectEqual(j.amount(now.addingTimeInterval(-1)),0)
expectEqual(j.amount(now.addingTimeInterval(18000)),48)
expectEqual(j.amount(now.addingTimeInterval(36000)),24)
j.add(2,at:now.addingTimeInterval(-18000))
expectEqual(j.amount(now),120)
expect(abs(j.amount(j.low(now))-25)<0.0001,"target crossing")
expect(j.forecast(now,adding:1) > j.amount(j.bed(now)),"late shot")
expectEqual(clockText(j.bed(now)),"23:00")
expectEqual(relativeClock(j.bed(j.bed(now)),from:now),"Tomorrow 23:00")
j.bedtime = 0
expectEqual(relativeClock(j.bed(now),from:now),"Tomorrow 00:00")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
let march = cal.date(from:DateComponents(year:2026,month:3,day:8))!
expectEqual(j.bed(march,calendar:cal).timeIntervalSince(march),82800)
j.quick = 3
let raw = String(decoding:try! JSONEncoder().encode(j),as:UTF8.self)
let saved = try! Journal.read(raw)
expectEqual(saved.amount(now),120)
expectEqual(saved.quick,3)
expectEqual(saved.doses[0],140)
expect((try? Journal.read("broken")) == nil,"corrupt state")
j.half = 0
let invalid = String(decoding:try! JSONEncoder().encode(j),as:UTF8.self)
expect((try? Journal.read(invalid)) == nil,"invalid half life")
j = saved
j.cups.removeLast()
expectEqual(j.amount(now),96)
j.add(3,at:now.addingTimeInterval(8*86400))
expectEqual(j.cups.count,1)
