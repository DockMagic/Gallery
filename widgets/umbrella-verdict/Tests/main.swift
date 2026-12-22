import Foundation
let cities = try City.parse(sample("city.json"))
expectEqual(cities.count,3)
expectEqual(cities[0].name,"Paris")
expectEqual(cities[1].admin1,"Texas")
expectEqual(try City.parse(Data("{}".utf8)).count,0)
expect(City.query(" A&B + ").contains("A%26B%20%2B&"),"encoded query")
let date = Date(timeIntervalSince1970:1797951600)
let f = try Forecast.parse(sample("rain.json"),now:date)
expectEqual(f.start,date)
expectEqual(f.values.count,12)
expectEqual(cities[0].time(f.hour(9)),"01:00")
let saved = Saved(city:cities[0],forecast:f,draft:"München")
let restored = Saved.read(saved.encoded)
expectEqual(restored.draft,saved.draft)
expectEqual(restored.city?.timezone,cities[0].timezone)
expectEqual(restored.forecast?.values,f.values)
expectEqual(restored.forecast?.fetched,date)
expect(Saved.read("broken").city == nil,"broken storage")
expect(Saved.read(nil).forecast == nil,"first use")
func series(_ values:[Int?],gap:Int=0) throws -> Forecast {
    let times = (0..<values.count).map { $0*3600 + ($0 == 3 ? gap : 0) }
    let data = try JSONSerialization.data(withJSONObject:["hourly":["time":times,"precipitation_probability":values] as [String:Any]])
    return try Forecast.parse(data,now:Date(timeIntervalSince1970:3599))
}
var a:[Int?] = Array(repeating:39,count:14)
a[0] = 100
a[13] = 100
let dry = try series(a)
expect(dry.onset == nil,"past and thirteenth excluded")
a[12] = 40
let late = try series(a)
expectEqual(late.onset,11)
a[1] = 40
a[2] = 99
let early = try series(a)
expectEqual(early.onset,0)
expect((try? series(a,gap:1)) == nil,"gap")
expect((try? series([1,2])) == nil,"short")
for bad:Int? in [nil,-1,101] {
    a[3] = bad
    expect((try? series(a)) == nil,"missing or invalid")
}
let iso = ISO8601DateFormatter()
let dst = iso.date(from:"2026-03-29T00:00:00Z")!
expectEqual(cities[0].time(dst),"01:00")
expectEqual(cities[0].time(dst.addingTimeInterval(3600)),"03:00")
expectEqual(Opening(phase:0).spread,0)
expectEqual(Opening(phase:1).spread,1)
expect(Opening(phase:0.24).spread > 1,"spring overshoot")
for (u,hit) in Opening.impacts {
    let impact = Opening(phase:hit)
    let edge = 69-13*impact.spread
    let point = impact.drop(u,hit:hit)!.point
    expect(abs(point.y+4-(edge-3*u*(1-u)*(edge+8))) < 0.001,"touches canopy")
    expect(Opening(phase:hit-0.08).drop(u,hit:hit)!.point.y < point.y,"fall")
    expect(Opening(phase:hit+0.12).drop(u,hit:hit)!.point.y < point.y,"bounce")
    expect(Opening(phase:0).drop(u,hit:hit) == nil,"quiet before")
    expect(Opening(phase:1).drop(u,hit:hit) == nil,"quiet after")
}
