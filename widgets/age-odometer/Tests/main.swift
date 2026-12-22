let start = Date(timeIntervalSince1970: 1582934400)
let later = Date(timeIntervalSince1970: 1614556800)
let year = Lifetime(start,later)
print(year.days,year.moons,year.km)
expectEqual(year.days == 366 && year.moons == 13 && Int(year.trips) == 1, true)
for (day,next) in [(0,1),(9,10),(10,20),(99,100),(100,200),(999,1000),(1000,2000),(12999,13000),(13000,14000)] {
 let age = Lifetime(start,start.addingTimeInterval(Double(day*86400+86399)))
 expectEqual(age.days == day && age.target == next && age.milestone.timeIntervalSince(start) == Double(next*86400), true)
}
let minute = Lifetime(start,start.addingTimeInterval(60))
expectEqual(minute.beats == 72 && minute.breaths == 16 && minute.km == 1787, true)
expectEqual(Lifetime(later,start).seconds == 0, true)
let saved = try Record(birth:start,draft:later).encoded()
let restored = try Record.parse(saved,now:later)
expectEqual(restored.birth == start && restored.draft == later, true)
for bad in [saved, "bad", "{\"birth\":\"oops\"}", "{\"birth\":-99999999999}"] {
 expectEqual((try? Record.parse(bad,now:start)) == nil, true)
}
expectEqual(year.km, 941913783)
expectEqual(Lifetime(start,start).moons, 0)
expectEqual(Lifetime(start,start.addingTimeInterval(29.53059*86400)).moons, 1)
expectEqual(Lifetime(start,start.addingTimeInterval(23*3600)).days, 0)
expectEqual(Lifetime(start,start.addingTimeInterval(86400)).days, 1)
