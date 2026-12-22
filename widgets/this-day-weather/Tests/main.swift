import Foundation

let city = Exhibit.paris
let utc = ISO8601DateFormatter()
let ny = City(id: 2,name:"New York",admin1:nil,country:"United States",latitude:40.7,longitude:-74,timezone:"America/New_York")
let instant = utc.date(from:"2025-12-31T23:10:00Z")!
let jan = Day(year:2026,month:1,day:1)
expectEqual(city.day(at: instant),jan)
expectEqual(ny.day(at: instant), Day(year:2025,month:12,day:31))
expectEqual(ny.day(at:utc.date(from:"2026-03-09T04:05:00Z")!).day,9)
expectEqual(ny.day(at:utc.date(from:"2026-11-02T04:05:00Z")!).day,1)
expectEqual(jan.key(1999),"1999-01-01")
expectEqual(jan.label,"1 January")
expectEqual(jan.years.count,40)
expectEqual(jan.years.first,1986)
expectEqual(jan.years.last,2025)
let leap = Day(year:2024,month:2,day:29)
expect(leap.exists(in:2000),"Leap century")
expect(!leap.exists(in:1900),"Non-leap century")
expect(!leap.exists(in:2023),"Ordinary year")
expect(!Day(year:2024,month:4,day:31).exists(in:2024),"Invalid day")
expect(!Day(year:2024,month:0,day:31).exists(in:2024),"Invalid month")
expect(city.archiveURL(2026).contains("start_date=1986-01-01&end_date=2025-12-31"),"Full history")
expect(city.forecastURL.contains("Europe%2FParis"),"City time zone")
expect(City.searchURL("A&B +Z").contains("A%26B%20%2BZ"),"Escape query")
expect(City.searchURL("Hà").contains("H%C3%A0"),"Unicode")
expectEqual(try! City.matches(Data("{}".utf8)).count,0)
let geocoding = #"{"results":[null,{},{"id":3,"name":"X","timezone":"Unknown","longitude":45,"latitude":32},{"id":4,"name":"Y","timezone":"Asia/Tokyo","longitude":139,"latitude":35}]}"#
expectEqual(try! City.matches(Data(geocoding.utf8)).map(\.id),[4])
let payload = #"{"daily_units":{"temperature_2m_max":"°C"},"daily":{"time":["1986-01-01","1987-01-01","1988-01-01","2025-01-01"],"temperature_2m_max":[-4,null,0,7]}}"#
func parse(_ s: String) -> [String:Double]? { try? DailyWeather.parse(Data(s.utf8)) }
expect(parse(payload.replacingOccurrences(of:"°C",with:"°F")) == nil,"Wrong units")
expect(parse(payload.replacingOccurrences(of:"null,",with:"")) == nil,"Mismatched arrays")
expect(parse(payload.replacingOccurrences(of:"2025",with:"1986")) == nil,"Duplicate date")
expect(parse("oops") == nil,"Invalid JSON")
let archive = Archive(city:city,year:2026,highs:parse(payload)!)
let highs = archive.series(jan)
expectEqual(highs.count,40)
expectEqual(highs[0],-4)
expectEqual(highs[1],nil)
expectEqual(highs[2],0)
expectEqual(highs[39],7)
let chart = Comparison(date:jan,forecast:5,highs:highs)
expect(chart.valid,"Partial series")
expectEqual(chart.average,1)
expectEqual(chart.delta,4)
expectEqual(chart.coolest,0)
expectEqual(chart.warmest,39)
expectEqual(chart.birthIndex("1986"),0)
expectEqual(chart.birthIndex("2025"),39)
for input in ["2026","1985","200","200a",""] { expect(chart.birthIndex(input) == nil,"Invalid year") }
expectEqual(Comparison.stripe(at:0,width:456),0)
expectEqual(Comparison.stripe(at:456,width:456),39)
expectEqual(Comparison.stripe(at:-1,width:456),nil)
expectEqual(Comparison.stripe(at:1,width:0),nil)
for i in 0..<40 { expectEqual(Comparison.stripe(at:(CGFloat(i)+0.5)*11.4,width:456),i) }
expectEqual(Degrees.text(4.46,signed:true,whole:true),"+4°")
expectEqual(Degrees.text(-0.04,signed:true),"0.0°")
expectEqual(Degrees.text(-0.55,signed:true),"−0.6°")
expectEqual(Degrees.text(1.05,signed:true),"+1.1°")
let flat = Comparison(date:jan,forecast:-3,highs:Array(repeating:-1.0,count:40))
expectEqual(flat.delta,-2)
expectEqual(flat.coolest,0)
expectEqual(flat.warmest,0)
expectEqual(flat.colors.count,40)
let empty = Comparison(date:jan,forecast:5,highs:Array(repeating:nil,count:40))
expect(!empty.valid,"No valid highs")
let state = SavedCity(city:city,chart:chart)
expect(!state.needsUpdate(instant),"Same city day")
expect(state.needsUpdate(instant.addingTimeInterval(86400)),"Refresh next day")
expectEqual(SavedCity.restore(state.encoded!)?.chart,chart)
expectEqual(SavedCity.restore(state.encoded!)?.city,city)
expect(SavedCity.restore("invalid") == nil,"Bad state")
expect(SavedCity.restore(SavedCity(city:city,chart:empty).encoded!)?.chart == nil,"Reject empty chart")
let roundtrip = try! JSONDecoder().decode(Archive.self,from:JSONEncoder().encode(archive))
expectEqual(roundtrip.series(jan),highs)
expectEqual(Exhibit.chart("Leap day").present.count,10)

// Existing city records have no birthYear key.
let legacy = state.encoded!
expect(!legacy.contains("birthYear"),"Legacy shape")
var edited = SavedCity.restore(legacy)!
expectEqual(edited.birth,"")
edited.birth = "19"
expectEqual(SavedCity.restore(edited.encoded!)?.birth,"19")
edited.birth = " 19x986"
var relaunched = SavedCity.restore(edited.encoded!)!
expectEqual(relaunched.birth,"1998")
expectEqual(relaunched.city,city)
expectEqual(relaunched.chart,chart)
expectEqual(relaunched.chart?.birthIndex(relaunched.birth),12)
relaunched.chart = flat
expectEqual(SavedCity.restore(relaunched.encoded!)?.birth,"1998")
var changed = SavedCity.restore(relaunched.selecting(ny).encoded!)!
expectEqual(changed.city,ny)
expectEqual(changed.birth,"1998")
expect(changed.chart == nil,"No stale data from the prior city")
changed.chart = flat
changed.birth = ""
expect(!changed.encoded!.contains("birthYear"),"Clearing removes the stored field")
let cleared = SavedCity.restore(changed.encoded!)!
expectEqual(cleared.birth,"")
expectEqual(cleared.city,ny)
expectEqual(cleared.chart,flat)
