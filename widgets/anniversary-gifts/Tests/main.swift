import Foundation
func day(_ y:Int,_ m:Int,_ d:Int,_ hour:Int = 0) -> Date {
    greg.date(from:DateComponents(year:y,month:m,day:d,hour:hour)) ?? .distantPast
}
let now = day(2026,12,23,23)
let pair = Couple(name:"  A & B ",date:"2002-01-06",gift:"Silver spoon")
expectEqual(pair.next(now)?.days,14)
expectEqual(pair.next(now)?.material,"Silver")
expectEqual(pair.next(day(2027,1,6,23))?.countdown,"Today")
expectEqual(pair.next(day(2027,1,7))?.years,26)
expect(pair.next(day(2027,1,7))?.material == nil,"ordinary year")
expectEqual(samples,[1:"Paper",2:"Cotton",3:"Leather",5:"Wood",10:"Tin",15:"Crystal",20:"China",25:"Silver",30:"Pearl",40:"Ruby",50:"Gold",60:"Diamond"])
let leap = Couple(date:"2020-02-29")
expectEqual(leap.next(day(2025,2,27))?.countdown,"1 day")
expectEqual(leap.next(day(2028,2,28))?.date,day(2028,2,29))
expectEqual(Couple(date:"2026-12-23").next(now)?.years,1)
for bad in ["","2023-02-29","0000-01-01","2026-04-31","2026-12-24","2026-+1-10",String(repeating:"9",count:10000)] {
    expect(Couple(date:bad).next(now) == nil,"reject invalid input")
}
var b = Book(draft:pair)
expect(b.sorted(now).isEmpty,"draft excluded")
do {
    try b.commit(now)
    expectEqual(b.pairs.first?.name,"A & B")
    expectEqual(b.targets(day(2026,12,23)).values.first,day(2026,12,23,9))
    expect(b.targets(now).isEmpty,"no late alert")
    expect(b.targets(day(2026,10,1)).isEmpty,"30 day horizon")
    b.alerts = false
    expect(b.targets(day(2026,12,22)).isEmpty,"cancel alerts")
    b.draft = pair
    b.draft?.gift = "New idea"
    let restored = try Book.read(b.encoded())
    expectEqual(restored,b)
    try b.commit(now)
    expectEqual(b.pairs.count,1)
    expectEqual(b.pairs.first?.gift,"New idea")
    let old = try Book.read(#"[{"id":"12345678-1234-1234-1234-123456789012","name":"A","date":"2011-01-31"}]"#)
    expectEqual(old.pairs.first?.date,"2011-01-31")
    b.pairs += old.pairs
    expectEqual(b.sorted(now).first?.id,pair.id)
} catch { expect(false,"save and restore") }
expect((try? Book.read("{")) == nil,"damaged storage")
b.draft = Couple(name:" ",date:"2000-01-01")
expect((try? b.commit(now)) == nil,"blank name")
b.draft?.name = String(repeating:"a",count:500000)
expect((try? b.encoded()) == nil,"storage limit")
let named = Couple(name:"June & Robin",date:"1986-04-19")
expectEqual(named.next(day(2026,4,7))?.spoken,"June & Robin, anniversary, 12 days, year 40, Ruby")
expectEqual(named.next(day(2027,4,19))?.spoken,"June & Robin, anniversary, Today, year 41")
expectEqual(AnniversaryTheme().name, "Anniversary Theme")
expectEqual(AnniversaryTheme().id,"anniversary-theme")
expectEqual(Couple.dateString(day(2004,2,29,15)),"2004-02-29")
expectEqual(Couple(date:Couple.dateString(now)).wedding(now),day(2026,12,23))
expectEqual(Couple.dateString(day(2026,1,5)),"2026-01-05")
expect(Couple(date:Couple.dateString(day(2026,12,24))).wedding(now) == nil,"future selection rejected")
let reminderKeys = Book(pairs:[pair]).targets(day(2026,12,22)).keys
expectEqual(reminderKeys.count,1)
expect(reminderKeys.first?.hasPrefix("anniversary-theme-") == true,"refresh reminders carrying the previous title")
