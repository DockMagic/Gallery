let iso = ISO8601DateFormatter()
func date(_ s:String)->Date { iso.date(from:s)! }
for (start,expected) in [("2024-02-01T00:00:00Z","2024-02-24T12:30:00Z"),("2026-05-03T00:00:00Z","2026-05-31T08:45:00Z"),("2026-12-01T00:00:00Z","2026-12-24T01:28:00Z")] {
 let event = Sky.next(date(start))
 print(iso.string(from:event),event.timeIntervalSince(date(expected)))
 expect(abs(event.timeIntervalSince(date(expected)))<300,"Full moon within five minutes")
 expect(Sky.days(event)==0,"Full day")
 expect(Sky.days(Sky.cal.date(byAdding:.day,value:-1,to:event)!)==1,"Previous day")
 expect(Sky.cal.component(.hour,from:Sky.evening(event))==19,"Evening")
}
let now = date("2026-05-19T00:00:00Z")
let next = Sky.next(now)
expect(Sky.name(next)=="Blue Moon","Second full moon")
let stamp = Int(Sky.evening(next).timeIntervalSince1970)
let saved = Bells.parse("bad,1,\(stamp),\(stamp),-1",now:now)
expect(saved == [stamp] && Bells.parse(Bells.encode(saved),now:now)==saved,"Storage round trip")
expect(Bells.parse(Bells.encode(saved),now:Sky.evening(next)).isEmpty,"Expired reminder")
print(Reading(now).light,Reading(now).age)
var count = 0
for i in 0..<3653 {
 let d = Sky.cal.date(byAdding:.day,value:i,to:now)!
 let r = Reading(d)
 let days = Sky.days(d)
 expect((0...30).contains(days) && (0...100).contains(r.light) && r.age>=0 && r.age<30,"Physical bounds")
 expect((days==0)==r.full,"Calendar and countdown agree")
 if r.full { count += 1; expect(r.light>=99,"Full illumination") }
 if r.fresh { expect(r.light<=1,"New illumination") }
}
print(count,"full moons")
expectEqual(count,124)
expectEqual(Sky.days(date("2026-12-23T05:00:00Z")),1)
expectEqual(Sky.name(next),"Blue Moon")
expectEqual(Bells.parse("",now:now),Set<Int>())
expectEqual(Sky.cal.range(of:.day,in:.month,for:date("2024-02-10T12:00:00Z"))?.count,29)
