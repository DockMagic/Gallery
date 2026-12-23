import Foundation

let utc = Day.calendar.timeZone
let jan = Day.index(Day.calendar.date(from:DateComponents(year:2024,month:1,day:31)) ?? Date(),zone:utc)
expect(Day.label(jan+1) == "Feb 1, 2024","January rollover")
expect(Day.label(jan+29) == "Feb 29, 2024","Leap day")
expect(Day.label(jan+30) == "Mar 1, 2024","Leap day rollover")
expect(Day.index(Date(timeIntervalSince1970:86399),zone:utc) == 0,"Before midnight")
expect(Day.index(Date(timeIntervalSince1970:86400),zone:utc) == 1,"At midnight")
expect(Day.index(Date(timeIntervalSince1970:-1),zone:utc) == -1,"Negative epoch rounds down")
let vi = Locale(identifier:"vi_VN")
expect(amount("1.500",locale:vi) == 1500,"Vietnamese grouping")
expect(amount("2,5",locale:vi) == 2.5,"Decimal comma")
expect(amount("2.5",locale:Locale(identifier:"en_US")) == 2.5,"Decimal point")
expect(amount("-2") == nil && amount("nan") == nil && amount("1e99") == nil,"Invalid input")
expect(amount(String(repeating:"9",count:400)) == nil,"Huge number")
expect(amount("2.2.2") == nil && amount("") == nil,"Malformed input")
expect(Pantry.validLead("-1") == nil && Pantry.validLead("3651") == nil,"Delivery bounds")
expect(Pantry.validLead("0") == 0 && Pantry.validLead("3650") == 3650,"Delivery endpoints")
var bag = Sack(opened:jan,kg:"12",price:"54",pets:[Pet(name:"A",grams:"200"),Pet(name:"B",grams:"300")])
expect(bag.problem(jan) == nil,"Two valid animals")
expect(bag.planned == 500,"Total grams")
expect(bag.cost == 4.5,"54 divided by 12")
let base = bag.forecast(jan+4,lead:3)
expect(base.grams == 10000 && base.days == 20,"Four 500 g portions from 12 kg")
expect(Day.label(base.order) == "Feb 21, 2024","24 days of food less three shipping days")
expect(bag.forecast(jan+30,lead:3).grams == 0,"Empty cannot go negative")
bag.readings = [Reading(day:jan+5,kg:"9")]
let actual = bag.forecast(jan+6,lead:4)
expect(actual.rate == 600 && actual.measured,"3 kg in five days")
expect(actual.grams == 8400 && actual.days == 14,"One day since correction")
expect(actual.order == jan+16,"Measured reorder")
bag.readings?.insert(Reading(day:jan+10,kg:"7"),at:0)
expect(bag.forecast(jan+10,lead:1).rate == 400,"Latest interval, unsorted readings")
expect(bag.forecast(jan+10,lead:1).days == 17,"Half day rounded down")
expect(bag.forecast(jan+27,lead:1).caption == "<1 day","Partial day label")
var pantry = Pantry()
pantry.commit(bag)
pantry.draft = Sack(kg:"unfinished")
do {
    let saved = try pantry.encode()
    let restored = try Pantry.restore(saved)
    expect(restored.current?.id == bag.id && restored.current?.pets.count == 2,"Round trip animals and identity")
    expect(restored.current?.readings?.count == 2 && restored.draft?.kg == "unfinished","Round trip measurements and draft")
    let legacy = String(decoding:try JSONEncoder().encode(bag),as:UTF8.self)
    let migrated = try Pantry.restore(legacy)
    expect(migrated.current?.cost == 4.5,"Single bag migration")
    pantry.commit(Sack(opened:jan+12,kg:"9",pets:[Pet(grams:"150")]))
    expect(pantry.past.count == 1 && pantry.past.first?.cost == 4.5,"Replacing a bag keeps prices")
    bag.price = "60"
    pantry.commit(bag)
    expect(pantry.past.first?.cost == 5 && pantry.current?.kg == "9","Editing history preserves current bag")
} catch { expect(false,"Storage round trip") }
expect((try? Pantry.restore("{bad")) == nil,"Corrupt storage rejected")
bag.readings = [Reading(day:jan,kg:"8")]
expect(bag.forecast(jan,lead:0).rate == 500,"Same day uses planned rate")
bag.readings = [Reading(day:jan,kg:"13")]
expect(bag.problem(jan) != nil,"Above capacity")
bag.readings = [Reading(day:jan,kg:"0")]
expect(bag.forecast(jan,lead:1).caption == "Empty","Zero reading")
bag.readings?.append(Reading(day:jan,kg:"2"))
expect(bag.problem(jan) != nil,"Duplicate day")
bag.readings = []
expect(bag.problem(jan-1) != nil,"Future opening")
bag.pets = []
expect(bag.problem(jan) != nil && bag.forecast(jan,lead:1).days == 0,"Empty list safe")
let small = Sack(opened:jan,kg:"1",price:"19.99",pets:[Pet(grams:"250")])
expect(small.problem(jan) == nil,"Two decimal price")
expect(small.forecast(jan+3,lead:1).caption == "1 day","Singular caption")
expect(small.forecast(jan+3,lead:1).level == 0.25,"Quarter bag window")
expect(small.forecast(jan+4,lead:1).level == 0,"Window empty on depletion")
expect(small.forecast(jan+6,lead:1).order == jan+3,"Missed order date stays fixed")
var large = Sack(opened:jan,kg:"1000000",pets:[Pet(grams:"1")])
expect(large.forecast(jan,lead:0).days == 1000000000,"Long estimates keep exact days")
large.kg = "1000001"
expect(large.problem(jan) != nil,"Reject over the bag weight limit")
let newBook = Pantry()
expect(newBook.current == nil && newBook.past.isEmpty,"No example bags in live storage")
expect(base.urgency(on:jan+17) == .normal,"Four days before reorder stays green")
expect(base.urgency(on:jan+18) == .soon,"Amber begins three days before reorder")
expect(base.urgency(on:jan+20) == .soon,"Amber on the eve of reorder")
expect(base.urgency(on:jan+21) == .due,"Rust on the reorder date")
expect(base.urgency(on:jan+24) == .due,"An empty overdue bag still needs ordering")
expect(small.forecast(jan+4,lead:0).urgency(on:jan+4) == .due,"No full day of supply means order now")
expect(small.forecast(jan,lead:5).urgency(on:jan) == .due,"Delivery longer than remaining supply warns immediately")

let morning = Day.morning(jan) ?? Day.date(jan)
expect(Pantry().reminderPlan(today:jan,now:morning) == .idle("Off"),"Fresh launch needs no notification calls")
var restart = Pantry(current:small)
let receipt = "\(small.id)-\(jan+1)"
let nextMorning = Day.morning(jan+1) ?? Day.date(jan+1)
expect(restart.reminderPlan(today:jan,now:morning) == .schedule(receipt,nextMorning),"A new bag schedules once")
restart.sent = receipt
do {
    let raw = try restart.encode()
    for n in 1...3 {
        let reopened = try Pantry.restore(raw)
        expect(reopened.reminderPlan(today:jan,now:morning) == .idle("Scheduled · 9 AM"),"Restart \(n) preserves scheduled notification")
    }
} catch { expect(false,"Read back scheduled bag") }
expect(restart.reminderPlan(today:jan+1,now:nextMorning) == .idle("Reminder sent"),"Do not send twice on the due date")
restart.remind = false
expect(restart.reminderPlan(today:jan,now:morning) == .cancel("Off"),"Disable cancels the existing reminder")
restart.sent = nil
expect(restart.reminderPlan(today:jan,now:morning) == .idle("Off"),"Disabled launch does not cancel again")
restart.remind = true
expect(restart.reminderPlan(today:jan+1,now:nextMorning) == .notify(receipt),"An unscheduled overdue reminder still fires")
restart.current = Sack(opened:jan,kg:"20",pets:[Pet(grams:"500")])
expect(restart.reminderPlan(today:jan,now:morning) == .idle("Waiting for 30-day window"),"Distant order does no notification work")
restart.sent = receipt
restart.current = nil
expect(restart.reminderPlan(today:jan,now:morning) == .cancel("Off"),"Finishing the bag cancels the outstanding reminder")

@MainActor func checkStartup() async {
    var disk:String?
    var reads = 0
    var writes = 0
    var notifications = 0
    let services = Store.Services(read:{ reads += 1; return disk },
        write:{ writes += 1; disk = $0 },
        cancel:{ notifications += 1 }, notify:{ _ in notifications += 1 },
        schedule:{ _,_ in notifications += 1 })
    let model = Store(services:services)
    await model.load()
    await model.pending?.value
    await model.load()
    expect(model.state.isEmpty && reads == 1,"Tile and popup share one startup read")
    expect(writes == 0 && notifications == 0,"Empty startup has no side effects")
    model.book.commit(Sack(opened:Day.today,kg:"10",pets:[Pet(grams:"500")]))
    model.save(true)
    await model.pending?.value
    expect(writes == 2 && notifications == 1,"Commit saves bag then one notification receipt")
    for _ in 1...3 {
        let next = Store(services:services)
        await next.load()
        await next.pending?.value
        expect(next.state.isEmpty && next.book.current?.weight == 10,"Live startup restores saved weight")
    }
    expect(writes == 2 && notifications == 1,"Three restarts perform no extra writes or notifications")
    disk = "{broken"
    let invalid = Store(services:services)
    await invalid.load()
    await invalid.pending?.value
    expect(invalid.state == "Retry" && disk == "{broken","Unreadable storage stays untouched")
}
await checkStartup()
