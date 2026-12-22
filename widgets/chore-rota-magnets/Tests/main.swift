import Foundation

let iso = ISO8601DateFormatter()
func date(_ raw: String) -> Int {
    Day.local(iso.date(from:raw+"T00:00:00Z")!,zone:TimeZone(secondsFromGMT:0)!)
}
let first = date("2024-02-26")
let leap = date("2024-02-29")
let march = date("2024-03-01")
expectEqual(Day.monday(leap),first)
expectEqual(Day.label(leap),"Feb 29")
expectEqual(Day.monday(date("2024-03-03")),first)
expectEqual(Day.monday(date("2025-01-01")),date("2024-12-30"))
expectEqual(Day.month(date("2025-01-06")),date("2025-01-01"))
expectEqual(Day.monday(-5),-10)
let instant = iso.date(from:"2024-03-01T02:30:00Z")!
expectEqual(Day.local(instant,zone:TimeZone(identifier:"America/New_York")!),leap)
expectEqual(Day.local(instant,zone:TimeZone(identifier:"Asia/Ho_Chi_Minh")!),march)
for day in ["2024-03-10","2024-03-11","2024-11-03","2024-11-04"] {
    expectEqual(Day.local(iso.date(from:day+"T07:30:00Z")!, zone:TimeZone(identifier:"America/New_York")!),date(day))
}
expectEqual(Rota.clean("  Clean   the\n kitchen "),"Clean the kitchen")
for bad in ["", " -1 ", "0","1.5","366","12 days","1 4","214748364812345678901234"] {
    expect(Rota.parse(bad) == nil,"reject \(bad)")
}
expectEqual(Rota.parse(" 007 "),7)
expectEqual(Rota.parse("365"),365)
var r = Rota()
expect(r.needsSetup,"new board")
r.title = "Dishes"
r.addChore(first)
expect(r.chores.isEmpty,"no jobs before people")
for p in ["  ", "One", " ONE ", "Two", "Three"] { r.name = p; r.addPerson(first) }
expectEqual(r.people.count,3)
expectEqual(r.me,1)
r.addChore(first)
let id = r.chores[0].id
r.title = "dishes"
r.addChore(first)
expectEqual(r.chores.count,1)
for t in ["Bins","Plants"] { r.title = t; r.addChore(first) }
for d in first..<(first+30) {
    let owners = r.due(d).compactMap { $0.owner(d) }
    expectEqual(Set(owners).count,3)
    expectEqual(r.mine(d).count,1)
}
for p in 1...3 {
    expectEqual((first..<(first+30)).filter { r.chores[0].owner($0) == p }.count,10)
}
r.every = "7"
r.starts = leap
r.title = "Water"
r.addChore(first)
let weekly = r.chores[3]
expect(weekly.owner(first) == nil,"no dates before start")
expect(weekly.owner(march) == nil,"skip non-repeat dates")
expectEqual(weekly.owner(leap),weekly.owner(leap+21))
r.swap(id,day:first,other:3,today:first)
expectEqual(r.chores[0].owner(first),3)
expectEqual(r.chores[0].owner(first+1),2)
expectEqual(r.chores[0].owner(first+2),1)
r.tick(id,day:leap,today:first)
expect(r.chores[0].ticks.isEmpty,"future locked")
r.tick(id,day:first,today:first)
r.tick(id,day:leap,today:march)
r.swap(id,day:first,other:2,today:march)
expectEqual(r.chores[0].owner(first),3)
expectEqual(r.scores(leap).map { $0.1 },[0,0,1])
expectEqual(r.scores(march).map { $0.1 },[1,0,0])
r.name = "Name in progress"
r.title = "Chore draft"
r.starts = march+5
do {
    let copy = try Rota.decode(r.encoded())
    expectEqual(copy.title,r.title)
    expectEqual(copy.name,r.name)
    expectEqual(copy.every,r.every)
    expectEqual(copy.starts,r.starts)
    expectEqual(copy.me,r.me)
    expectEqual(copy.scores(march).map { $0.1 },[1,0,0])
    expectEqual(copy.chores[0].owner(first+2),1)
    let empty = try Rota.decode(nil)
    expect(empty.needsSetup,"no saved data")
} catch { expect(false,"round trip") }
do {
    _ = try Rota.decode(Data("broken".utf8))
    expect(false,"bad save rejected")
} catch { expect(true,"load guard") }
r.tick(id,day:leap,today:march)
expectEqual(r.scores(march).map { $0.1 },[0,0,0])
r.tick(id,day:march,today:march)
let previous = r.chores[0].owner(march)!
r.removePerson(previous,march)
expectEqual(r.chores[0].owner(march),previous)
expect(r.chores[0].owner(march+1) != previous,"removed person no longer scheduled")
expectEqual(r.chores[0].owner(first),3)
r.tick(id,day:march,today:march)
expect(r.chores[0].owner(march) != previous,"undo after removal")
r.retire(id,march)
expect(r.chores[0].owner(march) == nil,"retired")
expectEqual(r.chores[0].owner(first),3)
for p in r.members { r.removePerson(p.id,march) }
expect(r.me == nil && r.needsSetup && r.due(march).isEmpty,"empty household")
r.name = "New"
r.addPerson(march+2)
expect(r.due(march+1).isEmpty,"no phantom assignments")
expectEqual(r.mine(march+2).count,2)
let busy = Snapshot.sample(first+2,"Busy day")
let rows = busy.weekRows(starting:first)
expectEqual(rows.count,42)
expectEqual(rows.filter { $0.day == first+2 }.count,8)
expectEqual(Rota().weekRows(starting:leap).count,7)
expectEqual(rows.compactMap { $0.job?.id }.count,42)
let d = first+2
let done = Snapshot.sample(d,"All done")
expect(done.mine(d).allSatisfy { $0.ticks[d] != nil }, "done face")
expect(Snapshot.sample(d,"Day off").mine(d).isEmpty,"day off")
let names = Snapshot.sample(d,"Long names")
expectEqual(names.person(names.me)?.tag,"Alexandria\n-Marie")
var pair = Rota()
for p in ["Red","Blue"] { pair.name = p; pair.addPerson(first) }
pair.title = "Towels"
pair.every = "365"
pair.addChore(first)
let towels = pair.chores[0].id
pair.swap(towels,day:first,other:2,today:first)
expectEqual(pair.chores[0].owner(first+365),1)
expectEqual(pair.chores[0].owner(first),2)
expectEqual(pair.chores[0].owner(first+730),1)
pair.swap(towels,day:first,other:1,today:first)
expectEqual(pair.chores[0].owner(first),1)
expectEqual(pair.chores[0].owner(first+365),2)
