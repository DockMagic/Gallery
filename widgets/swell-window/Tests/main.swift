import Foundation

let town = PrintSample.coast
expect(Beach.searchURL(" A ") == nil, "reject a one-letter search")
expect(Beach.searchURL("  A & B  ")?.contains("A%20%26%20B&count=") == true,"encode town name safely")
expect(Beach.searchURL("São")?.contains("S%C3%A3o") == true,"encode Unicode")
let places = try Beach.results(Data(#"{"results":[{"id":42,"name":"Pacific City","latitude":45.2,"longitude":-123.96,"timezone":"America/Los_Angeles"}]}"#.utf8))
expectEqual(places.count,1)
let empty = try Beach.results(Data("{}".utf8))
expect(empty.isEmpty, "no geocoding results")
let pacific = places[0]
expect(pacific.url(marine:true).contains("cell_selection=sea"),"pick sea grid")
for marine in [false,true] {
    expect(pacific.url(marine:marine).contains("latitude=45.2&longitude=-123.96"),"same coordinates for both feeds")
}

func parse(_ water:String, _ wind:String, _ t:Double) throws -> Forecast {
    try Forecast.parse(Data(water.utf8), Data(wind.utf8), now:Date(timeIntervalSince1970:t))
}
let sea = #"{"hourly":{"time":[3600,7200,10800],"wave_height":[2,0,null],"wave_period":[9,1],"swell_wave_height":[1.4,0,2],"swell_wave_period":[11,null,10],"swell_wave_direction":[222,360,540]}}"#
let air = #"{"hourly":{"time":[7200,3600],"wind_speed_10m":[0,18],"wind_direction_10m":[180,12]}}"#
let f = try parse(sea,air,7199)
expectEqual(f.current?.wind,18)
expectEqual(f.current?.swell,1.4)
expectEqual(f.current?.height,2)
expectEqual(f.current?.spacing,11)
expectEqual(f.hours.last?.wind,nil)
expectEqual(f.hours.last?.bearing,nil)
expectEqual(f.hours.last?.period,nil)
let flat = try parse(sea,air,7200)
expectEqual(flat.current?.height,0)
expectEqual(flat.current?.spacing,nil)
for t in [3599.0,10800,14400] {
    expect((try? parse(sea,air,t)) == nil, "do not replace cached values with missing readings")
}
expect((try? parse("{",air,3650)) == nil,"bad payload")
expect((try? parse(sea,"{}",3650)) == nil,"missing weather")
expectEqual(f.age(f.fetched.addingTimeInterval(3599)),"59m ago")
expectEqual(f.age(f.fetched.addingTimeInterval(3600)),"1h ago")
expectEqual(f.age(f.fetched.addingTimeInterval(-100)),"just now")
expectEqual(f.age(f.fetched.addingTimeInterval(172800)),"2d ago")
expectEqual(Length.feet.value(0.3048),"1.0")
expectEqual(Length.metres.value(1.78),"1.8")
expectEqual(Length.feet.value(nil),"—")
expectEqual(compass(360),"N")
expectEqual(compass(11.25),"NNE")
expectEqual(compass(270),"W")
expectEqual(compass(348.74),"NNW")
expectEqual(compass(-1),"—")
let small = SwellShape(height:0.2,period:4)
let large = SwellShape(height:4,period:14)
expect(small.curl < large.curl && small.amplitude < large.amplitude,"larger waves curl higher")
expect(small.span < large.span && small.cycle < large.cycle,"period controls spacing and motion")
expect(SwellShape(height:0,period:0).span > 0,"flat sea draws safely")

func dates(_ stamp:String) -> Forecast {
    let start = ISO8601DateFormatter().date(from:stamp)!
    let rows = (-24...96).map { i in
        Hour(date:Date(timeIntervalSince1970:(floor(start.timeIntervalSince1970/3600) + Double(i))*3600),height:0.8,period:9,swell:0.6,spacing:10,bearing:20,wind:20,windFrom:30)
    }
    return Forecast(fetched:start,hours:rows)
}
let spring = dates("2026-03-08T15:30:00Z")
expectEqual(spring.days(at:pacific).map(\.count),[23,24,24])
expectEqual(spring.days(at:town).map(\.count),[24,24,24])
expectEqual(town.format(spring.days(at:town)[0][0].date,"yyyy-MM-dd HH:mm"),"2026-03-09 00:00")
let fall = dates("2026-11-01T11:00:00Z")
expectEqual(fall.days(at:pacific).map(\.count),[25,24,24])
let newYear = dates("2026-12-31T18:59:00Z")
expectEqual(town.format(newYear.days(at:town)[2][0].date,"yyyy-MM-dd"),"2027-01-03")
expectEqual(pacific.format(newYear.days(at:pacific)[0][0].date,"yyyy-MM-dd"),"2026-12-31")
var pref = Preferences()
var day = newYear.days(at:town)[0]
func rating(_ morning:Bool) -> Int? { pref.stars(day,morning:morning,calendar:town.calendar) }
expectEqual(rating(true),5)
for i in 12..<18 { day[i].height = 4; day[i].period = 8; day[i].wind = 21 }
expectEqual(rating(false),1)
expectEqual(rating(true),5)
pref.high = 4
expectEqual(rating(false),3)
pref.wind = 21
expectEqual(rating(false),4)
pref.period = 8
expectEqual(rating(false),5)
for i in 6...8 { day[i].wind = nil }
expectEqual(rating(true),5)
day[9].period = nil
expectEqual(rating(true),nil)
expectEqual(rating(false),5)

var book = Logbook()
let third = Beach(id:3,name:"Bude",admin1:nil,country:nil,latitude:50.8,longitude:-4.5,timezone:"Europe/London")
let fourth = Beach(id:4,name:"Lagos",admin1:nil,country:nil,latitude:37.1,longitude:-8.7,timezone:"Europe/Lisbon")
expect(book.choose(pacific),"add first beach")
expect(book.choose(town),"add second beach")
expect(book.choose(third),"add third beach")
expect(!book.choose(fourth),"reject fourth beach")
expect(book.choose(pacific),"select existing beach while full")
expectEqual(book.beaches.count,3)
book.unit = .feet
book.prefs = pref
book.forecasts = [town.id:spring,pacific.id:fall,third.id:newYear]
let raw = try book.encoded()
expect(raw.utf8.count < 512*1024,"three forecasts fit storage")
var saved = try Logbook.read(raw)
expectEqual(saved.active,pacific)
expectEqual(saved.unit,.feet)
expectEqual(saved.prefs,pref)
expectEqual(saved.reading?.current?.swell,0.6)
expectEqual(saved.reading?.fetched,fall.fetched)
saved.remove(pacific.id)
expect(saved.forecasts[pacific.id] == nil,"remove cached forecast")
expectEqual(saved.active,town)
expect(saved.choose(fourth),"reuse slot")
expectEqual(saved.reading?.current?.height,nil)
expect((try? Logbook.read("oops")) == nil,"bad storage is detected")
