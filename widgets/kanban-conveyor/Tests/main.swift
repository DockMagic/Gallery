import Foundation

var cal = Calendar(identifier: .iso8601)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func instant(_ year: Int,_ month: Int,_ day: Int,_ hour: Int = 0) -> Date {
    cal.date(from: DateComponents(year:year,month:month,day:day,hour:hour))!
}
var b = try Board.read(nil)
expectEqual(b.parcels.count,0)
b.draft = "  \t\n  "
expect(!b.add(),"no blank task")
for size in ParcelSize.allCases {
    b.size = size
    b.draft = "  Label\t\n   📦  "
    expect(b.add(),"create parcel")
    expectEqual(b.parcels.last?.title,"Label 📦")
    expectEqual(b.parcels.last?.size,size)
    expectEqual(b.draft,"")
}
let ids = b.parcels.map(\.id)
expectEqual(Set(ids).count,3)
for id in ids.prefix(2) { expectEqual(b.move(id,to:.doing),.moved) }
let before = b
expectEqual(b.move(ids[2],to:.doing),.jam)
expectEqual(b.move(ids[0],to:.doing),.unchanged)
expectEqual(b.move(UUID(),to:.done),.unchanged)
expectEqual(b,before)
expectEqual(b.lane(.doing).first?.id,ids.first)
let monday = instant(2025,12,29)
let sunday = instant(2026,1,4,23)
let next = instant(2026,1,5)
expectEqual(b.move(ids[0],to:.done,now:monday),.moved)
expectEqual(b.move(ids[2],to:.doing),.moved)
expectEqual(b.move(ids[0],to:.doing),.jam)
expectEqual(b.weekly(at:sunday,calendar:cal),1)
expectEqual(b.move(ids[1],to:.done,now:sunday),.moved)
expectEqual(b.weekly(at:monday,calendar:cal),1)
expectEqual(b.weekly(at:sunday,calendar:cal),2)
expectEqual(b.weekly(at:next,calendar:cal),0)
expectEqual(b.move(ids[1],to:.done,now:next),.unchanged)
expectEqual(b.weekly(at:next,calendar:cal),0)
expectEqual(b.move(ids[1],to:.queued),.moved)
expectEqual(b.weekly(at:sunday,calendar:cal),1)
expectEqual(b.move(ids[1],to:.done,now:next),.moved)
expectEqual(b.weekly(at:next,calendar:cal),1)
let spring = instant(2026,3,9)
_ = b.move(ids[2],to:.done,now:spring.addingTimeInterval(-1))
expectEqual(b.weekly(at:spring,calendar:cal),0)
expectEqual(b.weekly(at:spring.addingTimeInterval(-1),calendar:cal),1)
var pacific = cal
pacific.timeZone = TimeZone(identifier:"America/Los_Angeles")!
expectEqual(b.weekly(at:spring,calendar:pacific),1)
b.draft = "draft 🧵"
b.rename = "Revised name"
b.editing = ids.first
let saved = try b.encoded()
let restored = try Board.read(saved)
expectEqual(restored,b)
expect((try? Board.read("bad")) == nil,"reject broken save")
b.parcels.append(b.parcels[0])
let duplicate = try b.encoded()
expect((try? Board.read(duplicate)) == nil,"duplicate ids")
var overflow = before
overflow.parcels[0].station = .doing
let invalid = try overflow.encoded()
expect((try? Board.read(invalid)) == nil,"enforce limit on restore")
for width in [558.0,628.0,688.0] {
    let span = CGSize(width:width,height:280)
    for (index, station) in Station.allCases.enumerated() {
        let point = CGPoint(x:(Double(index)+0.5)*width/3,y:136)
        expectEqual(Station.target(point,in:span),station)
    }
    expect(Station.target(CGPoint(x:-1,y:10),in:span) == nil,"left of board")
    expect(Station.target(CGPoint(x:width+10,y:10),in:span) == nil,"right of board")
    expect(Station.target(CGPoint(x:100,y:-1),in:span) == nil,"above board")
    expect(Station.target(CGPoint(x:60,y:281),in:span) == nil,"below board")
}
expectEqual(TitleFit("Pack kits",width:68,preferred:13,minimum:12).text,"Pack kits")
expectEqual(TitleFit("Review supplier quotes and order stock",width:68,preferred:13,minimum:12).text,"Review")
expectEqual(TitleFit(String(repeating:"W",count:96),width:68,preferred:13,minimum:12).text,"Doing")
