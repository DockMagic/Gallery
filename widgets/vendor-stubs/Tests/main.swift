import Foundation

expectEqual(Terms.cents(" 12.3 "),1230)
expectEqual(Terms.cents("999999999999.99"),Terms.ceiling)
for bad in ["","-1","1.234","1e7","NaN","1,2",String(repeating:"9",count:500),"1000000000000"] {
    expect(Terms.cents(bad)==nil,"reject \(bad.prefix(12))")
}
expectEqual(Terms.money(130000),"$1,300")
expectEqual(Terms.money(105),"$1.05")
expect(Terms.date("2025-02-29")==nil,"reject non leap")
expect(Terms.date("2024-04-31")==nil,"reject overflow")
expectEqual(Terms.reminder("2024-03-07").map(Terms.iso),"2024-02-29")
let now=Terms.date("2024-01-31") ?? Date()
expectEqual(Terms.days("2024-02-01",from:now.addingTimeInterval(14*3600)),1)
expectEqual(Terms.days("2024-02-01",from:now.addingTimeInterval(15*3600)),0)
expectEqual(Terms.label(-1),"1 day overdue")
var ledger=Book()
expect(ledger.queue.isEmpty,"starts empty")
let first=Stub(amount:"45.90",due:"2024-01-30")
ledger.draft=Vendor(name:"Flowers",total:"100",deposit:"10",rows:[Stub(amount:"44.10",due:"2024-02-12"),first])
expect(ledger.commit(),"balanced")
ledger.budget="99"
expectEqual(ledger.over,100)
expectEqual(ledger.queue.first?.stub.id,first.id)
expect(!ledger.tick(first.id,"2024-02-01",now:now),"no future paid")
expect(ledger.tick(first.id,"2024-01-31",now:now),"paid")
expect(!ledger.tick(first.id,"2024-01-31",now:now),"no duplicate")
expectEqual(ledger.paid,5590)
expectEqual(ledger.vendors.first?.balance,4410)
ledger.draft=Vendor(name:"Venue",total:"100",deposit:"101")
expect(!ledger.commit(),"overpaid")
ledger.draft?.deposit="99"
expect(!ledger.commit(),"missing instalment")
do {
    let copy=try Book.read(ledger.encoded())
    expectEqual(copy.draft?.name,"Venue")
    expectEqual(copy.paid,5590)
    expectEqual(copy.vendors.first?.rows.last?.paid,"2024-01-31")
    let old=try Book.read("{\"vendors\":[]}")
    expect(old.queue.isEmpty,"legacy")
} catch {expect(false,"round trip")}
expect((try? Book.read("bad"))==nil,"corrupt data")
expect((try? Book.read("{\"vendors\":[],\"version\":9}"))==nil,"future schema")

