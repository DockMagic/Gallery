import Foundation

let check = Dinner.sample
let result = Split(check)
expectEqual(result.tax,633)
expectEqual(result.tip,1341)
expectEqual(result.total,9424)
expectEqual(result.average,2356)
expectEqual(check.guests.map { result.owed[$0.id] ?? -1 }, [2119,3036,2245,2024])
expect(result.summary(check)?.contains("Alex — $21.19") == true, "summary includes exact shares")
expect(result.summary(check)?.contains("Total $94.24") == true, "summary total")
expect(result.summary(check)?.contains("Lemonade $9.00 — Alex, Riley") == true, "only the people who ate it")
expect(Split(Dinner()).summary(Dinner()) == nil,"no empty summary")
expectEqual(Tender.vnd.money(1530200),"₫1,530,200")
expectEqual(Tender.usd.money(9),"$0.09")
expectEqual(Tender.eur.money(120201),"€1,202.01")
for (input,wanted) in [("1.500",150000),("1,500",150000),(" 1,500.20 ",150020),("1.500,20",150020),(",5",50),(".05",5),("12",1200),("0",0)] {
    expectEqual(readNumber(input) ?? -1,wanted)
}
expectEqual(readNumber("2.500.000",places:0) ?? 0,2500000)
for bad in ["1,2,3","0.005","4.2.2","-3", "+4","12.","", "two","1e5","99999999999999999999999999", "11,22.50"] {
    expect(readNumber(bad) == nil,"invalid input \(bad)")
}
expect(readNumber("12.50",places:0) == nil,"whole units only")
expect(Dinner.rate("100.01") == nil && Dinner.rate("100") == 10000 && Dinner.rate("") == 0,"percentage range")
var bill = Dinner(currency:.usd)
for name in ["A","B","C"] { bill.guestDraft = name; _ = bill.saveGuest() }
bill.guestDraft = " a "
expect(bill.duplicate && bill.saveGuest() == nil,"duplicate names")
bill.dishDraft = "Soup"
bill.priceDraft = "10"
let soup = bill.saveDish()!
expect(!Split(bill).complete,"unassigned")
for g in bill.guests { bill.assign(soup,to:g.id,toggle:false); bill.assign(soup,to:g.id,toggle:false) }
expectEqual(bill.guests.map { Split(bill).owed[$0.id]! },[334,333,333])
bill.assign(soup,to:bill.guests[1].id,toggle:true)
expectEqual(bill.guests.map { Split(bill).owed[$0.id]! },[500,0,500])
bill.editingDish = soup
bill.dishDraft = "Soup and bread"
bill.priceDraft = "10.01"
expect(bill.saveDish() == soup && bill.dishes[0].seats.count == 2,"edits preserve assignments")
bill.removeGuest(bill.guests[0].id)
expectEqual(bill.dishes[0].seats.count,1)
bill.tax = "50"
bill.tip = "50"
expectEqual(Split(bill).total,2003)
bill.tax = "oops"
expect(!Split(bill).complete,"invalid rates block copy")
bill.editingGuest = bill.guests[0].id
bill.guestDraft = "One"
bill.dishDraft = "Half entered"
bill.priceDraft = "1."
let saved = try! JSONEncoder().encode(bill)
let restored = try! JSONDecoder().decode(Dinner.self,from:saved)
expect(restored == bill,"saved drafts, amounts, IDs, assignments and rates")
expect((try? JSONDecoder().decode(Dinner.self,from:Data("broken".utf8))) == nil,"corrupt storage")
for count in 1...16 {
    var d = Dinner(currency:.vnd,tax:"8,25",tip:"20")
    for i in 1...count { d.guestDraft = "Guest \(i)"; _ = d.saveGuest() }
    let all = Set(d.guests.map(\.id))
    d.dishes = [Dish(name:"Dinner",price:999999999,seats:all)]
    let largest = Split(d)
    expectEqual(largest.owed.values.reduce(0,+),largest.total)
    expect(largest.owed.values.max()! - largest.owed.values.min()! <= 1,"equal division")
    d.dishes = []
    for i in 1...50 {
        let group = d.guests.suffix(i%count+1)
        d.dishes.append(Dish(name:"Dish",price:i*i+1,seats:Set(group.map(\.id))))
        let split = Split(d)
        expectEqual(split.owed.values.reduce(0,+), split.total)
    }
}
print("Passed mixed and equal splits for 1–16 seats, decimal input, edits, exact summary and saved state.")
