import Foundation

// Trimmed Open-Meteo responses for Paris and a search with no matches.
let cityJSON = """
{"results":[
  {"id":2988507,"name":"Paris","latitude":48.85341,"longitude":2.3488,
   "timezone":"Europe/Paris","country":"France","admin1":"Île-de-France Region"},
  {"id":4717560,"name":"Paris","latitude":33.66094,"longitude":-95.55551,
   "timezone":"America/Chicago","country":"United States","admin1":"Texas"}
]}
"""
let noMatchesJSON = #"{"generationtime_ms":0.489373}"#
let cities = try City.parse(Data(cityJSON.utf8))
expectEqual(cities.count,2)
expectEqual(cities[0].name,"Paris")
expectEqual(cities[1].admin1,"Texas")
expectEqual(try City.parse(Data(noMatchesJSON.utf8)).count,0)
expectEqual(try City.parse(Data("{}".utf8)).count,0)
expect(City.query(" A&B + ").contains("A%26B%20%2B&"),"encoded query")
// Keep twelve interval ends, the minimum for a complete forecast.
let rainJSON = """
{"hourly":{
  "time":[1798027200,1798030800,1798034400,1798038000,1798041600,1798045200,
          1798048800,1798052400,1798056000,1798059600,1798063200,1798066800],
  "precipitation_probability":[3,0,0,0,0,0,0,0,0,0,0,0]
}}
"""
let date = Date(timeIntervalSince1970:1798023600)
let f = try Forecast.parse(Data(rainJSON.utf8),now:date)
expectEqual(f.start,date)
expectEqual(f.values,[3,0,0,0,0,0,0,0,0,0,0,0])
expectEqual(cities[0].time(f.hour(9)),"21:00")
expectEqual(cities[0].time(f.hour(12)),"00:00")

for body in ["{", ""] {
    let data = Data(body.utf8)
    expect((try? City.parse(data)) == nil,"reject invalid city response")
    expect((try? Forecast.parse(data,now:date)) == nil,"reject invalid forecast response")
}
let emptyHours = #"{"hourly":{"time":[],"precipitation_probability":[]}}"#
expect((try? Forecast.parse(Data(emptyHours.utf8),now:date)) == nil,"reject empty hours")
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

expectEqual(InkDrop.height(0),19)
expectEqual(InkDrop.height(100),48)
expect((1...100).allSatisfy { InkDrop.height($0) > InkDrop.height($0-1) },"larger drops for higher odds")
