// Open-Meteo London responses, trimmed to the fields used by the widget.
let cityJSON = """
{"results":[
  {"id":2643743,"name":"London","latitude":51.50853,"longitude":-0.12574,
   "timezone":"Europe/London","country":"United Kingdom","admin1":"England"},
  {"id":6058560,"name":"London","latitude":42.98339,"longitude":-81.23304,
   "timezone":"America/Toronto","country":"Canada","admin1":"Ontario"}
]}
"""
let airJSON = """
{
  "current":{"time":1798027200,"interval":3600,"us_aqi":40,
             "pm2_5":6.7,"pm10":16.7,"ozone":56.0,"nitrogen_dioxide":19.7},
  "hourly":{"time":[1798027200,1798030800,1798034400,1798038000],
            "us_aqi":[40,40,41,42]}
}
"""
let decoder = JSONDecoder()
let matches = try decoder.decode(Matches.self, from: Data(cityJSON.utf8))
let places = matches.results ?? []
let air = try decoder.decode(Report.self, from: Data(airJSON.utf8))
expectEqual(places.map { $0.label }, ["London, England, United Kingdom", "London, Ontario, Canada"])
let noMatches = try decoder.decode(Matches.self, from: Data(#"{"generationtime_ms":0.101203}"#.utf8))
expect(noMatches.results == nil, "no matches omits results")
for body in ["", #"{"current":"#] {
    expect((try? decoder.decode(Report.self, from: Data(body.utf8))) == nil, "reject empty or truncated air response")
    expect((try? decoder.decode(Matches.self, from: Data(body.utf8))) == nil, "reject empty or truncated city response")
}
expect(Matches.url("A&B +é").contains("A%26B%20%2B%C3%A9"),"encoded")
expect(air.valid,"valid report")
expectEqual(air.current.us_aqi, 40)
expectEqual(air.current.levels, [6.7, 16.7, 56.0, 19.7])
let upcoming = air.hourly.next(air.current.time + 1)
expectEqual(upcoming, [40, 41, 42] + Array(repeating: nil, count: 21))
let fullDay = Hours(time: (0...25).map { $0 * 3600 }, us_aqi: (0...25).map { Optional($0) })
expectEqual(fullDay.next(1), (1...24).map { Optional($0) })
let cached = Record(city:places[0],report:air,draft:"São Paulo",editing:true)
let restored = Record.read(cached.saved)
expectEqual(restored.city?.id,places[0].id)
expectEqual(restored.report?.current.time,air.current.time)
expectEqual(restored.draft,"São Paulo")
expect(restored.editing,"edit restored")
expect(Record.read("broken").city == nil,"bad cache")
expectEqual(places[0].stamp(0,"yyyy-MM-dd HH:mm"),"1970-01-01 01:00")
expectEqual(places[0].stamp(1711846800),"02:00")
expectEqual(places[0].stamp(1711843200),"00:00")
expectEqual([0,50,51,100,101,150,151,200,201,300,301].map(band),[0,0,1,1,2,2,3,3,4,4,5])
let gap = Hours(time:[0,3600,10800,14400,18000],us_aqi:[10,20,30,-1])
expectEqual(gap.next(0)[0],10)
expectEqual(gap.next(1)[0],20)
expect(gap.next(1)[1] == nil && gap.next(1)[3] == nil,"gap and invalid")
expect(Hours.best([]) == nil && Hours.best([1,nil,1]) == nil,"no pair")
expectEqual(Hours.best([1,50,nil,29,29]),3)
expectEqual(Hours.best([30,30,20]),1)
expectEqual(Hours.best([4,4,4]),0)
expectEqual(Hours.best(Array(repeating:40,count:22)+[1,2]),22)
expect((try? decoder.decode(Report.self,from:Data("{}".utf8))) == nil,"malformed")
expectEqual([42, 80, 125, 162, 225, 350].map { shortGrades[band($0)] },
            ["Good", "Moderate", "Sensitive", "Unhealthy", "Very poor", "Hazard"])
expect(haze(42) < 0.06 && haze(162) > 0.8, "clear and hazy jars are distinct")
expect(haze(-1) == 0 && haze(999) == 1, "bounded haze")
