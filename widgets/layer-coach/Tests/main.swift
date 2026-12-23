import Foundation
let decoder = JSONDecoder()
// Open-Meteo search and forecast responses trimmed to two cities and three local hours.
let cityJSON = """
{"results":[
    {"id":2988507,"name":"Paris","latitude":48.85341,"longitude":2.3488,"country_code":"FR","admin1":"Île-de-France Region"},
    {"id":4717560,"name":"Paris","latitude":33.66094,"longitude":-95.55551,"country_code":"US","admin1":"Texas"}
]}
"""
let emptySearch = #"{"generationtime_ms":0.040667}"#
let source = """
{
    "timezone":"Europe/Paris",
    "current":{"time":"2026-12-23T13:15","interval":900,"temperature_2m":9.2,
               "apparent_temperature":6.3,"weather_code":3,"is_day":1},
    "hourly":{
        "time":["2026-12-23T08:00","2026-12-23T14:00","2026-12-23T19:00"],
        "temperature_2m":[6.4,9.7,9.5],
        "apparent_temperature":[3.9,6.9,7.5],
        "weather_code":[3,3,3],
        "is_day":[0,1,0]
    }
}
"""
let cities = try! decoder.decode(Results.self,from:Data(cityJSON.utf8)).results!
expectEqual(cities.count,2)
expectEqual(cities[0].name,"Paris")
expect(cities[0].label != cities[1].label,"Distinguish duplicate names")
expect(City.search(" São & Co+ ").contains("S%C3%A3o%20%26%20Co%2B"),"Encode city")
expect((try! decoder.decode(Results.self,from:Data(emptySearch.utf8))).results == nil,"Empty search")

func parse(_ data:Data)throws -> Snapshot {
    try decoder.decode(Forecast.self,from:data).snapshot(cities[0])
}
let day = try! parse(Data(source.utf8))
expectEqual(day.now.degrees,"9°")
expectEqual(day.slots.map{$0.temp},[6.4,9.7,9.5])
expectEqual(day.slots.map{$0.day},[false,true,false])
expectEqual(day.slots.map{$0.feels},[3.9,6.9,7.5])
expectEqual(day.now.feels,6.3)

func changed(_ before:String,_ after:String)->Snapshot? {
    try? parse(Data(source.replacingOccurrences(of:before,with:after).utf8))
}
expect(changed("T08:00","T09:00") == nil,"Missing slot")
expect(changed("2026-12-23T19","2026-12-24T19") == nil,"Wrong date")
expect(changed("9.7,9.5","null,9.5") == nil,"Missing value")
expect(changed("2026-12-23","2028-02-29") != nil,"Leap day")
let broken = #"{"current":"#
expect((try? parse(Data(broken.utf8))) == nil,"Truncated forecast JSON")
expect((try? parse(Data())) == nil,"Empty forecast body")
expect((try? decoder.decode(Results.self,from:Data(broken.utf8))) == nil,"Truncated search JSON")
expect((try? decoder.decode(Results.self,from:Data())) == nil,"Empty search body")
var saved = day
saved.fetched = ISO8601DateFormatter().date(from:"2026-12-23T22:45:00Z")!
expect(!saved.stale(at:saved.fetched),"Paris before midnight")
expect(saved.stale(at:saved.fetched.addingTimeInterval(900)),"Paris new day")
expect(saved.stale(at:saved.fetched.addingTimeInterval(4400)),"Expired")
let restored = Preferences.restore(Preferences(draft:"München",bias:-0.6,city:cities[0],data:saved).encoded)
expectEqual(restored.draft,"München")
expectEqual(restored.bias,-0.6)
expectEqual(restored.data?.time,day.time)
expect(Preferences.restore("broken").city == nil,"Bad storage")
expectEqual(Preferences.restore(Preferences(bias:9).encoded).bias,1)
func reading(_ t:Double)->Reading { Reading(temp:t,feels:t,code:0,day:true) }
expectEqual(reading(-2.5).degrees,"-3°")
expectEqual([11,12,20,21].map{reading($0).outfit(0).layer},[2,1,1,0])
expect(reading(4).outfit(0).hat && reading(8).outfit(0).scarf,"Cold accessories")
expect(reading(22).outfit(0).shades && !Reading(temp:22,feels:22,code:0,day:false).outfit(0).shades,"Daylight")
expectEqual([-1,0,1].map{reading(16).outfit($0).layer},[2,1,0])
let night = Snapshot(city:cities[0],time:"2026-12-23T20:00",now:reading(22),slots:day.slots)
expectEqual(night.tip(0),"Take sunglasses for the sunshine.")
expect(Snapshot.demo.tip(0).contains("later"),"Evening change")
expect(reading(3).outfit(0).pieces == [.top(2), .scarf, .hat], "Winter placement order")
expect(reading(7).outfit(0).pieces == [.top(2), .scarf, .shades], "Cold sunny placement order")
expect(reading(23).outfit(0).pieces == [.top(0), .shades], "Summer placement order")
expect(Snapshot.demo.now.outfit(0).pieces == [.top(1)], "Sweater only")
