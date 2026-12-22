import Foundation

func checkMarkets() throws {
    let usdData = sample("fish.json")
    let eurData = sample("euro.json")
    let ids = Tank().ids
    let now = Date(timeIntervalSince1970: 1800000000)
    let usd = try Quote.decode(usdData,ids:ids,now:now)
    let eur = try Quote.decode(eurData,ids:ids,now:now)
    expectEqual(usd.count,5)
    expectEqual(eur.count,5)
    guard let btc = usd["bitcoin"],let euro = eur["bitcoin"] else { expect(false,"missing price"); return }
    expectEqual(btc.week.count,168)
    expectEqual(btc.value,45025)
    expectEqual(euro.value,42075)
    expectEqual(btc.week,euro.week)
    expectEqual(btc.cap,906121918295)
    expectEqual(btc.change,0.38315)
    expectEqual(btc.time,ISO8601DateFormatter().date(from:"2026-12-22T17:57:57Z"))
    expect(!btc.stale(btc.time.addingTimeInterval(900)),"15 minute boundary")
    expect(btc.stale(btc.time.addingTimeInterval(901)),"stale")
    expectEqual(Tank.age(btc.time,now:btc.time.addingTimeInterval(-60)),"Just now")
    expectEqual(Tank.age(btc.time,now:btc.time.addingTimeInterval(3600)),"1 hr ago")
    let bad = Data(#"[{"id":"bitcoin","current_price":null},{"id":"cardano","current_price":0},{"id":"unknown","current_price":6},{"id":"ethereum","current_price":5,"last_updated":"2026-12-22T17:57:57Z","sparkline_in_7d":{"price":[1,null,0,3]}}]"#.utf8)
    let partial = try Quote.decode(bad,ids:ids,now:now)
    expectEqual(partial.count,1)
    expectEqual(partial["ethereum"]?.week,[1,3])
    expect(partial["ethereum"]?.change == nil,"unknown change")
    expect((try? Quote.decode(Data("no".utf8),ids:ids,now:now)) == nil,"invalid JSON")
    let future = try Quote.decode(bad,ids:ids,now:btc.time.addingTimeInterval(-400))
    expect(future.isEmpty,"future data discarded")
    var tank = Tank()
    let key = tank.key("bitcoin")
    tank.watches[key] = Watch(text:"45025",target:45025)
    expectEqual(tank.accept(usd,now:btc.time),["bitcoin"])
    expectEqual(tank.accept(usd,now:btc.time),[])
    expectEqual(tank.watch("bitcoin").reached,45025)
    expect(!tank.canFetch(btc.time.addingTimeInterval(290)),"no early repeat")
    expect(tank.canFetch(btc.time.addingTimeInterval(300)),"5 minutes")
    tank.watches[key] = Watch(above:false,text:"45100",target:45100)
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
    expectEqual(tank.accept(eur,now:btc.time),[])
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
