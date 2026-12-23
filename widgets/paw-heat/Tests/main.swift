import Foundation

let places = #"{"results":[{"name":"Madrid","country":"Spain","latitude":40.4165,"longitude":-3.70256},{"name":"Impossible","latitude":123,"longitude":0}]}"#
let matches = try Town.matches(places)
expect(matches.count == 1 && matches.first?.label == "Madrid, Spain","ignore impossible coordinates")
let none = try Town.matches("{}")
expect(none.isEmpty,"no search results")
expect(Town.search("\n A ") == nil,"blank or one letter query")
expect(Town.search("A&B")?.contains("A%26B") == true,"escape reserved characters")
expect(Town.search(String(repeating:"X",count:9000)) == nil,"huge query")
expect(Town.search("Đà Nẵng") != nil,"Unicode town")
let data = #"{"timezone":"UTC","hourly":{"time":[1735686000,1735689600,1735693200,1735696800,1735700400],"temperature_2m":[26,25,24.9,19,17],"shortwave_radiation":[0,650,500,530,0],"is_day":[1,1,1,0,0]}}"#
let f = try Forecast.parse(data)
// Jan 1, 2025 at 00:00 UTC is 1735689600 Unix seconds.
let midnight = Date(timeIntervalSince1970:1735689600)
let eve = midnight.addingTimeInterval(-60)
let today = f.day(eve)
let tomorrow = f.day(eve,offset:1)
expect(today.count == 1 && tomorrow.count == 3,"year boundary in forecast zone")
expect(today.first?.contains(eve) == true && today.first?.contains(midnight) == false,"half open current hour")
expect(tomorrow.first?.date == midnight && f.clock(midnight) == "00:00","midnight belongs to next day")
expect(today.first?.sun == 650 && tomorrow.first?.sun == 500,"mean ending at 01:00 belongs to midnight interval")
expect(tomorrow.first?.temperature == "25°C" && tomorrow.dropFirst().first?.temperature == "24.9°C","display one decimal only where needed")
let rules = Limits()
func hour(_ t:Double,_ light:Double) -> Hour {
    Hour(date:midnight,air:t,sun:light,daylight:true)
}
expect(rules.careful(hour(25,500)),"inclusive air and radiation thresholds")
expect(!rules.careful(hour(24.9,800)),"bright below threshold")
expect(!rules.careful(hour(35,499)),"hot but below sun threshold")
expect(Limits(air:21,sun:300).careful(hour(22,330)),"custom thresholds")
if let current = today.first {
    expect(rules.cooler(than:current,in:f.hours)?.date == midnight.addingTimeInterval(3600),"skip cooler but still Careful hour across midnight")
}
expect(rules.cooler(than:hour(19,0),in:f.hours) == nil,"equal temperature does not count as cooler")
expect(rules.cooler(than:hour(40,1000),in:[]) == nil,"empty forecast")
expect((try? Forecast.parse("bad")) == nil,"invalid JSON")
expect((try? Forecast.parse(data.replacingOccurrences(of:"UTC",with:"Mars/Bad"))) == nil,"invalid timezone")
expect((try? Forecast.parse(data.replacingOccurrences(of:"26,25",with:"25"))) == nil,"mismatched arrays")
expect((try? Forecast.parse(data.replacingOccurrences(of:"26,25",with:"1e99,null")))?.hours.count == 2,"missing and huge air readings excluded")
expect((try? Forecast.parse(data.replacingOccurrences(of:"650",with:"-1")))?.hours.count == 3,"negative sunlight excluded")
expect((try? Forecast.parse(data.replacingOccurrences(of:"1735689600",with:"1735686000"))) == nil,"duplicate hour rejected")
let madrid = try Forecast.parse(data.replacingOccurrences(of:"UTC",with:"Europe/Madrid"))
expect(madrid.clock(midnight) == "01:00","Madrid UTC plus one in January")
let iso = ISO8601DateFormatter()
if let spring = iso.date(from:"2025-03-30T01:00:00Z"), let fall = iso.date(from:"2025-10-26T01:00:00Z") {
    expect(madrid.clock(spring.addingTimeInterval(-3600)) == "01:00" && madrid.clock(spring) == "03:00","spring clock jump")
    expect(madrid.clock(fall.addingTimeInterval(-3600)) == "02:00" && madrid.clock(fall) == "02:00","repeated fall hour keeps distinct instants")
}
var prefs = Preferences()
prefs.town = matches.first
prefs.report = data
prefs.updated = midnight
prefs.draft = "Porto"
prefs.limits = Limits(air:23,sun:350)
let saved = try prefs.encoded()
var read = try Preferences.read(saved)
expect(read.town == prefs.town && read.draft == "Porto" && read.limits == prefs.limits,"town, draft and thresholds round trip")
expect(read.report == data && read.updated == midnight,"cached forecast and timestamp survive restart")
read.replace(nil)
expect(read.town == nil && read.report == nil && read.updated == nil && read.draft.isEmpty && read.limits == prefs.limits,"delete clears town and cache but keeps limits")
let older = try Preferences.read(#"{"town":{"name":"Rome","latitude":41,"longitude":12}}"#)
expect(older.town?.name == "Rome" && older.limits == Limits(),"older settings missing new fields")
let invalid = try Preferences.read(#"{"limits":{"air":9999999,"sun":-100}}"#)
expect(invalid.limits == Limits(),"invalid stored thresholds reset")
expect(Strip.index(-30,width:480,count:24) == 0 && Strip.index(480,width:480,count:24) == 23,"scrub stays inside track")
expect(Strip.index(240,width:480,count:24) == 12,"scrub midpoint")
expect(Strip.index(.infinity,width:480,count:24) == nil && Strip.index(2,width:0,count:0) == nil,"invalid scrub values")
expect(Panorama.reach(500,-1) == 110 && Panorama.reach(500,1) == -110 && Panorama.reach(500,0) == 0,"shadow changes direction around noon")
expect(abs(Panorama.reach(110,1)) > 28,"shadow reaches 28 points on 110 point scene")
let leapDay = iso.date(from:"2024-02-29T23:00:00Z") ?? midnight
let march = leapDay.addingTimeInterval(3600)
let hours = (0..<3).map { i in
    Hour(date:leapDay.addingTimeInterval(Double(i*3600)),air:25,sun:650,daylight:true)
}
let leap = Forecast(zone:.gmt,hours:hours)
expect(leap.stamp(march) == "Mar 1" && leap.day(leapDay,offset:1).count == 2,"leap day rolls over to March")
expect(leap.phase(hours[0],on:hours) == -1 && leap.phase(hours[1],on:hours) == 0 && leap.phase(hours[2],on:hours) == 1,"daylight arc from first to last hour")
expect((try? Forecast.parse(data.replacingOccurrences(of:"1735696800",with:"1e300"))) == nil,"huge timestamp is rejected")
let savedPlace = try Preferences.read(#"{"town":{"name":"Bogus","latitude":1e200,"longitude":12},"report":"wrong"}"#)
expect(savedPlace.town == nil && savedPlace.report == nil,"bad town cannot inherit a saved forecast")
let fixture = #"{"timezone":"Europe/Madrid","hourly":{"time":[1797980400,1797984000,1797987600],"temperature_2m":[6.9,6.6,5.5],"shortwave_radiation":[0,0,0],"is_day":[0,0,0]}}"#
let reply = try Forecast.parse(fixture)
expect(reply.hours.first?.temperature == "6.9°C" && reply.hours.first?.light == "0 W/m²","Madrid overnight service response")
