import Foundation

let calendar = Clock.cal
func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year:year,month:month,day:day,hour:hour,minute:minute)) ?? Date.distantPast
}
let jan = date(2027,1,1,0,20)
let dec = date(2026,12,31,23,32)
expect(Clock.day(jan,dec) == "Tomorrow","tomorrow across New Year")
expect(Clock.day(dec,jan) == "Yesterday","yesterday stays in last year")
expect(Clock.day(jan,jan) == "Today","today")
expect(Clock.day(date(2028,2,29),date(2028,3,1)) == "Yesterday","leap year month end")
expect(Clock.day(date(2027,5,1),date(2027,4,30)) == "Tomorrow","30 day month")
expect(Clock.day(date(2026,1,1),jan) == "Jan 1 2026","past year stays past")
expect(Clock.time(jan) == "00:20","minute precision")
expect(Clock.countdown(0) == "Leave now","zero minutes")
expect(Clock.countdown(1) == "In 1 min","one minute")
expect(Clock.countdown(-2) == "2 min late","just missed")
expect(Clock.span(1440) == "1 day","one day")
expect(Clock.span(2880) == "2 days","two days")
expect(" 7 \n".whole(1...1440) == 7,"pasted number")
expect("0".whole(1...1440) == nil,"zero duration")
expect("0".whole(0...500) == 0,"zero percent")
expect("-1".whole(0...500) == nil,"negative")
expect("1441".whole(1...1440) == nil,"too long")
expect("501".whole(0...500) == nil,"excess buffer")
expect(String(repeating:"9",count:1000).whole(1...1440) == nil,"overflow")
expect("1.".whole(1...1440) == nil,"unfinished number")
expect(!"  ".goodName,"empty name")
var t = Chain(name:"Office",arrival:jan)
expect(t.total == 0 && !t.finished,"empty chain")
t.legs.append(Leg(name:"Keys",minutes:5,buffer:10,color:0))
expect(t.total == 6,"5 plus half rounds up")
t.legs.append(Leg(name:"Walk",minutes:7,buffer:20,color:1))
expect(t.total == 14,"5.5 plus 8.4 rounds once")
t.legs.append(Leg(name:"Train",minutes:24,buffer:10,color:2))
t.legs.append(Leg(name:"Walk",minutes:6,buffer:25,color:3))
// 5.5 + 8.4 + 26.4 + 7.5 = 47.8 min. 00:20 minus 48 = 23:32.
expect(t.total == 48 && t.leave == dec,"worked overnight departure")
expect(t.due(t.legs[0]) == date(2026,12,31,23,37),"42.3 remaining needs 43 minutes")
expect(t.due(t.legs[3]) == jan,"last leg ends on arrival")
let first = t.legs[0]
t.move(first.id,to:2)
expect(t.legs[2] == first && t.leave == dec,"move preserves value and duration")
t.move(first.id,to:0)
t.legs[0].reached = date(2026,12,31,23,35)
expect(t.pending.count == 3 && t.comparison == "2 min ahead","first check-in")
t.legs[1].reached = date(2026,12,31,23,47)
expect(t.pending.count == 2 && t.comparison == "1 min behind","second check-in")
var b = Book(chains:[t],selected:t.id)
expect(b.alarms.isEmpty,"starting early disarms reminder")
b.active?.legs[0].reached = nil
b.active?.legs[1].reached = nil
expect(b.alarms.first?.date == dec,"leave alert")
b.reminders = false
expect(b.alarms.isEmpty,"explicitly disabled")
b.draft = Draft(kind:.leg,name:" Walk ",minutes:"",percent:"10")
b.commit()
expect(b.draft != nil && b.active?.legs.count == 4,"unfinished draft is preserved")
var file = Archive()
expect((try? file.encode(b)) == nil,"no write before read")
do {
    let initial = try file.open(nil)
    expect(initial.chains.isEmpty,"new storage is empty")
    let raw = try file.encode(b)
    var next = Archive()
    let saved = try next.open(raw)
    expect(saved == b,"save and read back chain, settings and draft")
    var legacy = b
    legacy.version = nil
    legacy.selected = nil
    legacy.reminders = nil
    let older = String(decoding:try JSONEncoder().encode(legacy),as:UTF8.self)
    let restored = try next.open(older)
    expect(restored.active == b.active && restored.version == 2,"earlier format")
    expect((try? next.open("broken")) == nil,"damaged read fails")
    expect((try? next.encode(b)) == nil,"failed read protects storage")
} catch { expect(false,"archive should round trip") }
b.draft?.minutes = " 8 "
b.commit()
expect(b.active?.legs.last?.name == "Walk" && b.active?.legs.last?.minutes == 8,"save draft")
var bad = first
bad.minutes = Int.max
expect(!bad.valid && bad.hundredths == 0,"unsafe saved duration cannot overflow")
t.legs = [first,first]
expect(!t.valid,"duplicate identity rejected")
t.legs = [first]
t.legs[0].reached = jan
expect(t.finished && t.pending.isEmpty && t.comparison == "On time","finish removes final link")

let shortLeg = Leg(name:"Keys",minutes:3,buffer:0,color:0)
let longLeg = Leg(name:"Train",minutes:30,buffer:20,color:1)
let slots = Garland(legs:[shortLeg,longLeg],large:true).layout(CGSize(width:450,height:100),2)
expect(slots.count == 2 && slots[1].w > slots[0].w*1.3,"length reflects time with buffer")
expect(slots[0].x + slots[0].w/2 > slots[1].x - slots[1].w/2,"loops overlap")
let lifted = Garland(legs:[shortLeg,longLeg],large:true,lifted:true).layout(CGSize(width:450,height:100),2)
expect(abs(lifted[0].angle-slots[0].angle) >= 15,"visible hover swing")
var change = Chain(name:"Station",arrival:jan,legs:[first])
change.legs[0].reached = dec
var repeatTrip = Book(chains:[change],selected:change.id)
repeatTrip.draft = Draft(kind:.chain,editing:change.id,name:"Station",arrival:date(2027,1,2))
repeatTrip.commit()
expect(repeatTrip.active?.latest == nil && repeatTrip.active?.legs.count == 1,"new arrival resets progress but keeps legs")
expect(repeatTrip.alarms.first?.date == date(2027,1,2,11,54),"next trip reminder")

// A 30 minute train plus 20% takes 36 minutes. Leave at 08:24 for 09:00.
let oldOffice = Chain(name:"Office",arrival:date(2026,12,31,9),legs:[longLeg])
let officeBook = Book(chains:[oldOffice],selected:oldOffice.id)
let almostOver = Face(phase:.ready,book:officeBook,now:date(2026,12,31,9,59))
expect(almostOver.urgent && !almostOver.over,"missed departure within grace period stays urgent")
let expired = Face(phase:.ready,book:officeBook,now:date(2026,12,31,10))
expect(expired.over && !expired.urgent && expired.status == "Set next time","exactly one hour after arrival is calm")
let nextMorning = date(2027,1,1,7)
let stale = Face(phase:.ready,book:officeBook,now:nextMorning)
expect(stale.over && !stale.urgent && stale.departureDay(short:false) == nil,"yesterday's departure is hidden")
let choices = oldOffice.nextArrivals(after:nextMorning)
expect(choices == [date(2027,1,1,9), date(2027,1,2,9)],"next morning offers today and tomorrow at original hour")
let yearEnd = date(2026,12,31,23,55)
expect(oldOffice.nextArrivals(after:yearEnd) == [date(2027,1,1,9)],"tomorrow crosses New Year")
expect(oldOffice.nextArrivals(after:date(2027,1,1,8,24)) == [date(2027,1,2,9)],"today's leave time must be strictly ahead")
var rerun = officeBook
rerun.active?.legs[0].reached = date(2026,12,31,8,59)
let finishedFace = Face(phase:.ready,book:rerun,now:date(2027,1,2,8))
expect(finishedFace.status == "Set next time" && !finishedFace.urgent,"finished chain has no age or overdue ring")
rerun.repeatActive(at:date(2027,1,1,9),now:yearEnd)
expect(rerun.active?.legs == [longLeg] && rerun.selected == oldOffice.id,"repeat clears check-ins and keeps the saved leg and identity")
expect(rerun.alarms.first?.date == date(2027,1,1,8,24),"next year's reminder uses buffered departure")
let beforeMidnight = Face(phase:.ready,book:rerun,now:yearEnd)
expect(beforeMidnight.departureDay(short:false) == "Tomorrow" && beforeMidnight.departureDay(short:true) == "Fri","full and short day across New Year")
let afterMidnight = Face(phase:.ready,book:rerun,now:nextMorning)
expect(afterMidnight.departureDay(short:false) == nil && afterMidnight.status == "In 1 hr 24 min","departure becomes today's at midnight")
expect(Clock.countdown(47*60) == "In 1 day 23 hr","47 hours includes extra hours")
expect(Clock.countdown(2*1440 + 61) == "In 2 days 1 hr","multi-day countdown includes whole hours")
var todayBook = officeBook
todayBook.reminders = false
todayBook.repeatActive(at:date(2027,1,1,9),now:nextMorning)
expect(todayBook.active?.leave == date(2027,1,1,8,24) && todayBook.alarms.isEmpty,"today shortcut respects disabled alerts")
let night = Chain(name:"Night train",arrival:date(2026,12,30,0,20),legs:[longLeg])
expect(night.nextArrivals(after:yearEnd) == [date(2027,1,2,0,20)],"overnight trip skips an arrival whose departure already passed")
var nightBook = Book(chains:[night],selected:night.id)
nightBook.repeatActive(at:date(2027,1,2,0,20),now:yearEnd)
expect(nightBook.alarms.first?.date == date(2027,1,1,23,44),"alert on the day before arrival")
expect(Face(phase:.ready,book:nightBook,now:yearEnd).departureDay(short:false) == "Tomorrow","day label uses leave date rather than arrival date")
expect(oldOffice.nextArrivals(after:date(2027,1,31,16)) == [date(2027,2,1,9)],"repeat across month end")

let aprilOffice = Chain(name:"Office",arrival:date(2027,4,29,9),legs:[longLeg])
let airport = Chain(name:"Airport",arrival:date(2027,4,29,11),legs:[shortLeg])
var trips = Book(chains:[aprilOffice,airport],selected:aprilOffice.id)
let seven = Face(phase:.ready,book:trips,now:date(2027,4,22,23,59))
expect(seven.departureDay(short:true) == "Apr 29","seven calendar days, even under 168 hours, use a short date")
expect(seven.departureDay(short:false) == "Apr 29","seven days use a full tile date")
let threeWeeks = Face(phase:.ready,book:trips,now:date(2027,4,8,9))
expect(threeWeeks.departureDay(short:true) == "Apr 29","three weeks on a side tile")
expect(threeWeeks.departureDay(short:false) == "Apr 29","three weeks on a wide tile")
let six = Face(phase:.ready,book:trips,now:date(2027,4,23,0,1))
expect(six.departureDay(short:true) == "Thu" && six.departureDay(short:false) == "Thu","within the next six days use weekday")
let weekAtNewYear = Face(phase:.ready,book:rerun,now:date(2026,12,25,19))
expect(weekAtNewYear.departureDay(short:true) == "Jan 1","seven calendar days across New Year")
let morning = date(2027,4,29,7)
let both = AlarmPlan(trips.alarms,now:morning)
let officeID = "leave-" + aprilOffice.id.uuidString
let airportID = "leave-" + airport.id.uuidString
expect(both.ids == [officeID,airportID],"two chain IDs get separate notifications")
let sent = Dictionary(uniqueKeysWithValues:both.wanted.map { ($0.id,$0) })
expect(sent[officeID]?.date == date(2027,4,29,8,24) && sent[airportID]?.date == date(2027,4,29,10,57),"each chain has its own buffered reminder")
trips.selected = airport.id
let browsing = AlarmPlan(trips.alarms,now:morning)
expect(browsing.cancellations(known:both.ids).isEmpty && browsing.additions(scheduled:sent).isEmpty,"browsing tabs makes no notification changes")
trips.active?.legs[0].minutes = 10
let changed = AlarmPlan(trips.alarms,now:morning)
expect(changed.additions(scheduled:sent).map(\.id) == [airportID] && changed.cancellations(known:both.ids).isEmpty,"only Airport is replaced on edit")
trips.active?.legs[0].reached = morning
let started = AlarmPlan(trips.alarms,now:morning)
expect(started.cancellations(known:both.ids) == [airportID] && started.ids == [officeID],"check-in only cancels that trip")
trips.active?.legs[0].reached = nil
expect(AlarmPlan(trips.alarms,now:morning).ids == both.ids,"undo check-in restores its reminder")
trips.reminders = false
expect(Set(AlarmPlan(trips.alarms,now:morning).cancellations(known:both.ids)) == both.ids,"all alerts off cancels every trip")
trips.reminders = true
trips.chains.removeAll { $0.id == aprilOffice.id }
expect(AlarmPlan(trips.alarms,now:morning).cancellations(known:both.ids) == [officeID],"delete cancels just the removed trip")
expect(AlarmPlan(trips.alarms,now:date(2027,4,29,11)).wanted.isEmpty,"past reminders are excluded")
let tooEarly = AlarmPlan(trips.alarms,now:date(2027,3,1))
expect(tooEarly.wanted.isEmpty && tooEarly.waiting == 1 && tooEarly.revisit == airport.leave.addingTimeInterval(-30*86400-7*60),"reminder waits for the scheduling window")
let many = (1...41).map { Alarm(chain:UUID(),date:morning.addingTimeInterval(Double($0*60)),name:"Trip") }
let queue = AlarmPlan(Array(many.reversed()),now:morning)
expect(queue.wanted == Array(many.prefix(40)) && queue.waiting == 1,"earliest forty first")
expect(queue.revisit == many.first?.date,"next slot opens at first departure")
expect(AlarmPlan(many,now:morning.addingTimeInterval(60)).wanted == Array(many.dropFirst()),"next trip enters the queue when a slot opens")
