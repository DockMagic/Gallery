import Foundation
expectEqual(Journal.level(nil),nil)
expectEqual(Journal.level(.nan),nil)
expectEqual(Journal.level(-1),nil)
expectEqual(Journal.level(101),nil)
expectEqual(Journal.level(0),0)
expectEqual(Journal.level(99.6),100)
expectEqual(Journal.level(20.49),20)
var j = Journal(flavour:.melon, reminder:20)
let d = Calendar.current.startOfDay(for:Date())
expect(!j.record(21,at:d.addingTimeInterval(-1),plugged:false),"above")
expect(j.record(20,at:d,plugged:false),"threshold")
expectEqual(j.points.count,1)
expect(!j.record(18,at:d.addingTimeInterval(10),plugged:false),"no duplicate")
expectEqual(j.points.map(\.level),[18])
let data = try JSONEncoder().encode(j)
var restored = try JSONDecoder().decode(Journal.self,from:data)
expectEqual(restored.reminder,20)
expectEqual(restored.flavour.rawValue,"Melon")
expectEqual(restored.points.first?.date,d.addingTimeInterval(10))
expect(!restored.record(17,at:d.addingTimeInterval(60),plugged:false),"saved alert")
expectEqual(restored.points.count,2)
expect(!restored.record(13,at:d.addingTimeInterval(120),plugged:true),"plugged")
expect(!restored.record(12,at:d.addingTimeInterval(180),plugged:nil),"unknown")
expect(restored.record(10,at:d.addingTimeInterval(240),plugged:false),"unplug")
restored.reminder = 0
expect(!restored.record(0,at:d,plugged:false),"off")
expectEqual(restored.points.count,1)
expect((try? JSONDecoder().decode(Journal.self,from:Data("bad".utf8))) == nil,"invalid storage")
expectEqual(Journal.level(.infinity),nil)
expectEqual(TileGeometry.glass(in:.zero),.zero)
expectEqual(TileGeometry.glass(in:CGSize(width:1,height:20)),.zero)
expectEqual(TileGeometry.glass(in:CGSize(width:35,height:23)).height,21)
expectEqual(TileGeometry.wave(-1000),0)
expectEqual(TileGeometry.wave(1.8),0)
expect(TileGeometry.wave(0.1)>0 && TileGeometry.wave(0.4)<0,"sloshes")
let bad = Journal(points:[PointSample(date:d,level:Int.max),PointSample(date:d,level:29)],reminder:-1,warned:true)
let encoded = try JSONEncoder().encode(bad)
let clean = Journal.restore(String(decoding:encoded,as:UTF8.self),at:d)
expectEqual(clean.points.map(\.level),[29])
expectEqual(clean.reminder,0)
expectEqual(Journal.restore("bad",at:d).points.count,0)
MainActor.assumeIsolated {
let model = Meter.shared
let status = model.reading.status
expectEqual(status,"Checking battery")
}
expectEqual(Reading.sample(nil,"Charging").status,"Plugged in · Charging")
for h in [21.0,29,30,35,52,65,118] {
    for n in 0...100 {
        let plate = TileGeometry.plate(level:n,height:h)
        let surface = TileGeometry.surface(n)*h/100
        expect(abs(plate.center-surface) > plate.height/2,"surface clear at \(n)% height \(h)")
        expect(plate.center >= plate.height/2 && plate.center+plate.height/2 <= h,"inset")
    }
}
expectEqual(TileGeometry.slide(0,19),0)
expectEqual(TileGeometry.slide(9.5,19),0.5)
expectEqual(TileGeometry.slide(19,19),0)
