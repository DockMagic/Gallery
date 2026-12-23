import Foundation
var p = Plan()
expect(p.result == nil,"no route")
p.legs = [Leg(km:"5",climb:"0")]
expectEqual(p.result?.elapsed,90)
p.legs[0].climb = "600"
expectEqual(p.result?.elapsed,150)
expectEqual(p.result?.turn,765)
p.pace = "1,5"
expectEqual(p.result?.elapsed,210)
expectEqual(p.result?.turn,765)
p.margin = "31"
expectEqual(p.result?.turn,764)
expectEqual(Plan.example.result?.arrival,884)
expectEqual(Plan.example.result?.spare,166)
p.start = "23:00"
expect(p.result?.turn == nil,"missed sunset")
p.tomorrow = true
p.sunset = "05:31"
expectEqual(p.result?.turn,1560)
expectEqual(Plan.time(p.result?.arrival ?? 0),"02:30 +1d")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
for (month,day) in [(2,29),(12,31)] {
    if let date = cal.date(from:DateComponents(year:2024,month:month,day:day)),let next = p.result?.arrivalDate(on:date,calendar:cal) {
        expectEqual(cal.component(.day,from:next),1)
        expectEqual(cal.component(.month,from:next),month%12+1)
        expectEqual(cal.component(.hour,from:next),2)
    } else { expect(false,"calendar") }
}
for bad in ["24:00","12:60","5:5","-1:10","12:05:"] { expect(Plan.clock(bad) == nil,"invalid clock") }
for bad in ["NaN","1e309","-1","",String(repeating:"9",count:3000),"1001","1.2.3"] {
    expect(Leg(km:bad,climb:"0").minutes == nil,"invalid distance")
}
expect(Leg(km:"0",climb:"0").minutes == nil,"empty leg")
expect(Leg(km:"1",climb:"20001").minutes == nil,"climb cap")
p.legs = Array(repeating:Leg(km:"1000",climb:"20000"),count:100)
p.pace = "10"
expectEqual(p.result?.elapsed,14000030)
p.legs.append(Leg(km:"1",climb:"0"))
expect(p.result == nil,"leg limit")
p.legs = [Leg(km:"1.2",climb:"")]
do {
    let saved = try p.encode()
    let restored = try Plan.read(saved)
    expectEqual(restored,p)
    let old = try Plan.read(#"[{"km":"5","climb":"10"}]"#)
    expectEqual(old.result?.elapsed,91)
} catch { expect(false,"persistence") }
expect((try? Plan.read("damaged")) == nil,"corrupt plan")
p.legs = Plan.example.legs
p.pace = "0"
expect(p.result == nil,"pace limit")
p.pace = "1"
p.rest = "1441"
expect(p.result == nil,"rest cap")
print("Trail Time checks complete")
let legs = ["1","3","0","6"].map { Leg(km:$0,climb:"20") }
let route = Route(legs)
expectEqual(route.boundaries,[0,0.1,0.4,0.4,1])
expectEqual(route.heights,[0,0.25,0.5,0.75,1])
expectEqual(Route([]).segments(.zero,large:false).count,0)
expectEqual(Route([legs[2],legs[2]]).boundaries,[0,0.5,1])
for size in [CGSize(width:218,height:145),CGSize(width:81,height:23),CGSize(width:33,height:32)] {
    let parts = route.segments(size,large:size.width > 100)
    expectEqual(parts.count,4)
    let lengths = parts.map { part in
        zip(part,part.dropFirst()).reduce(0.0) { sum,pair in
            sum + hypot(pair.1.x-pair.0.x,pair.1.y-pair.0.y)
        }
    }
    let total = lengths.reduce(0,+)
    for (i,ratio) in [0.1,0.3,0.0,0.6].enumerated() {
        expect(abs(lengths[i]/total-ratio)<1e-8,"measured segment length")
        if i > 0 { expectEqual(parts[i-1].last,parts[i].first) }
    }
    expectEqual(parts.first?.first?.x,size.width*0.1)
}
let changed = Route([Leg(km:"2",climb:"20")]+Array(legs.dropFirst()))
let rect = CGSize(width:218,height:145)
expect(changed.segments(rect,large:true).first?.last != route.segments(rect,large:true).first?.last,"waypoint moves")
let pause = route.finish(0)+route.beat/2
expectEqual(route.progress(0,at:pause),1)
expectEqual(route.progress(1,at:pause),0)
expect(route.progress(1,at:pause+route.beat)>0,"resumes after tick")
expectEqual(route.progress(3,at:route.duration),1)
