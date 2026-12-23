import Foundation
func close(_ a: Double,_ b: Double,_ tolerance: Double = 0.000001) -> Bool {
    abs(a-b) < tolerance
}
expectEqual(SkyDate.parse("2000-01-01"), 0)
expectEqual(SkyDate.parse(" 1999-12-31 "), -1)
expectEqual(SkyDate.parse("2000-2-29"), 59)
expectEqual(SkyDate.label(59), "29 Feb 2000")
expectEqual(SkyDate.parse("1800-01-01"), SkyDate.range.lowerBound)
expectEqual(SkyDate.parse("2200-12-31"), SkyDate.range.upperBound)
for bad in ["","2001-02-29","2100-02-29","1900-02-29","1800-02-29","2000-04-31","2000-12-0","2000-13-01","2000-00-12","1799-12-31","2201-01-01","2020-11-01-","2024--3","2021-+1-1","12/03/1980","2000-1-123","2000-1-4x"] {
    expect(SkyDate.parse(bad) == nil, "reject " + bad)
}
let midnight = SkyDate.epoch.addingTimeInterval(-12*3600)
expectEqual(SkyDate.today(midnight,zone:TimeZone(secondsFromGMT:-3600)!),-1)
expectEqual(SkyDate.today(midnight,zone:TimeZone(secondsFromGMT:7*3600)!),0)
expectEqual(SkyDate.today(SkyDate.epoch,zone:TimeZone(secondsFromGMT:14*3600)!),1)
expectEqual(SkyDate.day(2024,3,11)! - SkyDate.day(2024,3,9)!, 2)
expectEqual(SkyDate.limit(1e8),Double(SkyDate.range.upperBound))
expectEqual(SkyDate.limit(-1e8),Double(SkyDate.range.lowerBound))

var book = SkyBook()
expectEqual(SkyBook.read(nil), book)
for day in [SkyDate.range.lowerBound, -1, 0, 59, SkyDate.range.upperBound] { book.toggle(day) }
book.toggle(-10000000)
expectEqual(book.days,[SkyDate.range.upperBound,59,0,-1,SkyDate.range.lowerBound])
do {
    let saved = try book.encoded()
    expectEqual(SkyBook.read(saved),book)
    book.toggle(0)
    let updated = try book.encoded()
    expectEqual(SkyBook.read(updated)?.days.contains(0),false)
    let empty = try SkyBook().encoded()
    expectEqual(SkyBook.read(empty),SkyBook())
    expectEqual(SkyBook.read(#"{"days":[59,0,-1]}"#)?.days,[59,0,-1])
} catch {
    expect(false, "Saved skies should encode successfully")
}

final class FailingEncoder: JSONEncoder, @unchecked Sendable {
    enum Failure: Error { case simulated }
    override func encode<T: Encodable>(_ value: T) throws -> Data {
        throw Failure.simulated
    }
}
do {
    _ = try book.encoded(using: FailingEncoder())
    expect(false, "An encoding failure must not produce a replacement payload")
} catch FailingEncoder.Failure.simulated {
    expect(true, "The save handler can catch the encoding failure")
} catch {
    expect(false, "Unexpected encoding error")
}
for malformed in ["{}","broken","{\"days\":[70000000]}","{\"days\":[1,1]}"] {
    expect(SkyBook.read(malformed) == nil,"handle bad storage")
}

let angles = [253.78,182.60,100.38,359.43,36.43,45.4,316.47,303.9]
let radii = [0.466,0.720,0.983,1.391,4.967,9.168,19.90,30.13]
let periods = [87.97,224.70,365.26,686.98,4332.6,10756,30687,60190.0]
expectEqual(Planet.all.count,8)
for (i,planet) in Planet.all.enumerated() {
    let p = planet.at(0)
    expect(close((p.longitude*360/turn-angles[i]).remainder(dividingBy:360),0,0.1),planet.name+" longitude")
    expect(close(p.distance,radii[i],0.01),planet.name+" distance")
    expect(close(planet.years*365.25/periods[i],1,0.001),planet.name+" year")
    expect(close((planet.at(planet.years*365.25).longitude-p.longitude).remainder(dividingBy:turn),0,0.04),planet.name+" revolution")
    expect((planet.at(1).longitude-p.longitude).remainder(dividingBy:turn)>0,planet.name+" prograde")
}
expect(Planet.all[2].at(185).distance > 1.016,"Earth aphelion")
var ticks = 0.0
for k in 0..<144 {
    let a = Double(k)*turn/48
    ticks += Crank.delta(from:atan2(sin(a),cos(a)),to:atan2(sin(a+turn/48),cos(a+turn/48)))
}
expect(close(ticks,365.25*3),"three complete forward turns across angle seam")
expect(close(Crank.delta(from:-3.1,to:3.1),(6.2-turn)*365.25/turn),"reverse across seam")
let span = Crank.pinion(Crank.angle(365.26))-Crank.pinion(Crank.angle(365.24))
expect(close(span,-0.02*turn/365.25*24/14),"continuous pinion over new revolution")
var clearance = 100.0
var unique = true
var tappable = true
var meshed = true
for n in stride(from:SkyDate.range.lowerBound,through:SkyDate.range.upperBound,by:577) {
    let a = Crank.angle(Double(n))
    meshed = meshed && close(cos(24*(Double.pi-a) - 14*Crank.pinion(a)),-1)
    let ids = Miniature.bodies(n,false)
    unique = unique && Set(ids).count == 3 && ids.contains(2) && Set(Miniature.bodies(n,true)).count == 2
    for t in [0.0,0.5,1.0] {
        let dial = Dial(tilt:t)
        for i in Planet.all.indices {
            let pt = dial.point(i,Double(n))
            tappable = tappable && dial.hit(pt,Double(n)) == i
            let r = Planet.all[i].size + 5
            clearance = min(clearance,pt.x-r,pt.y-r,440-pt.x-r,440-pt.y-r)
        }
    }
}
expect(clearance > 4,"inset in all views")
expect(meshed,"teeth meet opposing gaps throughout")
expect(unique,"Dock selection")
expect(tappable,"all planets selectable")
expect(Dial(tilt:0).hit(.zero,0) == nil,"ignore background")
print("Minimum planet clearance",clearance)
