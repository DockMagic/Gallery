import Foundation

func date(_ s: String) -> Date {
    ISO8601DateFormatter().date(from:s)!
}
func testDeck() throws {
    let paris = Samples.paris, ny = Samples.ny, tokyo = Samples.tokyo
    expectEqual(paris.forecastURL.contains("timezone=Europe%2FParis"),true)
    expect(Place.searchURL(" A&B + ").contains("name=A%26B%20%2B&"),"escape punctuation")
    expect(Place.searchURL("Hà Nội").contains("%C3%A0"),"Unicode search")
    expectEqual(Report.rounded(-2.5),-3)
    expectEqual(Report.rounded(-0.1),0)
    expectEqual(Report.rounded(23.5),24)
    expect(Report.rounded(1e98) == nil,"extreme values are discarded")
    expectEqual(Sky(0),Sky.clear)
    expectEqual(Sky(66),Sky.freezing)
    expect(Sky(96).wet,"thunder has rain")
    expectEqual(Sky(85),Sky.snow)
    expectEqual(Sky(-1),Sky.unknown)
    expectEqual(ny.clock(date("2026-03-08T06:59:00Z")),"01:59")
    expectEqual(ny.clock(date("2026-03-08T07:00:00Z")),"03:00")
    expectEqual(ny.clock(date("2026-11-01T06:20:00Z")),"01:20")
    expectEqual(ny.day(date("2024-03-01T01:00:00Z")),"2024-02-29")
    expectEqual(tokyo.day(date("2026-12-31T19:45:00Z")),"2027-01-01")
    expectEqual(paris.clock(Samples.now),"16:23")
    expectEqual(Samples.long.shortName(8).count,8)
    let d = Samples.deck(nil,nil)
    let card = d.cards[0]
    expectEqual(card.forecast(Samples.now).count,5)
    expectEqual(card.forecast(Samples.now)[0].weekday,"Tue")
    expectEqual(card.forecast(date("2026-04-14T22:01:00Z")).first?.date,"2026-04-15")
    expectEqual(card.forecast(date("2026-04-14T22:01:00Z")).count,5)
    expectEqual(card.forecast(date("2026-04-25T12:00:00Z")).count,0)
    expectEqual(card.minutes(Samples.now),7)
    expect(!card.needsFetch(at:card.report!.fetched.addingTimeInterval(15)),"coalesce adjacent refreshes")
    expect(card.needsFetch(at:card.report!.fetched.addingTimeInterval(1700)),"include a new card on the next tick")
    expect(card.needsFetch(at:card.report!.fetched.addingTimeInterval(1800)),"half-hourly tick")
    expect(card.needsFetch(at:.distantPast),"repair clock skew")
    expectEqual(card.minutes(.distantPast),0)
    expectEqual(card.age(Samples.now.addingTimeInterval(3600)),"1 hr ago")
    expect(d.cards[1].night(Samples.now),"night in Tokyo")
    var deck = try Deck.restore(nil)
    deck.step(1)
    deck.move(1,to:100)
    expect(deck.top == nil,"empty stack")
    deck.add(paris)
    deck.add(ny)
    deck.add(tokyo)
    deck.add(tokyo)
    expectEqual(deck.cards.count,3)
    deck.step(1)
    expectEqual(deck.selected,paris.id)
    deck.step(-1)
    expectEqual(deck.selected,tokyo.id)
    deck.move(tokyo.id,to:-4)
    expectEqual(deck.cards.map(\.id),[tokyo.id,paris.id,ny.id])
    deck.move(paris.id,to:99)
    expectEqual(deck.cards.map(\.id),[tokyo.id,ny.id,paris.id])
    deck.cards[0].report = d.cards[1].report
    let copy = try Deck.restore(deck.encoded())
    expectEqual(copy.selected,tokyo.id)
    expectEqual(copy.cards.map(\.id),[tokyo.id,ny.id,paris.id])
    expectEqual(copy.top?.report?.temp,-3)
    expectEqual(copy.top?.report?.days.count,6)
    expectEqual(copy.top?.report?.fetched,d.cards[1].report?.fetched)
    expect((try? Deck.restore("bad")) == nil,"invalid state fails safely")
    deck.remove(tokyo.id)
    expectEqual(deck.selected,ny.id)
    deck.remove(paris.id)
    deck.step(1)
    expectEqual(deck.selected,ny.id)
    deck.remove(ny.id)
    expect(deck.top == nil && deck.selected == nil,"remove last")
    let malformed = Deck(cards:[card,card],selected:0)
    let repaired = try Deck.restore(malformed.encoded())
    expectEqual(repaired.cards.count,1)
    expectEqual(repaired.selected,paris.id)
}
do { try testDeck() } catch { expect(false,"unexpected error \(error)") }

// Open-Meteo /v1/search for Paris (first two results) and a search with no matches.
let citiesJSON = """
{"results":[
    {"id":2988507,"name":"Paris","latitude":48.85341,"longitude":2.3488,
     "country_code":"FR","timezone":"Europe/Paris","country":"France","admin1":"Île-de-France Region"},
    {"id":4717560,"name":"Paris","latitude":33.66094,"longitude":-95.55551,
     "country_code":"US","timezone":"America/Chicago","country":"United States","admin1":"Texas"}
]}
"""
let noMatchesJSON = #"{"generationtime_ms":0.108638}"#

// Open-Meteo /v1/forecast for Paris, France, trimmed to five days and without units.
let weatherJSON = """
{
    "timezone":"Europe/Paris",
    "current":{"time":"2026-12-23T13:15","interval":900,"temperature_2m":9.2,"weather_code":3,"is_day":1},
    "daily":{
        "time":["2026-12-23","2026-12-24","2026-12-25","2026-12-26","2026-12-27"],
        "weather_code":[3,3,3,61,61],
        "temperature_2m_max":[10.5,10.7,12.8,10.8,8.3],
        "temperature_2m_min":[6.0,6.6,10.2,8.3,4.1],
        "sunrise":["2026-12-23T08:42","2026-12-24T08:42","2026-12-25T08:42","2026-12-26T08:43","2026-12-27T08:43"],
        "sunset":["2026-12-23T16:57","2026-12-24T16:57","2026-12-25T16:58","2026-12-26T16:59","2026-12-27T16:59"]
    }
}
"""

for (label, body) in [("empty", ""), ("broken", #"{"results":["#)] {
    let data = Data(body.utf8)
    expect((try? Place.parse(data)) == nil, "Reject \(label) search response")
    expect((try? Report.parse(data)) == nil, "Reject \(label) forecast response")
}

do {
    for body in [noMatchesJSON, "{}", #"{"results":[]}"#, #"{"results":[{"id":1}]}"#] {
        let matches = try Place.parse(Data(body.utf8))
        expectEqual(matches.count,0)
    }
    let cities = try Place.parse(Data(citiesJSON.utf8))
    expectEqual(cities.map(\.id),[2988507,4717560])
    expectEqual(cities.first?.timezone,"Europe/Paris")
    expectEqual(cities.first?.admin1,"Île-de-France Region")
    expectEqual(cities.last?.admin1,"Texas")
    let report = try Report.parse(Data(weatherJSON.utf8), at:date("2026-12-23T12:15:00Z"))
    expectEqual(report.temp,9)
    expectEqual(report.code,3)
    expect(report.daylight,"daytime in Paris")
    expectEqual(report.days.count,5)
    expectEqual(report.days.first?.high,11)
    expectEqual(report.days.last?.low,4)
    expectEqual(report.days.last?.code,61)
    if let paris = cities.first {
        let card = Card(place:paris,report:report)
        expect(card.night(date("2026-12-23T07:41:00Z")),"before sunrise")
        expect(!card.night(date("2026-12-23T07:42:00Z")),"sunrise")
        expect(!card.night(date("2026-12-23T15:56:00Z")),"before sunset")
        expect(card.night(date("2026-12-23T15:57:00Z")),"sunset")
    }
    func altered(_ key:String,_ replacement:String) -> Report? {
        let changed = weatherJSON.replacingOccurrences(of:key,with:replacement)
        expect(changed != weatherJSON,"Fixture contains \(key)")
        return try? Report.parse(Data(changed.utf8))
    }
    expect(altered("10.5,10.7","10.5") == nil,"misaligned daily data")
    let missingHigh = altered("10.5","null")
    expectEqual(missingHigh?.days.count,5)
    expect(missingHigh?.days.first?.high == nil,"missing forecast is not zero")
    expect(altered("2026-12-24","2026-12-23") == nil,"no duplicate dates")
    expect(altered("2026-12-24","2026-13-34") == nil,"invalid calendar date")
    expect(altered("9.2","null") == nil,"missing current temperature")
} catch { expect(false,"Parsing inline responses failed: \(error)") }

