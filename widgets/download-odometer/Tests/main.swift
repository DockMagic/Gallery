let f = Report.formatter()
let now = f.date(from:"2024-03-02")!
let payload = #"{"data":[{"category":"without_mirrors","date":"2024-03-01","downloads":4},{"category":"without_mirrors","date":"2024-02-23","downloads":2},{"category":"with_mirrors","date":"2024-03-01","downloads":600},{"category":"without_mirrors","date":"2024-03-02","downloads":87}]}"#
let r = try! Report.parse(Data(payload.utf8),.py,now:now)
expectEqual(r.week,4)
expectEqual(r.previous,2)
expectEqual(r.change,"+100.0%")
expectEqual(r.labels()[28],"Feb 29")
expectEqual(r.days.count,30)
expectEqual(r.days[28],0)
expectEqual(r.end,"2024-03-01")
for invalid in ["{}",payload.replacingOccurrences(of:"2024-02-23",with:"2024-02-31"),payload.replacingOccurrences(of:"2024-02-23",with:"2024-03-01"),payload.replacingOccurrences(of:":4",with:":-4")] {
 expect((try? Report.parse(Data(invalid.utf8),.py,now:now)) == nil,"reject invalid")
}
expectEqual(Registry.py.normalize(" A_b...C "),"a-b-c")
expectEqual(Registry.js.normalize("@types/node"),"@types/node")
expect(Registry.js.normalize("a/b") == nil,"invalid scope")
expect(Registry.py.normalize("x?y") == nil,"reject query")
var g = Garage.sample
g.draft = "Orbit-tools"
expectEqual(g.problem,"Already added")
g.source = .py
expect(g.problem == nil,"distinct registries")
let copy = try! JSONDecoder().decode(Garage.self,from:JSONEncoder().encode(g))
expectEqual(copy.total,5715)
expectEqual(copy.draft,g.draft)
expectEqual(copy.meters.first?.id,g.meters.first?.id)
let best = g.meters[0].record
g.meters[0].update(r)
expectEqual(g.meters[0].record,best)
var z = Report(end:"2025-01-01",days:Array(repeating:0,count:30))
expectEqual(z.labels()[28],"Dec 31")
expectEqual(z.change,"0%")
z.days[29] = 7
expectEqual(z.change,"Up from zero")
z.days[22] = 14
expectEqual(z.change,"−50.0%")
for d in [-9999,-100,-1,0,1,10,91,9999] {
 let shift = Wheel.travel(d)
 expect(shift%10 == d%10 && abs(shift)<20 && shift.signum()==d.signum(),"wheel travel")
}
expectEqual(compact(100000,limit:3).0,100)
expectEqual(compact(100000,limit:3).1,"K")
expectEqual(compact(999999999,limit:4).0,999)

