import Foundation
// Paris search results, trimmed to the fields used here.
let cityJSON = """
{"results":[
  {"id":2988507,"name":"Paris","latitude":48.85341,"longitude":2.3488,"country":"France"},
  {"id":4717560,"name":"Paris","latitude":33.66094,"longitude":-95.55551,"admin1":"Texas","country":"United States"}
]}
"""
let decoder = JSONDecoder()
let cities = try decoder.decode(Matches.self, from: Data(cityJSON.utf8)).results ?? []
expectEqual(cities.count, 2)
expectEqual(cities.first?.name,"Paris")
expectEqual(cities.first?.country,"France")
expect(cities.last?.region.contains("Texas") == true,"disambiguates cities")
expect(City.search("  Đà & +? ").contains("%26%20%2B%3F&count"),"encoded query")
let broken = Data(#"{"results":["#.utf8)
let empty = Data("{}".utf8)
expect((try? decoder.decode(Matches.self, from: broken)) == nil, "malformed city response")
let noMatches = try decoder.decode(Matches.self, from: empty)
expectEqual(noMatches.results?.count, nil)

// Reconstructed from the Open-Meteo values recorded in the original Paris tests.
// Unrecorded hourly metrics are represented as null.
let weatherJSON = """
{
  "timezone":"Europe/Paris",
  "current":{"time":1797953400,"temperature_2m":9.1,"apparent_temperature":5.5,"wind_speed_10m":13.5},
  "hourly":{"time":[1797955200],"temperature_2m":[8.8],
            "apparent_temperature":[null],"wind_speed_10m":[null],"precipitation_probability":[null]}
}
"""
expect((try? Forecast.parse(broken)) == nil, "malformed forecast")
expect((try? Forecast.parse(empty)) == nil, "empty forecast object")

let short = Data(weatherJSON.utf8)
let decoded = try decoder.decode(Forecast.Response.self, from: short)
expectEqual(decoded.hourly.temperature_2m.count, 1)
expect((try? Forecast.parse(short)) == nil, "one hour cannot fill a day")

// Extend the excerpt with synthetic hours for the full-day parser.
let obj = try JSONSerialization.jsonObject(with: short) as! [String:Any]
var hourly = obj["hourly"] as! [String:Any]
let firstTime = decoded.hourly.time[0]
let firstTemp = decoded.hourly.temperature_2m[0]!
func response(_ columns: [String:Any]) throws -> Data {
    var body = obj
    body["hourly"] = columns
    return try JSONSerialization.data(withJSONObject: body)
}

// Include an elapsed hour to exercise selection of the first future hour.
hourly["time"] = (-1..<24).map { firstTime + Double($0) * 3600 }
hourly["temperature_2m"] = [9.0] + Array(repeating: firstTemp, count: 24)
hourly["apparent_temperature"] = Array(repeating: 5.0, count: 25)
hourly["wind_speed_10m"] = Array(repeating: 12.0, count: 25)
hourly["precipitation_probability"] = Array(14...38)
let fc = try Forecast.parse(response(hourly))
expectEqual(fc.hours[0].rain, 15)
expectEqual(fc.hours[1].feels, 5.0)
expectEqual(fc.hours[1].wind, 12.0)
expectEqual(fc.hours.last?.rain, 38)
expectEqual(fc.hours.count,25)
expectEqual(fc.hours[0].temp,9.1)
expectEqual(fc.hours[0].feels,5.5)
expectEqual(fc.hours[0].wind,13.5)
expectEqual(fc.hours[1].temp,8.8)
expectEqual(fc.hours[24].time,1798038000)
expectEqual(fc.hours[0].label(fc.zone,format:"yyyy-MM-dd HH:mm"),"2026-12-22 16:30")
expectEqual(fc.hours[24].label(fc.zone,format:"yyyy-MM-dd HH:mm"),"2026-12-23 16:00")
func clock(_ time:Double) -> String {
    Reading(time:time,temp:0,feels:nil,wind:nil,rain:nil).label(TimeZone(identifier:"America/New_York")!,format:"HH:mm")
}
expectEqual(clock(1710050400),"01:00")
expectEqual(clock(1710054000),"03:00")
expectEqual(degrees(-40,true),"-40°")
expectEqual(degrees(0,true),"32°")
expectEqual(degrees(37.5,true),"100°")
expectEqual(degrees(-0.5,false),"-1°")
expectEqual(hourPosition(-8,width:418),0)
expectEqual(hourPosition(209,width:418),12)
expectEqual(hourPosition(999,width:418),24)
let prefs = Preferences(city:cities[0],fahrenheit:true,query:"Đà Nẵng",forecast:fc)
let back = Preferences.restore(prefs.json)
expectEqual(back.query,prefs.query)
expectEqual(back.city?.id,cities[0].id)
expect(back.fahrenheit,"units saved")
expectEqual(back.forecast?.hours.last?.rain,fc.hours.last?.rain)
expectEqual(Preferences.restore("bad").city?.name,nil)
expect((try? Forecast.parse(Data())) == nil,"empty response")
hourly["precipitation_probability"] = Array(repeating: NSNull(), count: 25)
let nullable = try Forecast.parse(response(hourly))
expectEqual(nullable.hours[1].rain, nil)
hourly["time"] = [0, 1]
expect((try? Forecast.parse(response(hourly))) == nil, "mismatched hourly columns")

func motion(_ phase:Double,_ lift:Double = 0,_ center:Double = 0,skip:Bool = false,reduced:Bool = false) -> FabricMotion {
    FabricMotion(phase:phase,lift:lift,center:center,skipOpening:skip,reduced:reduced)
}
expectEqual(motion(0).reveal,0)
expect(motion(0.2).reveal < motion(0.5).reveal && motion(0.5).reveal < 1,"progressive reveal")
expect(abs(motion(0.5).ripple(at:0.2)) > 0.5,"opening wave")
expectEqual(motion(1).reveal,1)
expectEqual(motion(1).ripple(at:0.2),0)
expectEqual(motion(0.2,1,0.6,skip:true).reveal,1)
for u in [0.0,0.25,0.5,0.75,1.0] {
    let drag = motion(1,1,u)
    expect(abs(drag.ripple(at:u)) > 0.7,"wave follows selection")
    expect(abs(drag.ripple(at:u < 0.5 ? 1 : 0)) < 0.001,"far end stays still")
    expectEqual(motion(1,0.5,u).ripple(at:u),drag.ripple(at:u)*0.5)
    expectEqual(motion(1,0,u).ripple(at:u),0)
    expectEqual(motion(0.2,1,u,reduced:true).ripple(at:u),0)
    expectEqual(motion(0.2,1,u,reduced:true).reveal,1)
}
