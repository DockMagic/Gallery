import Foundation

var count = 0
func check(_ condition:Bool, _ label:String) {
    expect(condition,label)
    count += 1
}
let en = Locale(identifier:"en_US")
let de = Locale(identifier:"de_DE")
check(Units.km.parse("1.500",locale:de) == 1500,"grouping")
check(Units.km.parse("1,25",locale:de) == 1.25,"decimal")
check(Units.mi.parse("1",locale:en) == 1.609344,"miles")
for bad in ["","NaN","-3","0","1e300","1,2","3..1","100001","0.001",String(repeating:"9",count:500)] {
    check(Units.km.parse(bad,locale:en) == nil,"invalid "+bad)
}
var rack = Rack()
check(rack.selected == nil,"empty")
check(!rack.add("  ",start:0,limit:1,today:0),"blank")
check(!rack.add("Road",start:1,limit:1,today:0),"future")
check(!rack.add("Road",start:0,limit:.infinity,today:0),"huge")
check(rack.add(" Road ",start:0,limit:600,today:0),"add")
var pair = rack.pairs[0]
check(pair.name == "Road" && pair.wear == 0,"clean")
check(!pair.log(1,on:-1,today:30),"before start")
check(!pair.log(1,on:31,today:30),"future run")
check(!pair.log(.nan,on:1,today:30),"bad run")
check(pair.log(100,on:2,today:30),"old")
check(pair.log(30,on:3,today:30),"first included")
check(pair.log(5,on:30,today:30) && pair.log(5,on:30,today:30),"same day")
check(pair.total == 140 && pair.weekly(30) == 10,"rolling window")
check(pair.estimate(30) == "46 weeks left","estimate")
check(pair.weekly(31) == 2.5 && pair.weekly(58) == 0,"midnight")
check(pair.log(500,on:30,today:30) && pair.wear == 1 && pair.estimate(30) == "Retirement due","over limit")
pair.retired = true
check(!pair.log(10,on:30,today:30),"retired")
rack.pairs = [pair]
rack.draft?.name = "Trail"
rack.unit = .mi
do {
    let restored = try Rack.read(rack.encode())
    check(restored.selected == nil && restored.pairs.first?.total == 640 && restored.unit == .mi && restored.draft?.name == "Trail","round trip")
    let legacy = try Rack.read(#"{"pairs":[],"unit":"km"}"#)
    check(legacy.active.isEmpty,"legacy")
} catch { check(false,"round trip error") }
check((try? Rack.read("{")) == nil,"corrupt")
check((try? Rack.read(#"{"version":9,"pairs":[],"unit":"km"}"#)) == nil,"future schema")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York") ?? .current
for (m,d) in [(2,29),(3,10),(12,31)] {
    if let dt = cal.date(from:DateComponents(year:2024,month:m,day:d)), let next = cal.date(byAdding:.day,value:1,to:dt) {
        check(day(next,calendar:cal)-day(dt,calendar:cal) == 1,"calendar boundary")
        check(day(dateOf(day(dt))) == day(dt),"local date")
    }
}

var previous = Pair(name:"Hill",start:1,runs:[2:12,3:14])
expect(previous.recent.map(\.date) == [3,2], "Legacy days in reverse order")
expect(previous.recent.allSatisfy(\.daily), "Legacy totals labelled")
expect(previous.log(4,on:3,today:5), "New run on existing day")
expect(previous.log(7,on:3,today:5), "Another run on same date")
expect(previous.recent.map(\.km) == [7,4,14], "Separate entries and old daily total")
expect(!previous.log(-1,on:3,today:5) && previous.recent.count == 3,"Reject negative without changing log")
expect(previous.log(8,on:1,today:5) && previous.recent.map(\.km) == [8,7,4],"Keep three latest submissions including backdated run")
expect(previous.total == 45 && previous.weekly(5) == 11.25,"History does not double count")
do {
    let saved = try Rack(pairs:[previous]).encode()
    let read = try Rack.read(saved)
    expect(read.selected?.recent.map(\.km) == [8,7,4],"Recent entries survive reopening")
} catch { expect(false,"History round trip") }
