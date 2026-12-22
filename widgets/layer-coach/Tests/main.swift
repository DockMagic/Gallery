import Foundation
let decoder = JSONDecoder()
let cities = try! decoder.decode(Results.self,from:sample("city.json")).results!
expectEqual(cities[0].name,"Paris")
expect(cities[0].label != cities[1].label,"Distinguish duplicate names")
expect(City.search(" São & Co+ ").contains("S%C3%A3o%20%26%20Co%2B"),"Encode city")
expect((try! decoder.decode(Results.self,from:Data("{}".utf8))).results == nil,"Empty search")
let raw = sample("day.json")
func parse(_ data:Data)throws -> Snapshot {
    try decoder.decode(Forecast.self,from:data).snapshot(cities[0])
}
let day = try! parse(raw)
expectEqual(day.now.degrees,"9°")
expectEqual(day.slots.map{$0.temp},[8,9.4,7.5])
expectEqual(day.slots.map{$0.day},[false,true,false])
expectEqual(day.slots[0].feels,4.7)
let source = String(decoding:raw,as:UTF8.self)
func changed(_ before:String,_ after:String)->Snapshot? {
    try? parse(Data(source.replacingOccurrences(of:before,with:after).utf8))
}
expect(changed("T08:00","T09:00") == nil,"Missing slot")
expect(changed("2026-12-22T19","2026-12-23T19") == nil,"Wrong date")
expect(changed("9.4,9.5","null,9.5") == nil,"Missing value")
expect(changed("2026-12-22","2028-02-29") != nil,"Leap day")
expect((try? parse(Data())) == nil,"Malformed JSON")
var saved = day
saved.fetched = ISO8601DateFormatter().date(from:"2026-12-22T22:45:00Z")!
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
let night = Snapshot(city:cities[0],time:"2026-12-22T20:00",now:reading(22),slots:day.slots)
expectEqual(night.tip(0),"Take sunglasses for the sunshine.")
expect(Snapshot.demo.tip(0).contains("later"),"Evening change")
expect(reading(3).outfit(0).pieces == [.top(2), .scarf, .hat], "Winter placement order")
expect(reading(7).outfit(0).pieces == [.top(2), .scarf, .shades], "Cold sunny placement order")
expect(reading(23).outfit(0).pieces == [.top(0), .shades], "Summer placement order")
expect(Snapshot.demo.now.outfit(0).pieces == [.top(1)], "Sweater only")
