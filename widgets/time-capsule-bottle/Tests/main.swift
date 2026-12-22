func verify(_ ok:Bool, _ line:Int = #line) { expect(ok,"Line \(line)") }
var j = Journal()
let now = Calendar.current.startOfDay(for: Date())
func day(_ n:Int)->Date { Calendar.current.date(byAdding:.day,value:n,to:now)! }
j.draft = " \n "
verify(!j.seal(now))
j.draft = "Tide 🌊\n\"return\""
j.date = day(-1)
verify(!j.seal(now))
j.date = now.addingTimeInterval(1000)
verify(!j.seal(now))
for n in [31,30,1,1] {
    j.date = day(n).addingTimeInterval(1000)
    j.draft = "Tide 🌊\n\"return\""
    verify(j.seal(now))
}
verify(j.draft.isEmpty && j.pending.first!.days(now) == 1)
verify(j.targets(now).count == 2 && j.targets(day(1)).count == 3)
j.alerts = false
verify(j.targets(now).isEmpty)
let id = j.pending.first!.id
verify(j.open(id,at:day(1).addingTimeInterval(-1)) == nil)
verify(j.open(id,at:day(1)) != nil)
verify(j.open(id,at:day(4))!.opened == day(1))
verify(j.pending.count == 3 && j.archive.count == 1)
j.draft = "unfinished"
j.queued.insert("token")
let bytes = try! JSONEncoder().encode(j)
let copy = try! JSONDecoder().decode(Journal.self,from:bytes)
verify(copy.archive.first!.text == "Tide 🌊\n\"return\"" && copy.archive.first!.id == id && copy.queued.contains("token") && !copy.alerts && copy.draft == "unfinished")
verify((try? JSONDecoder().decode(Journal.self,from:Data("{}".utf8))) == nil)
let zone = "America/New_York"
let cal = coastCalendar(zone)
func date(_ m:Int,_ d:Int)->Date {cal.date(from:DateComponents(year:2024,month:m,day:d))!}
for (a,b,n) in [(date(3,10),date(3,11),1),(date(11,3),date(11,4),1),(date(2,28),date(3,1),2),(date(12,31),date(12,32),1)] {
    let l = Letter(text:"",sent:a,due:b,zone:zone)
    verify(l.days(a)==n && l.days(b)==0 && l.days(b.addingTimeInterval(86400))==0)
}

