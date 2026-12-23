import Foundation
let us = Locale(identifier:"en_US")
expectEqual(Freezer.amount("1,230.40",locale:us),123040)
expectEqual(Freezer.amount("1.500",locale:Locale(identifier:"de_DE")),150000)
for s in ["","0","-1","NaN","1e8","1,23","1.333",String(repeating:"9",count:500)] {
    expect(Freezer.amount(s,locale:us)==nil,"reject "+s.prefix(8))
}
var f = Freezer()
let cal = Calendar(identifier:.gregorian)
let start = cal.date(from:DateComponents(year:2024,month:1,day:31,hour:23,minute:59)) ?? Date()
expect(!f.freeze(start),"empty")
expectEqual(f.wait(100),30)
f.threshold = "100"
f.duration = "60"
expect(f.addBand(),"add band")
expectEqual(f.wait(10000),60)
expectEqual(f.wait(9999),30)
f.threshold = "200"
f.duration = "45"
expect(!f.addBand(),"ascending waits")
f.name = "Lamp"
f.price = "120"
f.custom = "1"
expect(!f.freeze(start),"no band bypass")
f.custom = ""
expect(f.freeze(start),"freeze")
if let c = f.cubes.first {
    expectEqual(c.left(start,cal),60)
    expectEqual(c.left(start.addingTimeInterval(120),cal),59)
    expectEqual(cal.component(.day,from:c.due),31)
    expect(!f.decide(c.id,release:true,now:start),"locked")
    f.thaw(c.id,start)
    expectEqual(f.cubes.first?.left(start),60)
    f.cubes[0].reason = "Replacing broken lamp"
    f.thaw(c.id,start)
    expect(f.decide(c.id,release:true,now:start),"release")
    expect(!f.decide(c.id,release:true,now:start),"no duplicate")
    expectEqual(f.saved,12000)
}
f.name = "Book"
f.price = "12"
expect(f.freeze(start),"new cube")
expectEqual(try? Freezer.read(f.encode()),f)
expectEqual((try? Freezer.read(#"{"cubes":[],"saved":345}"#))?.saved,345)
expect((try? Freezer.read("{}")) == nil,"invalid store")
if let c = f.cubes.first {
    expect(f.decide(c.id,release:false,now:c.due),"buy at midnight")
    expectEqual(f.saved,12000)
}
expectEqual(Freezer.days("365"),365)
expect(Freezer.days("366")==nil,"wait limit")
expect(Freezer.days("0")==nil,"positive waits")
expectEqual(Freezer.amount("999999999999.99",locale:us),Freezer.limit)
expect(Freezer.amount("1000000000000",locale:us)==nil,"amount limit")
var huge = Freezer()
huge.saved = Int64.max
let item = Cube(name:"Test",price:1,due:start)
huge.cubes = [item]
expect(!huge.decide(item.id,release:true,now:start),"overflow protected")
expectEqual(huge.cubes,[item])
expectEqual(try? Freezer.read(huge.encode()),huge)
var cash = Freezer()
cash.currency = "USD"
let separator = Locale.current.decimalSeparator ?? "."
expectEqual(cash.money(28450),"284"+separator+"50 USD")
expectEqual(cash.money(101),"1"+separator+"01 USD")
expectEqual(cash.money(500),"5 USD")
cash.cubes = [item]
expect(cash.decide(item.id,release:true,now:start),"coin added")
expectEqual(cash.coins,1)
expectEqual(try? Freezer.read(cash.encode()),cash)
