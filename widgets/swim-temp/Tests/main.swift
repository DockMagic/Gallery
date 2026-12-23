import Foundation

let report = demo(nil)
var club = Club(query:"São + Beach", nice:14, lovely:21, report:report)
expectEqual(club.mood(13.99), "Brr")
expectEqual(club.mood(14), "Nice")
expectEqual(club.mood(21), "Lovely")
expectEqual(Club.read("bad data").nice, 16)
expectEqual(Club.read(#"{"query":"test","nice":21,"lovely":21}"#).query, "")
let week = report.week(report.fetched)
expectEqual(week.map{$0.0}, ["Sun","Mon","Tue","Today","Thu","Fri","Sat"])
expectEqual(week[3].1, report.days["2026-07-01"])
let payload = #"{"latitude":50.82,"longitude":-0.14,"current":{"sea_surface_temperature":18.5,"wave_height":null},"hourly":{"time":["2026-07-01T11:00","2026-07-01T12:00","2026-07-02T12:00"],"sea_surface_temperature":[12,18,null]}}"#
do {
    let marine = try JSONDecoder().decode(Marine.self, from:Data(payload.utf8))
    expect(marine.nearby(report.town), "nearby marine point")
    expectEqual(marine.noon, ["2026-07-01":18.0])
    expect(marine.current.wave_height == nil, "missing wave height")
    let saved = try club.json()
    let restored = Club.read(saved)
    expectEqual(restored.query, club.query)
    expectEqual(restored.lovely, 21)
    expect(restored.report?.days == report.days, "weekly temperatures round trip")
    club.report = Report(town:report.town, water:18, air:nil, waves:.infinity, days:[:], fetched:report.fetched)
    do {
        _ = try club.json()
        expect(false, "invalid report must fail encoding")
    } catch is EncodingError {}
    club.report = nil
    let recovered = try club.json()
    expectEqual(Club.read(recovered).nice, 14)
} catch {
    expect(false, "Unexpected error \(error)")
}
