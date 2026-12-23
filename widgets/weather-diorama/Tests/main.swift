import Foundation

// Open-Meteo search and forecast responses, trimmed to relevant fields.
let yorkSearch = """
{"results":[
    {"id":2633352,"name":"York","latitude":53.95763,"longitude":-1.08271,
     "country":"United Kingdom","admin1":"England"},
    {"id":4562407,"name":"York","latitude":39.9626,"longitude":-76.72774,
     "country":"United States","admin1":"Pennsylvania"}
]}
"""
let yorkForecast = """
{
    "timezone":"Europe/London",
    "current":{"time":1798029000,"interval":900,"temperature_2m":11.3,
        "apparent_temperature":7.4,"relative_humidity_2m":69,"weather_code":3,
        "wind_speed_10m":19.4,"precipitation":0.00,"snowfall":0.00,"is_day":1},
    "hourly":{
        "time":[1798023600,1798027200,1798030800,1798034400,1798038000],
        "temperature_2m":[10.7,11.0,11.6,12.2,12.0],
        "apparent_temperature":[7.3,6.6,8.4,7.9,7.3],
        "relative_humidity_2m":[75,69,71,74,76],
        "weather_code":[3,3,3,3,3],"wind_speed_10m":[16.6,23.0,15.8,24.8,28.4],
        "precipitation":[0,0,0,0,0],"snowfall":[0,0,0,0,0],"is_day":[1,1,1,1,1],
        "precipitation_probability":[9,20,45,75,88],"snow_depth":[0,0,0,0,0]
    }
}
"""
let kathmanduForecast = """
{
    "timezone":"Asia/Kathmandu",
    "current":{"time":1798029000,"interval":900,"temperature_2m":12.0,
        "apparent_temperature":11.3,"relative_humidity_2m":76,"weather_code":1,
        "wind_speed_10m":1.7,"precipitation":0.00,"snowfall":0.00,"is_day":0},
    "hourly":{
        "time":[1798020900,1798024500,1798028100,1798031700,1798035300],
        "temperature_2m":[14.2,12.4,11.8,11.3,11.1],
        "apparent_temperature":[13.5,11.7,11.0,10.5,10.3],
        "relative_humidity_2m":[69,75,78,82,82],
        "weather_code":[2,2,1,2,2],"wind_speed_10m":[3.0,1.5,2.1,2.7,2.2],
        "precipitation":[0,0,0,0,0],"snowfall":[0,0,0,0,0],"is_day":[1,0,0,0,0],
        "precipitation_probability":[0,0,0,0,0],"snow_depth":[0,0,0,0,0]
    }
}
"""

// Outlook requires a full week. Keep the real hours and repeat the last
// readings at hourly intervals, including an extra hour beyond the cutoff.
func fullWeek(_ excerpt: String) throws -> Data {
    var response = try JSONSerialization.jsonObject(with: Data(excerpt.utf8)) as! [String: Any]
    var hourly = response["hourly"] as! [String: [Double]]
    let lastTime = hourly["time"]!.last!
    for (field, values) in hourly {
        let repeated = values.last!
        hourly[field] = values + (1...168).map { hour in
            field == "time" ? lastTime + Double(hour * 3600) : repeated
        }
    }
    response["hourly"] = hourly
    return try JSONSerialization.data(withJSONObject: response)
}

let towns = try Town.parse(Data(yorkSearch.utf8))
expectEqual(towns.first?.name, "York")
expectEqual(towns.first?.region, "England, United Kingdom")
expectEqual(towns.count, 2)
expectEqual(towns.last?.region, "Pennsylvania, United States")
expect(Town.searchURL(" a ") == nil, "short query")
expect(Town.searchURL(" A&B + ")?.contains("name=A%26B%20%2B&") == true,"encode reserved characters")
let emptySearch = #"{"generationtime_ms":0.050215}"#
let noTowns = try Town.parse(Data(emptySearch.utf8))
expect(noTowns.isEmpty,"empty geocoder result")
let broken = #"{"results":["#
for answer in [broken, ""] {
    let data = Data(answer.utf8)
    expect((try? Town.parse(data)) == nil, "reject broken or empty search body")
    expect((try? Outlook.parse(data)) == nil, "reject broken or empty weather body")
}
expect((try? Outlook.parse(Data(yorkForecast.utf8))) == nil, "reject a partial week")
let raw = try fullWeek(yorkForecast)
let sky = try Outlook.parse(raw)
expectEqual(sky.timezone,"Europe/London")
expectEqual(sky.current.temp,"11°")
expectEqual(sky.current.label,"Overcast")
expectEqual(sky.current.chance,20)
expectEqual(sky.current.wind_speed_10m,19.4)
expectEqual(sky.stops()[1].temperature_2m,11.6)
expectEqual(sky.stops()[1].chance,45)
expectEqual(sky.stops().count,169)
expect(sky.stops().last!.time - sky.current.time <= 604800,"seven days")
expect(sky.stops().last!.time - sky.current.time > 601200,"last hour")
expect((try? Outlook.parse(Data("{}".utf8))) == nil,"malformed response")
let state = SavedForecast(town:towns[0],forecast:sky,angle:-5)
let saved = state.json!
expect(saved.utf8.count < 512000,"storage budget")
let restored = SavedForecast.restore(saved)
expectEqual(restored.angle,-1)
expectEqual(restored.town,towns[0])
expectEqual(restored.forecast?.current.temp,"11°")
expectEqual(restored.forecast?.hours.count,sky.hours.count)
expect(SavedForecast.restore("broken").town == nil,"bad storage")
expectEqual(state.age(sky.current.time-1000),0)
expectEqual(state.ageText(sky.current.time+1800),"30 min ago")
expectEqual(state.ageText(sky.current.time+7200),"2 hr ago")

var testSky = Outlook(timezone:"America/New_York",current:sky.current,hours:sky.hours)
let iso = ISO8601DateFormatter()
func time(_ value:String)->Double { iso.date(from:value)!.timeIntervalSince1970 }
expectEqual(testSky.stamp(time("2026-03-08T06:00:00Z"),"HH:mm"),"01:00")
expectEqual(testSky.stamp(time("2026-03-08T07:00:00Z"),"HH:mm"),"03:00")
expectEqual(testSky.stamp(time("2027-01-01T00:00:00Z"),"yyyy-MM-dd"),"2026-12-31")
expectEqual(Outlook(timezone:"Asia/Kathmandu",current:sky.current,hours:[]).stamp(time("2026-12-31T18:15:00Z"),"yyyy-MM-dd HH:mm"),"2027-01-01 00:00")
var w = sky.current
w.is_day = 0
w.weather_code = 63
w.wind_speed_10m = 20
let rain = Climate.make(w,turns:1)
expect(rain.rain>0 && rain.flakes==0 && rain.dark==1,"rain at night")
w.weather_code = 75
w.cover = 0.8
w.is_day = 1
w.wind_speed_10m = 0
w.temperature_2m = -9.5
expectEqual(w.temp,"-10°")
let snow = Climate.make(w,turns:2)
expect(snow.cover==0.8 && snow.flakes==1 && snow.dark==0 && snow.rain==0,"snow in daylight")
expect(snow.speed==0 && rain.speed>0,"wind controls rotation")
var blend = snow-rain
blend.scale(by:0.5)
expectEqual((rain+blend).rotation,1.5)
expectEqual((rain+blend).dark,0.5)
let rotor = Rotor()
let initial = rotor.position(1,0)
expectEqual(rotor.position(1.1,0),initial)
expect(rotor.position(1.2,rain.speed)>initial,"wind rotates blades")
expectEqual(Scrubber.index(-5,520,169),0)
expectEqual(Scrubber.index(260,520,169),84)
expectEqual(Scrubber.index(990,520,169),168)
expectEqual(Scrubber.index(23,0,0),0)

for (date,expected) in [("2026-03-07T17:00:00Z",23),("2026-10-31T16:00:00Z",25)] {
    let hours = (0...168).map { i in
        var hour = sky.current
        hour.time = time(date)+Double(i*3600)
        return hour
    }
    let slots = testSky.daySlots(hours)
    expectEqual(slots.count,7)
    expectEqual(slots[1],expected)
    expectEqual(testSky.stamp(hours[slots[6]].time,"HH:mm"),"12:00")
}
var payload = try JSONSerialization.jsonObject(with:raw) as! [String:Any]
var fields = payload["hourly"] as! [String:[Any]]
let size = fields["time"]!.count
fields["snow_depth"] = Array(repeating:NSNull(),count:size)
fields["snowfall"] = Array(repeating:0,count:size)
fields["temperature_2m"] = Array(repeating:10,count:size)
fields["snowfall"]![0] = 2
fields["snowfall"]![1] = 2
fields["temperature_2m"]![0] = -3
fields["temperature_2m"]![1] = -2
fields["precipitation_probability"] = []
payload["hourly"] = fields
let drifts = try Outlook.parse(JSONSerialization.data(withJSONObject:payload))
expectEqual(drifts.hours[0].cover,0.4)
expectEqual(drifts.hours[1].cover,0.8)
expectEqual(drifts.hours[6].cover,0)
expect(drifts.current.chance == nil,"missing probability")
fields["time"] = [0,1]
payload["hourly"] = fields
let truncated = try JSONSerialization.data(withJSONObject:payload)
expect((try? Outlook.parse(truncated)) == nil,"reject incomplete time axis")
let offsetSky = try Outlook.parse(fullWeek(kathmanduForecast))
expectEqual(offsetSky.timezone,"Asia/Kathmandu")
expectEqual(offsetSky.stops()[1].time,1798031700)
expectEqual(offsetSky.stamp(offsetSky.stops()[1].time,"mm"),"00")
expectEqual(offsetSky.stops().count,169)
expectEqual(offsetSky.current.temp,"12°")
expect(offsetSky.current.night,"Kathmandu after dark")
