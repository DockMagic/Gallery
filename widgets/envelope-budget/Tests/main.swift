import Foundation
let utc = TimeZone(secondsFromGMT:0)!
func today(_ s:String, _ zone:TimeZone = utc) -> Today {
    Today(ISO8601DateFormatter().date(from:s)!,zone:zone)
}
let leap = today("2024-02-01T00:00:00Z")
expectEqual(leap.daysLeft,29)
expectEqual(today("2025-02-01T00:00:00Z").daysLeft,28)
expectEqual(today("2024-02-29T23:59:59Z").daysLeft,1)
expectEqual(today("2024-03-10T12:00:00Z",TimeZone(identifier:"America/New_York")!).daysLeft,22)
let next = today("2026-12-31T17:00:00Z",TimeZone(identifier:"Asia/Ho_Chi_Minh")!)
expectEqual(next.month.key,"2027-01")
expectEqual(next.month.offset(-1).key,"2026-12")
expectEqual(next.month.offset(-1).offset(1).title,"January 2027")
expectEqual(next.daysLeft,31)
let usd = UnitOfCash.USD
let us = Locale(identifier:"en_US")
let vn = Locale(identifier:"vi_VN")
let de = Locale(identifier:"de_DE")
expectEqual(usd.parse(".09",locale:us),9)
expectEqual(usd.parse(" 1,500.4 ",locale:us),150040)
expectEqual(usd.parse("1.500,03",locale:de),150003)
expectEqual(UnitOfCash.VND.parse("1.500",locale:vn),1500)
expectEqual(UnitOfCash.VND.parse("1 500",locale:vn),1500)
expectEqual(UnitOfCash.VND.parse("1,5",locale:vn),nil)
expectEqual(usd.parse("12,34,567.89",locale:Locale(identifier:"en_IN")),123456789)
for invalid in ["","   ","+1","-2","1..0","1.000","1.2.3","1000,000","1,00","1,","1 2","NaN","4e2","999999999999999999999999999","10000000000","1$"] {
    expect(usd.parse(invalid,locale:us) == nil, "invalid input \(invalid)")
}
for u in UnitOfCash.allCases {
    for n in [0,1,90,1234,19880901,UnitOfCash.limit] {
        expectEqual(u.parse(u.raw(n)),n)
    }
}
expectEqual(usd.money(3005),"$30.05")
expectEqual(usd.short(150099),"$1.5K")
expectEqual(UnitOfCash.VND.short(2520123),"₫2.5M")
var plan = Plan(nil)
plan.unit = .USD
expect((try? plan.result(nil)) == nil,"blank")
plan.income = "500"
plan.rows[0].name = "Food"
plan.rows[0].amount = "300"
plan.rows[1].name = " food "
plan.rows[1].amount = "150"
expect((try? plan.result(nil)) == nil,"duplicate")
plan.rows[1].name = "Fun"
plan.rows[1].amount = "201"
expect((try? plan.result(nil)) == nil,"overallocated")
plan.rows[1].amount = "150"
expectEqual(plan.free,5000)
var b = try! plan.result(nil)
expectEqual(b.pockets.count,2)
expectEqual(b.remaining,45000)
expectEqual(b.daily(19),2368)
expectEqual(b.daily(1),45000)
let a = b.pockets[0].id, z = b.pockets[1].id
expectEqual(b.lowest?.id,z)
let clean = b
func entry(_ amount:Int,_ dest:UUID? = nil,day:Int = 10) -> Entry {
    Entry(day:day, from:a, to:dest, amount:amount)
}
for e in [entry(30001),entry(-1),entry(0),entry(1,a),entry(1,UUID()),entry(1,nil,day:0),entry(1,nil,day:32),entry(30001,z)] {
    expect(b.record(e) != nil,"reject invalid")
    expectEqual(b,clean)
}
expectEqual(b.record(entry(11000)),nil)
expectEqual(b.lowest?.id,a)
expectEqual(b.remaining,34000)
expectEqual(b.record(entry(9000,z)),nil)
expectEqual(b.remaining,34000)
expectEqual(b.pocket(a)?.balance,10000)
expectEqual(b.pocket(z)?.balance,24000)
expectEqual(b.allocated,45000)
var edit = Plan(b)
expectEqual(try! edit.result(b),b)
edit.rows[0].amount = "1"
expect((try? edit.result(b)) == nil,"spent protected")
edit.rows.removeFirst()
expect((try? edit.result(b)) == nil,"keep source")
let snapshot = b
expectEqual(b.undo(),nil)
expectEqual(b.undo(),nil)
expectEqual(b,clean)
expect(b.undo() != nil,"no undo on empty")
expectEqual(b.record(entry(30000)),nil)
expectEqual(b.lowest?.balance,0)
expect(b.record(entry(1)) != nil,"empty guard")
var ledger = Ledger()
ledger.months[leap.month.key] = snapshot
ledger.plans[next.month.key] = plan
ledger.tickets[leap.month.key] = Ticket(source:a,destination:z,amount:"7")
let restored = try! Ledger.decode(JSONEncoder().encode(ledger))
expectEqual(restored.months[leap.month.key],snapshot)
expectEqual(restored.tickets[leap.month.key]?.amount,"7")
expectEqual(restored.plans[next.month.key]?.rows.first?.name,"Food")
expectEqual(restored.months[next.month.key],nil)
expect((try? Ledger.decode(Data("bad".utf8))) == nil,"bad data does not load")
expect((try! Ledger.decode(nil)).months.isEmpty,"first run")
var quote = snapshot
quote.pockets[0].name = "Food, \"hot\""
quote.pockets[1].name = "=10"
let csv = quote.csv(leap.month)
expect(csv.contains("2024-02-10,USD,Move,\"Food, \"\"hot\"\"\",\"'=10\",90.00"),"CSV quoting")
expect(csv.contains("2024-02-10,USD,Spend,"),"date and type")
expect(csv.contains("210.00,110.00,100.00"),"summary")
expectEqual(csv.components(separatedBy:"\r\n").count,8)

var adjusted = snapshot
adjusted.pockets[1].allocation = 200
let beforeUndo = adjusted
expect(adjusted.undo() != nil,"cannot undo a transfer if the plan no longer covers it")
expectEqual(beforeUndo,adjusted)
expectEqual(snapshot.daily(31),1096)
expectEqual(UnitOfCash.VND.raw(1234567,csv:true),"1234567")
expectEqual(UnitOfCash.USD.raw(1234567,csv:true),"12345.67")
expectEqual(UnitOfCash.USD.short(1,tiny:true),"<$1")
expectEqual(Budget(unit:.USD,income:1,pockets:[]).lowest,nil)
var activity = clean
for n in 1...120 {
    let e = Entry(day:n%28+1,from:n%2 == 0 ? a:z,to:n%2 == 0 ? z:a,amount:n)
    expect(activity.record(e) == nil, "move \(n)")
}
expectEqual(activity.remaining,clean.remaining)
expectEqual(activity.allocated,clean.allocated)
for _ in 1...120 { expectEqual(activity.undo(),nil) }
expectEqual(activity,clean)

