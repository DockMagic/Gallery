import Foundation
let cities = try! JSONDecoder().decode(Matches.self,from:sample("city.json")).results!
expectEqual(cities.first?.name,"Paris")
expectEqual(cities.first?.country,"France")
expect(cities[1].region.contains("Texas"),"disambiguates cities")
expect(City.search("  Đà & +? ").contains("%26%20%2B%3F&count"),"encoded query")
expectEqual(try! JSONDecoder().decode(Matches.self,from:Data("{}".utf8)).results?.count,nil)
let raw = sample("weather.json")
let fc = try! Forecast.parse(raw)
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
var obj = try! JSONSerialization.jsonObject(with:raw) as! [String:Any]
var hourly = obj["hourly"] as! [String:Any]
hourly["precipitation_probability"] = Array(repeating:NSNull(),count:26)
obj["hourly"] = hourly
let nullable = try! Forecast.parse(JSONSerialization.data(withJSONObject:obj))
expectEqual(nullable.hours[1].rain,nil)
hourly["time"] = [0,1]
obj["hourly"] = hourly
expect((try? Forecast.parse(JSONSerialization.data(withJSONObject:obj))) == nil,"short forecast")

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
