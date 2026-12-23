import Foundation
let now = 20000
var b = Book()
expect(b.ordered(now).isEmpty,"empty")
b.draft = Draft(name:" \n ")
expect(!b.commit(now),"blank")
b.draft = Draft(name:"Maya",rhythm:.weekly,day:Int.max)
expect(!b.commit(now),"future overflow")
b.draft = Draft(name:"  Maya  ",rhythm:.weekly,day:now-7,note:"first")
expect(b.commit(now),"save")
if var p = b.people.first {
    expectEqual(p.name,"Maya")
    expect(!p.due(now),"exactly interval")
    expect(p.due(now+1),"next day")
    var q = Friend(name:"Other",rhythm:.monthly,talks:[Talk(day:now-35,note:"")])
    expectEqual(Book(people:[p,q]).ordered(now+3).first?.name,"Maya")
    q.until = now+7
    expect(!q.due(now+6),"snoozed")
    expect(q.due(now+7),"wakes")
    p.log(Talk(day:now-12,note:"older"),today:now)
    expectEqual(p.last?.note,"first")
    p.log(Talk(day:now+1,note:"future"),today:now)
    expectEqual(p.talks.count,2)
    p.log(Talk(day:now,note:"new"),today:now)
    expect(p.light(now)>p.light(now+40),"dimming")
    expectEqual(p.age(now),"Today")
    b.people = [p,q]
    b.draft = Draft(target:q.id,day:now,note:"🪴")
    do {
        let copy = try Book.read(b.encoded())
        expectEqual(copy.people,b.people)
        expectEqual(copy.draft?.note,"🪴")
        let old = String(decoding:try JSONEncoder().encode(b.people),as:UTF8.self)
        let migrated = try Book.read(old)
        expectEqual(migrated.people,b.people)
    } catch {expect(false,"round trip")}
}
expect((try? Book.read("bad")) == nil,"corruption")
expect((try? Book.read(#"{"version":55,"people":[]}"#)) == nil,"future version")
expect((try? Book(people:[Friend(name:String(repeating:"a",count:500000),rhythm:.weekly)]).encoded()) == nil,"capacity")
expectEqual(Rhythm.allCases.map{$0.days},[7,30,90,365])
let utc = Day.calendar.timeZone
if let date = Day.calendar.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)){
    let day = Day.number(date,zone:utc)
    expectEqual(Day.label(day),"Feb 29, 2024")
    expectEqual(Day.number(date.addingTimeInterval(60),zone:utc),day+1)
    expectEqual(Day.label(day+1),"Mar 1, 2024")
}

var hillside = Book(people:(0..<12).map{Friend(name:"Friend \($0)",rhythm:.weekly)})
let target = hillside.people[8].id
expectEqual(hillside.page(for:target),1)
expectEqual(hillside.houses(page:1)[3].id,target)
expectEqual(hillside.houses(page:Int.max).count,2)
let before = hillside
let backdate = Draft(target:target,day:now-4)
hillside.draft = backdate
expect(hillside.commit(now),"backdated log")
expectEqual(hillside.houses(page:1).map{$0.id},before.houses(page:1).map{$0.id})
if let glow = hillside.warming(for:backdate,previous:before,today:now) {
    let resting = hillside.people[8].light(now)
    expectEqual(glow.person,target)
    expectEqual(glow.level(at:0,resting:resting),before.people[8].light(now))
    let middle = glow.level(at:0.75,resting:resting)
    expect(middle > glow.old && middle < 1,"window gradually brightens")
    expectEqual(glow.level(at:1.5,resting:resting),1.0)
    expect(abs(glow.level(at:2.2,resting:resting)-resting)<0.0001,"past light settles to its age")
    expectEqual(glow.level(at:2.2,resting:1),1.0)
} else {expect(false,"missing warmth")}
