let decoder = JSONDecoder()
let geo = try decoder.decode(Search.self,from:Data(#"{"results":[{"name":"Paris","country_code":"FR","timezone":"Europe/Paris","latitude":48.85,"longitude":2.35}]}"#.utf8))
let air = try decoder.decode(Air.self,from:Data(#"{"timezone":"Europe/Paris","hourly":{"time":["2024-01-01T00:00","2024-01-02T00:00","2024-01-03T00:00","2024-01-04T00:00","2024-01-05T00:00"],"grass_pollen":[0,1,2,3,null]}}"#.utf8))

expectEqual(geo.best?.title,"Paris, FR")
expectEqual(air.daily().count,5)
var m = MeadowState()
m.city = geo.best
m.days = air.daily()
m.query = "Łódź & Paris"
m.picked = [0,2]
expect(Search.url(m.query).contains("%20%26%20"),"escape query")
func days(_ s:String)->[String] { m.dates(ISO8601DateFormatter().date(from:s)!).map{$0.0} }
expectEqual(days("2024-03-30T23:30:00Z"),["2024-03-31","2024-04-01","2024-04-02","2024-04-03","2024-04-04"])
expectEqual(days("2024-12-31T23:30:00Z").first,"2025-01-01")
expectEqual(days("2024-10-26T22:30:00Z")[1],"2024-10-28")
expectEqual([0,0.01,9.99,10,49.99,50].map(rank),[0,1,1,2,2,3])
expectEqual(m.worst([3,99,4]),2)
expectEqual(m.worst(missing),nil)
let saved = MeadowState.restore(m.encoded)
expectEqual(saved.days,m.days)
expectEqual(saved.picked,m.picked)
expectEqual(saved.city,m.city)
expectEqual(saved.query,m.query)
expectEqual(MeadowState.restore("bad").picked,Set(0...2))
let h = Air.Hours(time:["2024-02-29T00:00","2024-02-29T01:00","2024-03-01T00:00"],grass_pollen:[0,-1],birch_pollen:[nil,20,0],mugwort_pollen:[5,1,2],ragweed_pollen:[1,4,nil])
let rows = Air(timezone:"UTC",hourly:h).daily()
expectEqual(rows["2024-02-29"],[0,20,6])
expectEqual(rows["2024-03-01"],[nil,0,nil])
m.picked = []
expectEqual(m.worst([99,20,1]),nil)
expectEqual(MeadowState.restore(m.encoded).picked,Set<Int>())
expectEqual(Search(results:[]).best,nil)
