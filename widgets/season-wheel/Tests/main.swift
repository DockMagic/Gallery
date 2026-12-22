import Foundation
let iso = ISO8601DateFormatter()
for (q,stamp) in ["03-20T14:46","06-21T08:24","09-23T00:05","12-21T20:50"].enumerated() {
    let date = Solar.turn(2026,q)
    expect(abs(date.timeIntervalSince(iso.date(from:"2026-"+stamp+":00Z")!)) < 120,"UTC event")
    expectEqual(Solar(date,45).season,q)
    expectEqual(Solar(date,-45).season,(q+2)%4)
    expectEqual(Solar(date.addingTimeInterval(-1),45).countdown,"1 min")
    expectEqual(Solar(date,45).fraction,0)
}
for stamp in ["2024-02-29","2026-01-01","2026-12-31"] {
    let winter = Solar(iso.date(from:stamp+"T12:00:00Z")!,45)
    expectEqual(winter.season,3)
    expectEqual(winter.week.count,8)
    expect(winter.fraction >= 0 && winter.fraction < 1,"wrap")
}
let june = Solar.turn(2026,1)
expectEqual(Solar.daylight(june,90),1440)
expectEqual(Solar.daylight(june,-90),0)
expect(abs(Solar.daylight(june,45)-937)<3,"45 north")
expect(abs(Solar.daylight(june,0)-727)<2,"equator")
for lat in [-90.0,-38,0,45,90] { expectEqual(Latitude.read(String(lat)),lat) }
for invalid in ["nan","","bad","-91","91"] { expectEqual(Latitude.read(invalid),45) }
expectEqual(Latitude.read(nil),45)

// The live face must work immediately, even before a saved latitude arrives.
let firstDate = iso.date(from:"2026-12-23T01:00:00Z")!
let firstFace = snapshot(nil, firstDate, false, Latitude.read(nil))
expectEqual(firstFace.date, firstDate)
expectEqual(firstFace.latitude, 45)
expectEqual(firstFace.name, "Winter")
expectEqual(firstFace.next, Solar.turn(2027, 0))
expectEqual(firstFace.event, "Spring equinox")
let restored = snapshot(nil, firstDate, false, Latitude.read("-38"))
expectEqual(restored.name, "Summer")
expectEqual(restored.next, firstFace.next)
expectEqual(restored.event, "Autumn equinox")
expectEqual(restored.week.count, 8)
