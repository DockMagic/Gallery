import Foundation
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func day(_ y:Int,_ m:Int,_ d:Int,_ h:Int) -> Date {
    cal.date(from:DateComponents(year:y,month:m,day:d,hour:h))!
}
var p = Plant(name:"  ",kind:3,days:2,note:"Sun ☀️\nTurn weekly")
expectEqual(p.title,"New plant")
expectEqual(Shelf().thirsty(.now),0)
expectEqual(Shelf(plants:[p]).thirsty(.now),1)
p.water(day(2026,3,7,23))
expectEqual(p.left(day(2026,3,8,0),cal),1)
expectEqual(p.left(day(2026,3,9,0),cal),0)
expectEqual(p.left(day(2026,3,11,0),cal),-2)
p.log = [day(2024,2,28,23)]
expectEqual(p.left(day(2024,3,1,1),cal),0)
p.log = [day(2026,12,31,23)]
expectEqual(p.left(day(2027,1,1,1),cal),1)
p.log = []
let now = Date.now
p.water(now)
p.water(now)
expectEqual(p.log.count,1)
expectEqual(p.left(now),2)
let data = Shelf(plants:[p,Plant()],reminder:true)
expectEqual(data.thirsty(now),1)
do {
    let result = try Shelf.decode(data.encode())
    expectEqual(result.plants[0].note,p.note)
    expectEqual(result.plants[0].id,p.id)
    expectEqual(result.plants[0].kind,3)
    expectEqual(result.plants[0].left(now),2)
    expectEqual(result.plants.count,2)
    expect(result.reminder,"reminder retained")
} catch { expect(false,"round trip") }
expect((try? Shelf.decode("broken")) == nil,"reject corrupt state")
p.log.removeLast()
expectEqual(p.left(now),0)
