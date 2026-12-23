import Foundation

var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0)!
func at(_ minute:Int,_ p:Plan = Plan()) -> Day {
    Day(p,now:Date(timeIntervalSince1970:Double(minute*60)),calendar:cal)
}
expectEqual(at(420).left,960,"wake")
expectEqual(at(420).work,420,"work excludes lunch")
expectEqual(at(720).work,240,"before lunch")
expectEqual(at(780).work,210,"during lunch")
expectEqual(at(780).free,390,"free includes remaining break")
expectEqual(at(1020).work,0,"end work")
expectEqual(at(1379).left,1,"final minute")
expect(at(1380).night,"stop")
expectEqual(at(1380).untilWake,480,"overnight")
expectEqual(at(0).untilWake,420,"midnight")
expectEqual(at(419).untilWake,1,"before wake")
expectEqual(at(900).fraction,0.5,"midday")
expect(at(900,Plan(stop:420)).invalid,"equal endpoints")
expectEqual(at(420,Plan(start:1020)).work,0,"no work")
expectEqual(at(420,Plan(lunch:810)).work,480,"no break")
let shift = Plan(wake:1200,stop:360,start:1320,finish:240,lunch:1410,resume:30,moments:[Moment(name:"End",minute:360),Moment(name:"Tea",minute:60),Moment(name:" ",minute:35)])
expectEqual(at(1200,shift).work,300,"overnight break")
expectEqual(at(0,shift).work,210,"midnight work")
expectEqual(at(0,shift).marks.map{$0.0},["Lunch","Tea"],"filter and sort")
expectEqual(at(359,shift).left,1,"overnight end")
do {
    let saved = try shift.encoded()
    expectEqual(Plan.read(saved),shift,"round trip")
    let invalid = try Plan(wake:1440).encoded()
    expect(Plan.read(invalid) == nil,"invalid minutes")
    let item = Moment(name:"Walk")
    let duplicate = try Plan(moments:[item,item]).encoded()
    expect(Plan.read(duplicate) == nil,"duplicate moment IDs")
} catch {
    expect(false,"Schedule encoding failed: \(error)")
}
expect(Plan.read("bad") == nil,"malformed")
expectEqual(clock(5),"00:05","clock")
expectEqual(duration(65),"1h 5m","duration")
for m in stride(from:0,to:1440,by:13) {
    let d = at(m,shift)
    expect(d.work+d.free == d.left && d.free >= 0 && (0...1).contains(d.fraction),"totals and position")
}
cal.timeZone = TimeZone(identifier:"America/New_York")!
for (month,date,hours) in [(3,8,4),(11,1,6)] {
    let now = cal.date(from:DateComponents(year:2026,month:month,day:date,hour:0))!
    let d = Day(Plan(wake:0,stop:300,start:0,finish:300),now:now,calendar:cal)
    expectEqual(d.left,hours*60,"DST elapsed")
    expectEqual(d.work,d.left,"DST work")
}
