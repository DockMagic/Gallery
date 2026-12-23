import Foundation
var a = Pack(price:"3",quantity:"500")
var b = Pack(price:"6",quantity:"1",unit:.kg,take:"3",pay:"2")
var p = Product(name:"Rice",packs:[a,b])
func near(_ v: Double?, _ n:Double) -> Bool { abs((v ?? -1)-n)<1e-8 }
expect(near(a.rate,0.6),"grams")
expect(near(b.rate,0.4),"3 for 2 kg")
expect(near(b.cost,12),"checkout")
expect(p.ranked.first?.id == b.id,"winner")
expect(near(p.savings,2),"one kg savings")
p.packs[1].waste = "50"
expect(near(p.packs[1].rate,0.8),"half wasted")
expect(p.ranked.first?.id == a.id,"waste changes winner")
p.packs[1].unit = .l
expect(p.ranked.isEmpty,"no mass volume comparison")
p.packs[0].unit = .ml
expect(p.ranked.count == 2,"volume")
expect(near(p.packs[1].rate,0.8),"litres")
expect(near(Pack(price:"3",quantity:"6",unit:.pieces).rate,0.5),"pieces")
expect(Pack(price:"3",quantity:"1.5",unit:.pieces).rate == nil,"whole pieces")
expect(near(Pack(price:"4",quantity:"16",unit:.oz).rate,Pack(price:"4",quantity:"1",unit:.lb).rate ?? 0),"oz lb")
for x in ["0","-1","nan","","1e40","3.4.5",String(repeating:"9",count:300)] {
    expect(Pack(price:x,quantity:"3").rate == nil,"invalid price")
}
expect(number("1.500",locale:Locale(identifier:"de_DE")) == 1500,"grouping")
expect(number("1,50",locale:Locale(identifier:"de_DE")) == 1.5,"decimal")
expect(Pack(price:"1",quantity:"1",pay:"2").rate == nil,"pay too many")
expect(Pack(price:"1",quantity:"1",waste:"100").rate == nil,"no usable amount")
for n in [0,1,5,6] {
    expect(Product(packs:Array(repeating:a,count:n)).ranked.count == (n == 5 ? 5 : 0),"pack count")
}
expect(money(0.469) == "$0.47","round cents")
let empty = try Book.read(nil)
expect(empty.products.isEmpty,"empty")
let date = Calendar.current.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)) ?? Date()
p.record(at:date)
expect(p.stamp.contains("Feb 29"),"leap day")
p.packs[0].price = "4"
expect(p.change(p.packs[0])?.hasPrefix("Up") == true,"increase")
let saved = try Book(products:[p]).string()
let restored = try Book.read(saved)
expect(restored.products.first?.date == date,"date persisted")
expect(restored.products.first?.packs.first?.price == "4","draft persisted")
expect(restored.products.first?.saved?.first?.price == "3","baseline persisted")
p.record(at:date.addingTimeInterval(60))
expect(p.stamp.contains("Mar 1"),"midnight")
let legacy = try Book.read(#"{"products":[]}"#)
expect(legacy.products.isEmpty,"unversioned")
expect((try? Book.read("bad")) == nil,"corrupt storage")
var five = Book.example("Five packs").products.first ?? Product()
expectEqual(five.ranked.map(\.title),["Family","Bulk","Box","Bag","Small"])
five.packs[0].price = "1.00"
expectEqual(five.ranked.first?.title,"Small")
five.packs[0].waste = "70"
expectEqual(five.ranked.first?.title,"Family")
five.packs[1].pay = "3"
expectEqual(five.ranked.first?.title,"Bulk")
expectEqual(five.ranked.map(\.id).count,5)
