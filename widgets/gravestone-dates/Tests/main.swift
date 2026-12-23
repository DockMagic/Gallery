import Foundation
let r=Entry(day:"23",month:"11",year:"1898",years:"64",months:"2",days:"5",name:"A, B",source:"Row \"4\"")
expectEqual(r.result,"18 Sep 1834")
expectEqual(r.birth?.weekday,"Thursday")
expectEqual(Day(2024,2,29)?.back(1,1,0),Day(2023,1,28))
expectEqual(Day(1900,3,31)?.back(0,1,0),Day(1900,2,28))
expectEqual(Day(2000,3,1)?.back(0,0,1),Day(2000,2,29))
expectEqual(Day(2001,1,1)?.back(0,0,1),Day(2000,12,31))
expect(Day(1900,2,29)==nil,"invalid leap day")
expect(Day(1,1,1)?.back(0,0,1)==nil,"no year zero")
expectEqual(Day.from(3652059),Day(9999,12,31))
expect(Day(2020,2,2)?.back(Int.max,0,0)==nil,"huge")
expect(Entry.number(String(repeating:"9",count:1000))==nil,"overflow")
expect(Entry.number("-1")==nil,"negative")
expect(Entry.number("3.5")==nil,"fraction")
expect(!Entry().valid,"empty")
var t=r
t.days="32"
expect(!t.valid,"days")
t.days=""
t.months="12"
expect(!t.valid,"months")
t.months=""
expectEqual(t.result,"23 Nov 1834")
t.census=true
expectEqual(t.result,"1833 or 1834")
let b=Book(draft:t,latest:r,rows:[r,t])
expect(b.csv.contains("\"A, B\",\"Row \"\"4\"\"\""),"CSV quotes")
expectEqual(Book.quote("=1"),"\"'=1\"")
expectEqual(Book().csv.components(separatedBy:"\r\n").count,2)
do {
    let saved=try b.encoded()
    let restored=try Book.read(saved)
    expectEqual(restored,b)
    let old=try Book.read(JSONEncoder().encode([r]))
    expectEqual(old.latest,r)
} catch { expect(false,"round trip") }
expect((try? Book.read(Data("broken".utf8)))==nil,"corrupt")
expectEqual(r.steps?.years.label,"23 Nov 1834")
expectEqual(r.steps?.months.label,"23 Sep 1834")
expectEqual(r.steps?.days.label,r.result)
let leap=Entry(day:"29",month:"2",year:"2024",years:"1",months:"1",days:"30")
expectEqual(leap.steps?.years.label,"28 Feb 2023")
expectEqual(leap.steps?.months.label,"28 Jan 2023")
expectEqual(leap.result,"29 Dec 2022")
