import Foundation

let towns = try Town.parse(sample("towns.json"))
expectEqual(towns.first?.name, "York")
expectEqual(towns.first?.region, "England, United Kingdom")
expectEqual(towns.count, 6)
expect(Town.searchURL(" a ") == nil, "short query")
expect(Town.searchURL(" A&B + ")?.contains("name=A%26B%20%2B&") == true,"encode reserved characters")
let noTowns = try Town.parse(Data("{}".utf8))
expect(noTowns.isEmpty,"empty geocoder result")
let raw = sample("sky.json")
let sky = try Outlook.parse(raw)
expectEqual(sky.timezone,"Europe/London")
expectEqual(sky.current.temp,"5°")
expectEqual(sky.current.label,"Overcast")
expectEqual(sky.current.chance,0)
expectEqual(sky.current.wind_speed_10m,8.3)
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
expectEqual(restored.forecast?.current.temp,"5°")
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
let offsetSky = try Outlook.parse(sample("offset.json"))
expectEqual(offsetSky.timezone,"Asia/Kathmandu")
expectEqual(offsetSky.stamp(offsetSky.stops()[1].time,"mm"),"00")
expectEqual(offsetSky.stops().count,169)
expectEqual(offsetSky.current.temp,"9°")
