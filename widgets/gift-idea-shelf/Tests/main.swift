import Foundation
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func date(_ y:Int,_ m:Int,_ d:Int,_ h:Int = 12)->Date {
    cal.date(from:DateComponents(year:y,month:m,day:d,hour:h))!
}
let leap = Person(month:2,day:29)
expectEqual(leap.days(date(2025,2,28),cal),0)
expectEqual(leap.days(date(2024,2,28),cal),1)
expectEqual(leap.days(date(2024,2,29,23),cal),0)
expectEqual(daysIn(2,2100),28)
expectEqual(daysIn(2,2000),29)
expectEqual(daysIn(4),30)
let first = Person(name:"A",month:1,day:1)
expectEqual(first.days(date(2026,12,31,23),cal),1)
expectEqual(first.days(date(2024,1,2),cal),365)
expectEqual(Person(month:3,day:11).days(date(2024,3,9),cal),2)
var s = Shelf(people:[first,leap])
let plan = s.plan(date(2026,12,12),cal)
expectEqual(plan.values.map{$0.at}.sorted(),[date(2026,12,18,9),date(2026,12,31,9)])
expectEqual(s.plan(date(2026,12,18,10),cal).count,1)
expect(s.plan(date(2026,10,1),cal).isEmpty,"outside window")
s.people.append(Person(name:"B",month:1,day:14))
expectEqual(s.plan(date(2026,12,12),cal).count,2)
s.people[0].ideas = [Idea(title:"Tea",price:"€12,50",bought:true)]
s.people[0].draft = Idea(title:"Cup")
s.edit = leap
s.scheduled = plan
let raw = try JSONEncoder().encode(s)
let saved = try JSONDecoder().decode(Shelf.self,from:raw)
expectEqual(saved.people[0].ideas[0].price,"€12,50")
expect(saved.people[0].ideas[0].bought,"bought")
expectEqual(saved.people[0].draft.title,"Cup")
expectEqual(saved.edit?.id,leap.id)
expectEqual(saved.scheduled,plan)
expect((try? JSONDecoder().decode(Shelf.self,from:Data("bad".utf8))) == nil,"invalid JSON")
expectEqual(Shelf.sample(.now,open:true).sorted(.now).first?.name,"Poppy")
