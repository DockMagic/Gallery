import Foundation

func instant(_ text: String) -> Date {
    ISO8601DateFormatter().date(from: text)!
}
func civil(_ code: String,_ iso: String) -> Civil {
    Civil(instant(iso), zone: City.byID[code]!.zone)
}
func close(_ x: Double, _ y: Double) -> Bool { abs(x-y) < 0.00001 }

expectEqual(City.all.count,119)
expectEqual(City.all.count,City.rows.components(separatedBy: "\n").count)
expectEqual(Set(City.all.map(\.id)).count, City.all.count)
expect(City("XX|Short") == nil,"reject bad columns")
expect(City("USA|Boston|USA|Nowhere/Town|12|14") == nil,"reject unknown zone")
expect(City("AAA|City|Country|UTC|91|0") == nil,"reject bad latitude")
expect(City("AAA|City|Country|UTC|1|nan") == nil,"reject bad longitude")
expectEqual(City.matching("  sAo  PAUlo ").map(\.id),["SAO"])
expectEqual(City.matching("ho chi minh city").map(\.id),["SGN"])
expectEqual(City.matching("Sfo").map(\.id),["SFO"])
expectEqual(City.matching("  ").count,119)
expectEqual(City.matching("####").count,0)
expect(City.matching("Vietnam").count >= 3,"search country")

var value = Selection()
expectEqual(value.ids,[])
expect(value.pinned == nil,"empty pin")
value.add("XXX")
value.add("TYO")
value.add("TYO")
value.add("NYC")
expectEqual(value.pinned,"TYO")
value.pinned = "NYC"
expectEqual(value.ids,["TYO","NYC"])
let saved = try! value.encoded()
expectEqual(try! Selection.parse(saved),value)
expectEqual(try! Selection.parse(nil),Selection())
expectEqual(try! Selection.parse(#"{"ids":["LON","LON","BAD","KTM"],"pinned":"BAD"}"#),Selection(["LON","KTM"]))
expect((try? Selection.parse("not JSON")) == nil,"malformed storage throws")
value.remove("NYC")
expectEqual(value.pinned,"TYO")
value.remove("TYO")
expectEqual(value,Selection())
let all = Selection(City.all.map(\.id))
expectEqual(all.ids.count,Selection.limit)
expectEqual(try! Selection.parse(all.encoded()),all)

let spring = civil("NYC","2025-03-09T06:59:00Z")
let summer = civil("NYC","2025-03-09T07:00:00Z")
expectEqual(spring.time,"01:59")
expectEqual(spring.offset,"UTC−5")
expectEqual(summer.time,"03:00")
expectEqual(summer.offset,"UTC−4")
let autumn1 = civil("NYC","2025-11-02T05:30:00Z")
let autumn2 = civil("NYC","2025-11-02T06:30:00Z")
expectEqual(autumn1.time,autumn2.time)
expect(autumn1.offset != autumn2.offset,"repeat hour is unambiguous")
expectEqual(civil("ADL","2025-01-01T00:00:00Z").offset,"UTC+10:30")
expectEqual(civil("YYT","2025-01-01T00:00:00Z").offset,"UTC−3:30")
expectEqual(civil("KTM","2025-01-01T00:00:00Z").time,"05:45")
expectEqual(civil("KIR","2024-12-31T10:00:00Z").year,2025)
expectEqual(civil("HNL","2024-12-31T10:00:00Z").year,2024)
expectEqual(civil("LON","2024-02-29T08:30:00Z").day,"Thu, 29 Feb")
expectEqual(civil("SGN","2026-12-31T17:00:00Z").day,"Fri, 1 Jan")
expectEqual(Clock.meeting(Selection(["NYC","KTM","SYD"]).cities,at: Clock.sample),
            "New York Tue, 1 Jul, 2025 10:15 (UTC−4)  •  Kathmandu Tue, 1 Jul, 2025 20:00 (UTC+5:45)  •  Sydney Wed, 2 Jul, 2025 00:15 (UTC+10)")
expectEqual(Clock.meeting(all.cities, at: Clock.sample).components(separatedBy: "  •  ").count,12)
expectEqual(Clock.meeting([],at: Clock.sample),"")
let off = instant("2024-02-29T23:58:45Z")
expectEqual(Clock.minute(off),instant("2024-02-29T23:58:00Z"))
expectEqual(Clock.shift(off,steps: 1),instant("2024-03-01T00:00:00Z"))
expectEqual(Clock.shift(off,steps: -1),instant("2024-02-29T23:45:00Z"))
expectEqual(Clock.shift(Clock.sample,steps: -1),instant("2025-07-01T14:00:00Z"))
expectEqual(Clock.scrub(off,rotation: 0),instant("2024-03-01T00:00:00Z"))
expectEqual(Clock.scrub(Clock.sample,rotation: Clock.turn),Clock.sample.addingTimeInterval(86400))
expect(close(Clock.angle(720),0),"noon at top")
expect(close(Clock.angle(360),-.pi/2),"morning on left")
expect(close(Clock.delta(179*Clock.degree,-179*Clock.degree),2*Clock.degree),"clockwise seam")
expect(close(Clock.delta(-179*Clock.degree,179*Clock.degree),-2*Clock.degree),"reverse seam")
var drag = DialDrag(Clock.sample,start: CGPoint(x:192,y:16))
expect(drag.move(CGPoint(x:192,y:192)) == nil,"ignore center")
for i in 1...8 {
    let p = point(176,Double(i) * .pi/2)
    expectEqual(drag.move(CGPoint(x:p.x+192,y:p.y+192)),Clock.sample.addingTimeInterval(Double(i)*21600))
}
for i in (0...7).reversed() {
    let p = point(176,Double(i) * .pi/2)
    expectEqual(drag.move(CGPoint(x:p.x+192,y:p.y+192)),Clock.sample.addingTimeInterval(Double(i)*21600))
}

let june = Sun(instant("2025-06-21T00:00:00Z"))
let dec = Sun(instant("2025-12-21T12:00:00Z"))
expect(abs(june.declination/Clock.degree - 23.44) < 0.1,"summer tilt")
expect(abs(dec.declination/Clock.degree + 23.44) < 0.1,"winter tilt")
expect(june.isDay(City.byID["TOS"]!),"midnight sun")
expect(!dec.isDay(City.byID["TOS"]!),"polar night")
expect(!june.isDay(City.byID["LON"]!),"London night")
expect(dec.isDay(City.byID["LON"]!),"London noon")
expect(june.isDay(City.byID["TYO"]!),"Tokyo morning")
expect(!dec.isDay(City.byID["TYO"]!),"Tokyo evening")
var mismatches = 0
for i in 0..<48 {
    let sun = Sun(Clock.sample.addingTimeInterval(Double(i)*657000))
    for city in City.all where city.latitude > -40 {
        let boundary = sun.shadowRadius(at: -(sun.greenwich + city.longitude * Clock.degree))
        let radial = (90-city.latitude)/130
        if (sun.declination > 0 ? radial < boundary : radial > boundary) != sun.isDay(city) { mismatches += 1 }
    }
}
expectEqual(mismatches,0)

var collisions = 0
func checkLabels(_ codes: [String], _ date: Date) {
    let sun = Sun(date)
    let readings = Selection(codes).cities.map { Reading($0,date,sun) }
    let placed = Reading.placed(readings)
    if Set(placed.map { $0.0.id }) != Set(readings.map(\.id)) { collisions += 1 }
    for i in placed.indices {
        for j in 0..<i {
            let a = point(145,placed[i].1)
            let b = point(145,placed[j].1)
            if abs(a.x-b.x) < 34 && abs(a.y-b.y) < 19 { collisions += 1 }
        }
    }
}
checkLabels([],Clock.sample)
for i in 0..<96 {
    let date = Clock.shift(Clock.sample,steps:i)
    checkLabels(exampleSelection("Shared hours").ids,date)
    checkLabels(["NYC","BOS","PHL","TOR","YUL","ATL","MIA","WAS","DET","CHI","HOU","DAL"],date)
    checkLabels((0..<12).map { City.all[($0 * 37 + i) % City.all.count].id },date)
}
expectEqual(collisions,0)
print("Checked city data, storage, civil time, meeting text, dial gestures, solar projection and label spacing.")
