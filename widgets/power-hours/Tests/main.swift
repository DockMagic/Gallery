import Foundation

let de = Market.germany
let at = Market.austria
let now = Book.sampleNow
let days = de.days(now)
let hours = days.flatMap { $0 }
expectEqual(days[0].count, 24)
expectEqual(de.format(now, "yyyy-MM-dd HH:mm"),"2026-12-22 08:30")
expectEqual(at.days(now), days)
expectEqual(de.url(now), "https://api.awattar.de/v1/marketdata?start=1797894000000&end=1798066800000")
expect(at.url(now).contains("api.awattar.at"), "Austrian host")
let iso = ISO8601DateFormatter()
let spring = iso.date(from:"2026-03-29T01:30:00Z")!
let autumn = iso.date(from:"2026-10-25T01:30:00Z")!
for market in Market.allCases {
    let short = market.days(spring)[0]
    let long = market.days(autumn)[0]
    expectEqual(short.count,23)
    expectEqual(long.count,25)
    expectEqual(market.hour(short[2]), "03:00")
    expect(market.hour(long[2]) != market.hour(long[3]), "Distinct repeated hours")
    expectEqual(market.days(spring.addingTimeInterval(-86400))[1],short)
    expectEqual(market.days(autumn.addingTimeInterval(-86400))[1],long)
}
let a = hours[0]
let fixture = """
{"data":[{"start_timestamp":1797894000000,"end_timestamp":1797897600000,"marketprice":-56.7,"unit":"Eur/MWh"}]}
"""
func parse(_ text: String) -> [Date:Double]? {
    try? Feed.parse(Data(text.utf8),hours: hours)
}
expectEqual(parse(fixture)?[a],-5.67)
expectEqual(parse("{\"data\":[]}"),[:])
expect(parse("{}") == nil, "Missing data")
expect(parse(fixture.replacingOccurrences(of:"MWh", with:"kWh")) == nil, "Wrong unit")
expect(parse(fixture.replacingOccurrences(of:"7600000", with:"7500000")) == nil, "Wrong duration")
expectEqual(parse(fixture.replacingOccurrences(of:"4000000", with:"4000001")),[:])
expectEqual(Tariff.number(" 12,6 "),12.6)
expectEqual(Tariff.number("0.03"),0.03)
for invalid in ["-1","1e2","NaN","1.0.1","","101","1,000.00"] {
    expect(Tariff.number(invalid) == nil, "Invalid field " + invalid)
}
let tariff = Tariff(extra:"4,20",tax:"19")
expectEqual(priceText(tariff.adjusted(18.1)), "26.54")
expectEqual(priceText(tariff.adjusted(-15.4)), "−13.33")
expectEqual(priceText(-0.002), "0.00")
var b = Book()
expect(Schedule(b,now:now).best == nil,"Empty")
b.prices[de] = Dictionary(uniqueKeysWithValues: hours.map { ($0,10.0) })
b.prices[de]?[hours[8]] = -100
expectEqual(Schedule(b,now:now).best,hours[9])
expectEqual(Schedule(b,now:hours[9]).best,hours[10])
for i in 23...25 { b.prices[de]?[hours[i]] = -5 }
var p = Schedule(b,now:now)
expectEqual(p.current,hours[8])
expectEqual(p.best,hours[23])
expectEqual(p.averages[hours[23]],-5)
expectEqual(p.span(hours[23]),"Today  23:00–02:00 +1")
expectEqual(p.snap(day:0,column:2,grip:0),hours[9])
expectEqual(p.snap(day:1,column:0,grip:1),hours[23])
expectEqual(p.snap(day:1,column:23,grip:0),hours[45])
expectEqual(p.snap(day:1,column:12,grip:2),hours[34])
b.start = hours[35]
expectEqual(Schedule(b,now:now).selected,hours[35])
b.prices[de]?[hours[24]] = nil
p = Schedule(b,now:now)
expect(p.averages[hours[23]] == nil, "No bridging gaps")
expectEqual(p.best,hours[21])
expectEqual(p.level(-100),0.0)
expectEqual(p.level(10),1.0)
b.length = 24
expect(Schedule(b,now:now).best == nil,"No long run across gap")
b.length = 1
expectEqual(Schedule(b,now:now).best,hours[23])
b.tariff = tariff
b.market = at
expectEqual(b.tariff.extra,"0")
expect(Schedule(b,now:now).rates.isEmpty,"No mixed markets")
b.tariff = Tariff(extra:"5",tax:"20")
b.reminder = AlertPlan(market:de,start:hours[23],length:3)
let restored = Book.restore((try? b.encoded()) ?? "")
expectEqual(restored.market,at)
expectEqual(restored.length,1)
expectEqual(restored.tariffs[de]?.extra,"4,20")
expectEqual(restored.tariff.tax,"20")
expectEqual(restored.prices,b.prices)
expectEqual(restored.reminder,b.reminder)
expectEqual(restored.start,b.start)
expectEqual(Book.restore("bad").length,3)
for date in [spring,autumn] {
    var test = Book()
    let d = de.days(date)[0]
    test.prices[de] = [d[1]:1,d[2]:2,d[3]:3]
    let schedule = Schedule(test,now:d[0])
    expectEqual(schedule.averages[d[1]],2)
    expectEqual(schedule.current,d[0])
    expectEqual(Schedule(test,now:date).current, d[date == spring ? 2 : 3])
}

var cached = Book()
cached.prices[de] = [hours[23]:4.0,hours[24]:2.0,hours[25]:-1.0]
cached.fetched[de] = now
let late = Schedule(cached,now:hours[22])
expectEqual(late.best,hours[23])
expectEqual(late.snap(day:1,column:1,grip:2),hours[23])
let midnight = Schedule(cached,now:hours[24])
expectEqual(midnight.current,hours[24])
expectEqual(midnight.rates.count,2)
expectEqual(midnight.rates[midnight.current],2.0)
expectEqual(midnight.fetched,now)
expectEqual(Book.restore((try? cached.encoded()) ?? "").fetched,cached.fetched)
cached.length = 100
expectEqual(Book.restore((try? cached.encoded()) ?? "").length,24)
expectEqual(de.format(de.days(iso.date(from:"2026-12-31T20:00:00Z")!)[1][0],"yyyy-MM-dd"),"2027-01-01")
