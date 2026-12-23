import Foundation

var checks = 0
func check(_ condition:Bool,_ message:String) {
    expect(condition,message)
    checks += 1
}
let cal = Calendar.current
func date(_ month:Int,_ day:Int,_ hour:Int,_ minute:Int = 0) throws -> Date {
    guard let result = cal.date(from:DateComponents(year:2024,month:month,day:day,hour:hour,minute:minute)) else { throw CocoaError(.coderInvalidValue) }
    return result
}
let evening = try date(2,29,18)
let midnight = try date(3,1,0)
let morning = try date(3,1,8)
var k = Kitchen()
check(k.start(midnight) == nil && k.feeder == nil,"fresh")
check(!k.add(" \n ",pet:true,now:midnight),"blank")
check(k.add(" Pip  ",pet:true,now:midnight) && k.pets == ["Pip"],"trim")
check(!k.add("pIP",pet:true,now:midnight),"duplicate")
check(clean(String(repeating:"b",count:50000)).count == 14,"length")
check(!k.schedule(Int.max) && !k.schedule(-1),"bounds")
check(k.schedule(1080) && k.schedule(480) && !k.schedule(480),"unique times")
check(k.start(midnight) == evening,"leap day carry")
check(k.start(morning.addingTimeInterval(-1)) == evening,"before boundary")
check(k.start(morning) == morning,"reset")
k.change("Pip",evening,now:midnight)
check(k.log.isEmpty,"no feeder")
check(k.add("Sam",pet:false,now:midnight),"add feeder")
k.reminders = true
check(!k.late(evening.addingTimeInterval(1799)) && k.late(evening.addingTimeInterval(1800)),"grace")
k.change("Pip",evening,now:midnight)
check(!k.late(midnight) && k.serving("Pip",evening).who == "Sam","fed")
k.change("Pip",evening,now:midnight.addingTimeInterval(120))
check(k.log.count == 1 && k.log.first?.at == midnight,"double feed blocked")
k.change("Pip",evening,delta:Int.min,now:midnight)
check(k.log.first?.treats == 0,"floor")
for _ in 0...1000 { k.change("Pip",evening,delta:Int.max,now:midnight) }
check(k.log.first?.treats == 999,"ceiling")
let saved = try k.encoded()
let restored = try Kitchen.decode(saved)
check(restored.log.first?.at == midnight && restored.log.first?.treats == 999 && restored.reminders == true,"round trip")
k.change("Pip",evening,undo:true,now:midnight)
check(k.late(midnight) && k.log.first?.treats == 999,"undo preserves treats")
let old = try Kitchen.decode(#"{"pets":["Pip"],"people":[],"times":[540],"log":[]}"#)
check(old.pets == ["Pip"] && old.reminders == nil,"old schema")
check((try? Kitchen.decode("broken")) == nil,"corrupt")
check((try? Kitchen.decode(#"{"pets":[],"people":[],"times":[999999],"log":[]}"#)) == nil,"invalid saved schedule")
check(k.nextWake(midnight) == morning,"next day")
check(k.nextWake(evening) == evening.addingTimeInterval(1800),"wake for reminder")
check(k.nextWake(evening.addingTimeInterval(1800)) == midnight,"no repeated wake")
check(restored.nextWake(midnight) == morning,"fed overnight")
k.reminders = false
check(k.nextWake(evening) == midnight,"skip disabled reminder")
k.reminders = true
check(k.schedule(1090),"close meals")
check(k.nextWake(evening) == evening.addingTimeInterval(600),"next meal supersedes reminder")
k.times.removeAll { $0 == 1090 }
for t in 1...4 { _ = k.schedule(t) }
check(!k.schedule(6),"meal limit")
check(clock(midnight) == "00:00","midnight format")
var grid = Kitchen(pets:["Pip"],people:["Sam"],times:[480,1080])
grid.beginTracking(evening.addingTimeInterval(60))
check(grid.weekDays(morning).count == 7,"seven local days")
check(grid.history(midnight).count == 3,"overnight meal and today's two meals")
check(grid.state(grid.serving("Pip",evening),at:midnight) == .due,"still due overnight")
check(grid.state(grid.serving("Pip",evening),at:morning) == .missed,"missed at next meal")
check(grid.history(morning).contains { $0.start == evening },"first tracked meal retained")
check(!grid.history(morning).contains { $0.start < evening },"no invented past")
grid.change("Pip",morning,delta:1,now:morning)
check(grid.history(morning).filter { $0.start == morning }.count == 1,"no duplicate treat slot")
check(grid.state(grid.serving("Pip",morning),at:morning) == .due,"treat does not feed")
grid.change("Pip",morning,now:morning)
check(grid.state(grid.serving("Pip",morning),at:morning) == .fed,"fed mark")
grid.archive(morning)
grid.times = [480,1200]
grid.beginTracking(morning)
let revised = try Kitchen.decode(grid.encoded())
check(revised.history(morning).contains { $0.start == evening && revised.state($0,at:morning) == .missed },"preserve old missed meal")
check(revised.history(morning).filter { revised.state($0,at:morning) == .later }.count == 1,"changed future schedule")
check(revised.serving("Pip",morning).treats == 1,"preserve treats")
print("\(checks) checks passed")
