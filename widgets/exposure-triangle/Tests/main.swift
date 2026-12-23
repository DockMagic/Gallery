import Foundation
var meter = Meter()
expect(meter.pairs.isEmpty, "No film")
meter.iso = 125
expect(meter.selected == nil, "No sky")
for i in 0...4 {
    meter.sky = i
    expectEqual(meter.selected?.aperture, ["f/16","f/11","f/8","f/5.6","f/4"][i])
    expectEqual(meter.selected?.shutter,"1/125")
}
expectEqual(meter.pairs.count,10)
expect(meter.pairs.allSatisfy { $0.a + $0.t == 12 }, "Equivalent stops")
meter.lock(.aperture)
meter.sky = 0
expectEqual(meter.selected?.shutter,"1/2000")
meter.lock(.shutter)
meter.sky = 1
expectEqual(meter.selected?.aperture,"f/2.8")
meter.sky = 4
expect(meter.selected == nil,"Impossible lock")
meter.lock(.free)
meter.iso = 100
expectEqual(meter.selected?.shutter,"1/125")
expect(meter.selected?.slow(125) == false,"Equal threshold")
expect(meter.selected?.slow(135) == true,"Below threshold")
meter.lens = 135
expectEqual(meter.selected?.shutter,"1/250")
expect(Meter(iso:Int.max,sky:0).pairs.isEmpty,"Huge ISO")
expect(Meter(iso:50,sky:Int.min).pairs.isEmpty,"Bad sky")
expect((try? Meter.read("[]")) == nil,"Wrong shape")
expect((try? Meter.read("{\"lens\":-1}")) == nil,"Invalid focal length")
expect((try? Meter.read("{\"iso\":125,\"sky\":0}"))?.selected?.aperture == "f/16","Old settings")
meter.lock(.shutter)
for time in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2027-01-01T00:00:00Z"] {
    if let date = ISO8601DateFormatter().date(from:time) {
        let restored = try? Meter.read(meter.encoded(at:date))
        expectEqual(restored?.savedAt,date)
        expect(restored?.selected == meter.selected && restored?.lens == 135 && restored?.mode == .shutter,"Round trip")
    } else { expect(false,"Date fixture") }
}
for iso in Meter.films {
    for sky in Meter.skies.indices {
        let m = Meter(iso:iso,sky:sky)
        expect(m.selected != nil && m.pairs.count <= 10,"Dial bounds")
    }
}
