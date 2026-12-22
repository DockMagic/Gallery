import Foundation

let utc = TimeZone(secondsFromGMT:0)!
let east = TimeZone(secondsFromGMT:7*3600)!
let pacific = TimeZone(identifier:"America/Los_Angeles")!
func stamp(_ date: String) -> Date { ISO8601DateFormatter().date(from:date)! }
var pond = try Pond.read(nil)
expectEqual(pond, Pond())
let start = stamp("2024-02-28T16:59:59Z")
pond.feed(start,zone:east)
expectEqual(pond.meals,1)
for _ in 1...20 { pond.feed(start,zone:east) }
expectEqual(pond.meals,1)
pond.feed(start.addingTimeInterval(1),zone:east)
expectEqual(pond.meals,2)
pond.feed(start.addingTimeInterval(86401),zone:east)
expectEqual(pond.meals,3)
pond.feed(start,zone:east)
expectEqual(pond.meals,3)
expectEqual(Pond.day(stamp("2024-11-03T08:35:00Z"),zone:pacific),Pond.day(stamp("2024-11-03T09:35:00Z"),zone:pacific))
expectEqual(Pond.day(stamp("2024-03-10T07:59:59Z"),zone:pacific)+1,Pond.day(stamp("2024-03-10T08:00:00Z"),zone:pacific))
expectEqual(Pond.day(stamp("2025-12-31T23:59:59Z"),zone:utc)+1,Pond.day(stamp("2026-01-01T00:00:00Z"),zone:utc))
let old = pond.scale
let muchLater = stamp("2035-06-10T10:00:00Z")
pond.feed(muchLater,zone:utc)
expect(abs(pond.scale-old-0.012)<0.00001,"No penalty or catch-up after years away")
for n in 1...300 { pond.feed(muchLater.addingTimeInterval(Double(n)*86400),zone:utc) }
expectEqual(pond.meals,15)
expect(abs(pond.scale-1.18)<0.00001,"Adult size capped")
expectEqual(Koi.clean("F\nis\th"),"Fish")
expectEqual(Koi.clean(String(repeating:"🌼", count:50)).count,16)
expectEqual(Koi(name:"   ",pattern:.cap).title(1),"Koi 2")
for pattern in Pattern.allCases {
    pond.pair[0] = Koi(name:"Lil' \"Wave\" 🐠",pattern:pattern)
    let restored = try Pond.read(pond.encoded())
    expectEqual(restored,pond)
}
for data in ["","{","{}",#"{"pair":[],"meals":0}"#,
             try pond.encoded().replacingOccurrences(of:#""meals":15"#,with:#""meals":99"#),
             try pond.encoded().replacingOccurrences(of:"Midnight",with:"Unknown")] {
    do {
        _ = try Pond.read(data)
        expect(false,"Invalid storage must not overwrite fish")
    } catch { }
}
var previous: Drop?
var worst = 0.0
var shortest = 500.0
var largestStep = 0.0
for n in 0..<240 {
    let t = 810000000 + Double(n)*0.64
    let food = CGPoint.unit(Double(n)*1.22)*Double(n%11)*20
    let drop = Drop(food,at:t,previous:n%4==0 ? nil : previous,scale:pond.scale)
    for i in 0...1 {
        let a = drop.pose(i,t)
        expect((a.center-drop.starts[i].center).length < 0.00001,"No jump on a new click")
        expect(abs(wrap(a.heading-drop.starts[i].heading)) < 0.00001,"Heading continuity")
        let arrival = drop.pose(i,t+drop.arrivals[i]+0.05)
        let size = pond.scale*(i==0 ? 1.0 : 0.91)
        let fish = FishPrint(pose:arrival,pattern:.calico,beat:t,scale:size)
        worst = max(worst,(fish.point(0,0)-food.limited(159)).length)
        let normal = Pose.glide(i,t+10)
        let after = drop.pose(i,t+10)
        expect((normal.center-after.center).length<0.001,"Back on orbit")
        var last = a
        for j in 1...180 {
            let u = t+Double(j)*0.05
            let pose = drop.pose(i,u)
            largestStep = max(largestStep,abs(wrap(pose.heading-last.heading)))
            last = pose
            let shape = FishPrint(pose:pose,pattern:.cap,beat:u,scale:1.6,detail:false)
            for x in [0.0,39,113,157] {
                expect(shape.point(x,24).length<=171.001,"Fish stays inside bowl")
            }
        }
    }
    shortest = min(shortest,(drop.aims[0].center-drop.aims[1].center).length)
    previous = drop
}
print("Max food distance",worst,"Closest feeding centers",shortest,"Largest turn in 50 ms",largestStep)
expect(worst<20,"Both mouths reach the scatter")
expect(shortest>74,"Separate spots at feeding time")
expect(largestStep<0.25,"No abrupt rotations")
let swimmer = FishPrint(pose:Pose.glide(0,0),pattern:.sun,beat:0,scale:1)
let bent = FishPrint(pose:swimmer.pose,pattern:.sun,beat:2,scale:1)
expect((swimmer.point(155,0)-bent.point(155,0)).length>10,"Tail flexes")
expect((swimmer.point(42,0)-bent.point(42,0)).length<0.00001,"Stable shoulders")
