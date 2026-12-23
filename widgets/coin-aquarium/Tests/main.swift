import Foundation

func checkMarkets() throws {
    // /coins/markets responses for USD and EUR, trimmed to the fields we read
    // and the first three hourly prices per coin.
    let usdJSON = """
    [
      {
        "id": "bitcoin", "current_price": 47324, "market_cap": 952068283471,
        "price_change_percentage_24h": 4.03864,
        "price_change_percentage_24h_in_currency": 4.03864,
        "last_updated": "2026-12-23T12:31:53.000Z",
        "sparkline_in_7d": {"price": [43925.84832575438, 44057.122854431334, 43749.93291139749]}
      },
      {
        "id": "ethereum", "current_price": 1524.24, "market_cap": 186410235413,
        "price_change_percentage_24h": 3.63762,
        "price_change_percentage_24h_in_currency": 3.63762,
        "last_updated": "2026-12-23T12:31:53.000Z",
        "sparkline_in_7d": {"price": [1374.3969394331586, 1375.5357932032807, 1368.455190692777]}
      }
    ]
    """
    let eurJSON = """
    [
      {
        "id": "bitcoin", "current_price": 44347, "market_cap": 892458855886,
        "price_change_percentage_24h": 4.30055,
        "price_change_percentage_24h_in_currency": 4.30055,
        "last_updated": "2026-12-23T12:32:53.000Z",
        "sparkline_in_7d": {"price": [43925.84832575438, 44057.122854431334, 43749.93291139749]}
      }
    ]
    """
    let ids = Tank().ids
    let now = Date(timeIntervalSince1970: 1800000000)
    let usd = try Quote.decode(Data(usdJSON.utf8),ids:ids,now:now)
    let eur = try Quote.decode(Data(eurJSON.utf8),ids:ids,now:now)
    expectEqual(usd.count,2)
    expectEqual(usd["ethereum"]?.value,1524.24)
    expectEqual(eur.count,1)
    guard let btc = usd["bitcoin"],let euro = eur["bitcoin"] else { expect(false,"missing price"); return }
    expectEqual(btc.week,[43925.84832575438,44057.122854431334,43749.93291139749])
    expectEqual(btc.value,47324)
    expectEqual(euro.value,44347)
    expectEqual(btc.week,euro.week)
    expectEqual(btc.cap,952068283471)
    expectEqual(btc.change,4.03864)
    expectEqual(euro.change,4.30055)
    expectEqual(btc.time,ISO8601DateFormatter().date(from:"2026-12-23T12:31:53Z"))
    expect(!btc.stale(btc.time.addingTimeInterval(900)),"15 minute boundary")
    expect(btc.stale(btc.time.addingTimeInterval(901)),"stale")
    expectEqual(Tank.age(btc.time,now:btc.time.addingTimeInterval(-60)),"Just now")
    expectEqual(Tank.age(btc.time,now:btc.time.addingTimeInterval(3600)),"1 hr ago")
    let broken = #"[{"id":"bitcoin","current_price":"#
    expect((try? Quote.decode(Data(broken.utf8),ids:ids,now:now)) == nil,"truncated JSON throws")
    expect((try? Quote.decode(Data(),ids:ids,now:now)) == nil,"empty body throws")
    let empty = try Quote.decode(Data("[]".utf8),ids:ids,now:now)
    expect(empty.isEmpty,"empty response has no quotes")

    let mixed = """
    [
      {"id":"bitcoin","current_price":null,"last_updated":"2026-12-23T12:31:53Z"},
      {"id":"cardano","current_price":0,"last_updated":"2026-12-23T12:31:53Z"},
      {"id":"unknown","current_price":6,"last_updated":"2026-12-23T12:31:53Z"},
      {"id":"ethereum","current_price":5,"last_updated":"2026-12-23T12:31:53Z","sparkline_in_7d":{"price":[1,null,0,3]}}
    ]
    """
    let partial = try Quote.decode(Data(mixed.utf8),ids:ids,now:now)
    expectEqual(partial.count,1)
    expectEqual(partial["ethereum"]?.week,[1,3])
    expect(partial["ethereum"]?.change == nil,"unknown change")
    let future = try Quote.decode(Data(usdJSON.utf8),ids:ids,now:btc.time.addingTimeInterval(-301))
    expect(future.isEmpty,"future data discarded")
    let prices = (1...170).map(String.init).joined(separator:",")
    let longHistory = """
    [{"id":"bitcoin","current_price":170,"last_updated":"2026-12-23T12:31:53Z","sparkline_in_7d":{"price":[\(prices)]}}]
    """
    let trimmed = try Quote.decode(Data(longHistory.utf8),ids:ids,now:now)
    expectEqual(trimmed["bitcoin"]?.week,(3...170).map { Double($0) })

    var tank = Tank()
    let key = tank.key("bitcoin")
    tank.watches[key] = Watch(text:"47324",target:btc.value)
    expectEqual(tank.accept(usd,now:btc.time),["bitcoin"])
    expectEqual(tank.accept(usd,now:btc.time),[])
    expectEqual(tank.watch("bitcoin").reached,btc.value)
    expect(!tank.canFetch(btc.time.addingTimeInterval(290)),"no early repeat")
    expect(tank.canFetch(btc.time.addingTimeInterval(300)),"5 minutes")
    tank.watches[key] = Watch(above:false,text:"47500",target:47500)
    expectEqual(tank.accept(usd,now:now),[])
    expectEqual(tank.accept(usd,now:btc.time),["bitcoin"])
    tank.watches[key] = Watch(text:"48000",target:48000)
    expectEqual(tank.accept(usd,now:btc.time),[])
    for wait in [600,1200,2400,4800,7200,7200] {
        tank.refused("Limit",at:now)
        expect(!tank.canFetch(now.addingTimeInterval(Double(wait-1))),"backoff held")
        expect(tank.canFetch(now.addingTimeInterval(Double(wait))),"backoff ended")
    }
    let bytes = try JSONEncoder().encode(tank)
    let restored = try JSONDecoder().decode(Tank.self,from:bytes)
    expectEqual(restored.watch("bitcoin").target,48000)
    expectEqual(restored.quotes["bitcoin"]?.week,btc.week)
    expectEqual(restored.next,tank.next)
    expectEqual(restored.favorite,"bitcoin")
    expect(bytes.count < 50000,"small cache")
    tank.setCurrency("EUR")
    expect(!tank.canFetch(now),"currency respects cooldown")
    expect(tank.quotes.isEmpty && tank.paused,"currency isolation")
    expectEqual(tank.accept(eur,now:euro.time),[])
    expectEqual(tank.failures,0)
    tank.toggle("ripple")
    expectEqual(tank.ids.count,5)
    tank.toggle("bitcoin")
    expect(tank.watches.isEmpty,"clear deleted fish alerts")
    expectEqual(tank.favorite,"ethereum")
    for id in tank.ids { tank.toggle(id) }
    expect(!tank.canFetch(now),"no requests when empty")
    tank.toggle("not-a-coin")
    expectEqual(tank.ids,[])
    tank.toggle("ripple")
    expectEqual(tank.favorite,"ripple")
    expectEqual(tank.url,"https://api.coingecko.com/api/v3/coins/markets?vs_currency=eur&ids=ripple&sparkline=true&price_change_percentage=24h")
}
do { try checkMarkets() } catch { expect(false,"market fixtures: \(error)") }
let us = Locale(identifier:"en_US")
let de = Locale(identifier:"de_DE")
expectEqual(Money.parse("1.500,25",locale:de),1500.25)
expectEqual(Money.parse("1,500.25",locale:us),1500.25)
expectEqual(Money.parse(".000001",locale:us),0.000001)
for bad in ["","1,2","-1","0","1$","nan","1.2.3","3.","1e2"] {
    expect(Money.parse(bad,locale:us) == nil,"reject "+bad)
}
expectEqual(Money.change(nil),"No data")
expectEqual(Money.change(0),"0%")
expect(Money.change(-0.001).contains("−"),"small loss")
expect(Swim.width(100,maximum:200) < Swim.width(200,maximum:200),"cap scaling")
for i in 0...4 {
    var rising = false, sinking = false, bounded = true
    for n in 0..<240 {
        let s = Double(n)/10
        let up = Swim.offset(5,time:s,lane:i)
        let down = Swim.offset(-5,time:s,lane:i)
        rising = rising || Swim.offset(5,time:s+0.1,lane:i).height < up.height
        sinking = sinking || Swim.offset(-5,time:s+0.1,lane:i).height > down.height
        bounded = bounded && up.height < 0 && down.height > 0 && up.height > -63 && down.height < 63 && abs(up.width) <= 6
    }
    expect(rising && sinking && bounded,"swim lane \(i)")
}
var collection = Tank()
let ethStyle = collection.style("ethereum")
collection.toggle("bitcoin")
collection.toggle("ripple")
expectEqual(collection.style("ethereum"),ethStyle)
expectEqual(Set(collection.styles.values).count,5)
expectEqual(collection.style("ripple"),0)
expectEqual(Money.smallest(0.999,"CHF"),"CHF1")
expect(!Money.short(0.000001,"USD").contains("e-"),"plain small price")
expectEqual(Tank.age(Date(timeIntervalSince1970:0),now:Date(timeIntervalSince1970:86400)),"1 day ago")
var draft = Watch(above:true,text:"200",pendingAbove:false,target:200)
let now = Date.now
expect(!draft.check(Quote(value:120,cap:nil,change:nil,week:[],time:now),now:now),"draft direction doesn't change active alert")
