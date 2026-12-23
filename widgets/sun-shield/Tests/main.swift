import Foundation
let decoder=JSONDecoder()
// Open-Meteo Miami responses, trimmed to one match and the daylight hours
// needed to validate both sides of local midnight.
let cityJSON = """
{"results":[{"name":"Miami","latitude":25.77427,"longitude":-80.19366,
             "country_code":"US","admin1":"Florida"}]}
"""
let forecastJSON = """
{
  "timezone":"America/New_York",
  "hourly":{
    "time":[1798030800,1798034400,1798038000,1798041600,1798045200,
            1798048800,1798052400,1798056000,1798059600,1798063200,
            1798117200,1798120800,1798124400,1798128000,1798131600,
            1798135200,1798138800,1798142400,1798146000,1798149600],
    "uv_index":[0.25,1.30,2.70,3.65,2.90,3.50,4.55,3.50,2.20,0.85,
                0.25,1.30,2.70,4.05,4.90,5.15,4.70,3.65,2.25,0.90]
  },
  "daily":{"time":[1798002000,1798088400],"sunrise":[1798027445,1798113872],
           "sunset":[1798065358,1798151790]}
}
"""
let brokenJSON = #"{"results":["#
for body in [brokenJSON, ""] {
    let bytes = Data(body.utf8)
    expect((try? decoder.decode(Matches.self, from: bytes)) == nil, "Reject broken or empty city response")
    expect((try? decoder.decode(Forecast.self, from: bytes)) == nil, "Reject broken or empty forecast")
}
let emptyJSON = #"{"timezone":"America/New_York","hourly":{"time":[],"uv_index":[]},"daily":{"time":[],"sunrise":[],"sunset":[]}}"#
let emptyForecast = try! decoder.decode(Forecast.self, from: Data(emptyJSON.utf8))
let places = try! decoder.decode(Matches.self, from: Data(cityJSON.utf8)).results!
expectEqual(places.first?.label, "Miami, Florida, US")
expectEqual(places.first?.name,"Miami")
expect(places[0].url.contains("longitude=-80.19366"),"longitude")
expect(Place.search(" São & A ").contains("%20%26%20"),"escape query")
expect((try! decoder.decode(Matches.self,from:Data("{}".utf8))).results == nil,"no city")
let forecast=try! decoder.decode(Forecast.self,from:Data(forecastJSON.utf8))
let start=Date(timeIntervalSince1970:1798002000)
expect(emptyForecast.day(start) == nil, "Empty arrays give no forecast")
let day=forecast.day(start)!
expectEqual(day.clock(day.rise),"07:04")
expectEqual(day.clock(day.set),"17:35")
expectEqual(day.peak.v,4.55)
expectEqual(day.clock(day.peak.t),"14:00")
expectEqual(day.uv(day.rise),0)
expectEqual(day.uv(day.set+1),0)
expect(abs(day.uv(day.peak.t+1800)-4.025)<0.001,"linear interpolation")
expectEqual(forecast.day(start.addingTimeInterval(86399))?.rise,day.rise)
expectEqual(forecast.day(start.addingTimeInterval(86400))?.rise,1798113872)
expect(forecast.day(start.addingTimeInterval(-1)) == nil,"expired")
expectEqual((0...12).map(level),[0,0,0,1,1,1,2,2,3,3,3,4,4])
let bad=Forecast(timezone:forecast.timezone,hourly:.init(time:[1],uv_index:[]),daily:forecast.daily)
expect(bad.day(start)==nil,"truncated")
var state=ShieldState(draft:"São",place:places[0],forecast:forecast,fetched:start,skin:5,applied:start)
let saved=ShieldState.restore(state.json)
expectEqual(saved.forecast?.day(start)?.peak.v,4.55)
expectEqual(saved.place?.label,places[0].label)
expectEqual(saved.draft,"São")
expectEqual(saved.skin,5)
expectEqual(saved.remaining(start),120)
expectEqual(saved.remaining(start.addingTimeInterval(7199)),1)
expectEqual(saved.remaining(start.addingTimeInterval(7200)),0)
expectEqual(saved.remaining(start.addingTimeInterval(9000)),0)
expect(saved.remaining(start.addingTimeInterval(-1))==nil,"clock moved back")
state.skin=6
expect(ShieldState.restore(state.json).skin==nil,"invalid swatch")
expect(ShieldState.restore("bad").place==nil,"broken storage")
expectEqual((0..<6).map{Exposure(skin:$0,uv:10).interval},[13,16,20,30,40,66])
expectEqual(Exposure(skin:2,uv:5).burn,40)
expectEqual(Exposure(skin:2,uv:1).interval,120)
expectEqual(Exposure(skin:2,uv:0.001).label,"6+ hours")
expect(Exposure(skin:nil,uv:10).burn == nil,"no type")
expect(Exposure(skin:6,uv:10).burn == nil,"bad type")
for uv in [0.0,-1,.nan,.infinity] {
    expect(Exposure(skin:1,uv:uv).burn == nil,"unusable UV")
    expectEqual(saved.remaining(start,uv:uv),120)
}
expectEqual(saved.remaining(start.addingTimeInterval(300),uv:10),61)
expectEqual(saved.remaining(start.addingTimeInterval(3960),uv:10),0)
expectEqual(saved.remaining(start.addingTimeInterval(300),uv:1),115)

var reminderState = ShieldState(skin: 2)
let later = start.addingTimeInterval(300)
expectEqual(reminderState.reminder(start, uv: 9), "Reapply every ~22 min")
expectEqual(reminderState.reminder(later, uv: 9), "Reapply every ~22 min")
expectEqual(reminderState.reminder(start, uv: 0), "No reminder at UV 0")
reminderState.applied = start
expectEqual(reminderState.reminder(later, uv: 9), "Reapply in ~17 min")
expectEqual(reminderState.reminder(later, uv: 0), "No reminder at UV 0")
expectEqual(reminderState.reminder(later, uv: nil), "Reapply in ~115 min")
let night = Date(timeIntervalSince1970: day.set + 1)
expectEqual(reminderState.reminder(night, uv: day.uv(day.set + 1)), "No reminder at UV 0")
expectEqual(reminderState.reminder(night, uv: 9), "Reapply now")
