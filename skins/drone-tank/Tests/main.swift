import Foundation
import SwiftUI

for (hour, value) in [(0.0,0.0),(6,0),(7.5,0.5),(9,1),(12,1),(17,1),(18.5,0.5),(20,0),(24,0)] {
    expectEqual(Light.daylight(hour),value)
}
let noon = Calendar.current.date(bySettingHour:12,minute:0,second:0,of:Date())!
let midnight = Calendar.current.startOfDay(for:noon)
expectEqual(Light(noon).day,1)
expectEqual(Light(midnight).day,0)
expect(Light(noon).beam != Light(midnight).beam,"Different colours by time")
for m in 1...1440 {
    let a = Light.daylight(Double(m-1)/60), b = Light.daylight(Double(m)/60)
    expect(abs(a-b) < 0.009 && (0...1).contains(b), "Continuous minute change")
}

let lens = GridTank(bounds:CGRect(x:0,y:0,width:500,height:50),side:false,light:Light(noon),
                    focus:CGRect(x:100,y:5,width:110,height:40))
expectEqual(lens.warp(CGPoint(x:155,y:25)),CGPoint(x:155,y:25))
expectEqual(lens.warp(CGPoint(x:245,y:25)),CGPoint(x:245,y:25))
expect(lens.warp(CGPoint(x:175,y:33)).x > 180,"Bulge horizontal")
expect(lens.warp(CGPoint(x:175,y:33)).y > 36,"Bulge vertical")

func testTank(_ side:Bool, _ unit:Double, _ length:Double) {
    let bounds = CGRect(x:0,y:0,width:side ? unit : length,height:side ? length : unit)
    let end = length-unit*0.65
    let separator = side ? CGRect(x:4,y:end,width:unit-8,height:1) : CGRect(x:end,y:4,width:1,height:unit-8)
    let pin = CGRect(x:unit/2-5,y:2,width:10,height:10)
    let buttons = side ? CGRect(x:3,y:end+4,width:unit-6,height:unit*0.5) : CGRect(x:end+4,y:3,width:unit*0.5,height:unit-6)
    let obstacles = side ? [pin,separator,buttons] : [separator,buttons]
    let water = Water(bounds:bounds,side:side,obstacles:obstacles)
    let school = School()
    expect(water.count > 0 && water.count <= 6,"Visible school")
    var contained = true, clear = true, sorted = true, smooth = true
    for tick in 0...800 {
        let t = Double(tick)/10
        let moving = (100..<260).contains(tick) || (360..<550).contains(tick)
        let start = tick < 200 ? end-unit : 14.0
        let tile = side ? CGRect(x:2,y:start,width:unit-4,height:unit) : CGRect(x:start,y:3,width:unit,height:unit-6)
        let old = school.rays
        let list = school.frame(water:water,focus:moving ? tile : nil,t:t)
        for (i,ray) in list.enumerated() {
            if i > 0 && ray.brightness < list[i-1].brightness { sorted = false }
            let view = Projection(ray,side:side,t:t)
            for p in [view.tip(1),view.tip(-1),view.tailEnd,view.point(0,-0.51)] {
                let pt = CGPoint(x:ray.center.x+p.x,y:ray.center.y+p.y)
                if !water.pool.contains(pt) { contained = false }
                if obstacles.contains(where:{$0.insetBy(dx:-1,dy:-1).contains(pt)}) { clear = false }
            }
        }
        for (a,b) in zip(old,school.rays) {
            if abs(a.heading-b.heading) > 0.166 || a.distance(to:b.center) > unit*0.16 { smooth = false }
        }
    }
    expect(contained && clear,"No clipping or collision, side=\(side) \(unit) x \(length)")
    expect(sorted && smooth,"Depth order and continuous gliding, side=\(side) \(unit) x \(length)")
    expect(school.leader == nil,"Hover release")
}
for side in [false,true] {
    for u in [30.0,50,78] {
        for length in [2*u, 7*u, 18*u, 1600] { testTank(side,u,length) }
    }
}

let water = Water(bounds:CGRect(x:0,y:0,width:800,height:50),side:false,obstacles:[])
let school = School()
let idle = school.frame(water:water,focus:nil,t:0)
expect(idle.first!.size < idle.last!.size && idle.first!.brightness < idle.last!.brightness,"Perspective")
let r = CGRect(x:150,y:5,width:60,height:40)
let before = school.rays
let nearest = before.indices.min { before[$0].distance(to:r.center) < before[$1].distance(to:r.center) }!
for i in 1...40 {
    _ = school.frame(water:water,focus:r,t:Double(i)*0.1)
    expectEqual(school.leader,nearest)
    if i == 6 { expect(abs(school.rays[nearest].heading-before[nearest].heading)>0.2,"Turning") }
}
expect(school.rays[nearest].distance(to:r.center)<5,"Arrival")
let ray = school.rays[nearest]
let a = Projection(ray,side:false,t:0), b = Projection(ray,side:false,t:1.5)
expect(a.tip(1) != b.tip(1) && a.tailEnd != b.tailEnd,"Flex and tail lag")
print("Checked 24 tanks over 80 seconds each, lens, colour cycle, movement and hover")
