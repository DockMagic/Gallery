var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func date(_ m:Int,_ d:Int,_ h:Int,_ min:Int) -> Date {
 cal.date(from:DateComponents(year:2026,month:m,day:d,hour:h,minute:min))!
}
let plan = Plan()
for raw in ["",",", "1440,15","-1,12","121,61","121,-1","bad,1","0,0,0"] { expect(Plan(raw) == plan, "sleep plan invariant") }
for raw in ["0,0","1439,60","430,18"] { expect(Plan(raw).encoded == raw, "sleep plan invariant") }
let start = date(12,23,21,45)
let beds = plan.options(start,cal:cal)
expect(beds.map{$0.bed} == [start,date(12,23,23,15),date(12,24,0,45)], "sleep plan invariant")
expect(plan.options(start.addingTimeInterval(60),cal:cal)[0].count == 5, "sleep plan invariant")
let wakes = plan.options(date(12,31,23,55),forward:true,cal:cal)
expect(wakes.map{Plan.time($0.wake,cal)} == ["06:10","07:40","09:10"], "sleep plan invariant")
expect(cal.component(.year,from:wakes[0].wake) == 2027, "sleep plan invariant")
for now in [date(3,7,17,0),date(10,31,17,0),date(12,31,23,59)] {
 for p in [plan,Plan("0,0"),Plan("1439,60"),Plan("150,15")] {
 for o in p.options(now,cal:cal) {
 expect(o.bed >= now && o.wake.timeIntervalSince(o.asleep) == Double(o.count*5400), "sleep plan invariant")
 expect(o.asleep.timeIntervalSince(o.bed) == Double(p.delay*60), "sleep plan invariant")
 if p == plan { expect(Plan.time(o.wake,cal) == "07:00", "sleep plan invariant") }
 }
 }
}
print("Time, rollover, DST, parsing and storage format passed")
