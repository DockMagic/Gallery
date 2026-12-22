import Foundation

let iso = ISO8601DateFormatter()
func stamp(_ text:String, _ zone:String) -> Int {
    Day.number(iso.date(from:text)!, zone:TimeZone(identifier:zone)!)
}
let utc = "Etc/UTC"
expectEqual(stamp("1970-01-01T00:00:00Z",utc),0)
expectEqual(Day.monday(0),-3)
expectEqual(Day.monday(-4),-10)
let leap = stamp("2024-02-29T12:00:00Z",utc)
expectEqual(Day.label(leap+1,format:"yyyy-MM-dd"),"2024-03-01")
let end = stamp("2023-12-31T16:59:59Z","Asia/Ho_Chi_Minh")
expectEqual(stamp("2023-12-31T17:00:00Z","Asia/Ho_Chi_Minh"),end+1)
expectEqual(Day.monday(end+1),end+1)
expectEqual(Day.monday(end),end-6)
expectEqual(Day.label(end+1,format:"yyyy-MM-dd"),"2024-01-01")
let zone = "America/New_York"
expectEqual(stamp("2024-03-11T04:00:00Z",zone)-stamp("2024-03-10T05:00:00Z",zone),1)
expectEqual(stamp("2024-11-04T04:59:59Z",zone),stamp("2024-11-03T04:00:00Z",zone))

let pasted = Batch(" \n  blue | sky | day \r\n東京\tTokyo\ninvalid\n  |empty\rleft\t \n ")
expectEqual(pasted.errors,[4,5,6])
expectEqual(pasted.pairs.count,2)
expectEqual(pasted.pairs[0].1,"sky | day")
expectEqual(pasted.pairs[1].0,"東京")
expectEqual(Batch("\n \t\n").pairs.count,0)
var catalog = Catalog()
expectEqual(catalog.total(1),0)
catalog.title = "    "
catalog.create()
expect(catalog.deck == nil,"empty name")
catalog.title = "  Atlas  "
catalog.create()
expectEqual(catalog.deck?.name,"Atlas")
catalog.title = "atlas"
catalog.create()
expectEqual(catalog.decks.count,1)
catalog.editor = .batch
catalog.paste = "one|two\nthree"
expectEqual(catalog.add(on:10),0)
expectEqual(catalog.deck?.cards.count,0)
catalog.paste += "|four"
expectEqual(catalog.add(on:10),2)
expectEqual(catalog.paste,"")
catalog.editor = .single
catalog.front = "  test  "
expectEqual(catalog.add(on:10),0)
catalog.back = "one"
expectEqual(catalog.add(on:10),1)
expectEqual(catalog.deck?.cards.last?.front,"test")
catalog.title = "New / deck"
catalog.create()
expectEqual(catalog.deck?.filename,"New - deck.csv")
catalog.front = "foo, \"bar\""
catalog.back = "a\nb"
expectEqual(catalog.add(on:0),1)
expectEqual(catalog.deck?.csv,"Front,Back,Box,Due\r\n\"foo, \"\"bar\"\"\",\"a\nb\",1,1970-01-01\r\n")
expectEqual(catalog.total(9),1)
expectEqual(catalog.total(10),4)
expectEqual(catalog.total(50),4)
var d = catalog.decks[1]
let id = d.cards[0].id
d.rate(UUID(),true,on:1)
expectEqual(d.cards[0].box,1)
var today = 5
for box in [2,3,4,5,5] {
    d.rate(id,true,on:today)
    expectEqual(d.cards[0].box,box)
    let due = today + (1 << (box-1))
    expectEqual(d.cards[0].due,due)
    d.rate(id,false,on:today)
    expectEqual(d.cards[0].box,box)
    expectEqual(d.due(due-1).count,0)
    expectEqual(d.due(due).count,1)
    today = due
}
expectEqual(d.history.map(\.promotions).reduce(0,+),4)
expectEqual(d.counts,[0,0,0,0,1])
expectEqual(d.weeks(today).count,8)
expectEqual(d.weeks(today).last?.counts,d.counts)
expectEqual(d.weeks(today).last?.promotions,0)
expectEqual(d.weeks(today)[6].counts,d.counts)
d.rate(id,false,on:today)
expectEqual(d.cards[0].box,1)
expectEqual(d.cards[0].due,today+1)
expectEqual(d.weeks(today).last?.counts,[1,0,0,0,0])
catalog.decks[1] = d
catalog.editing = id
catalog.front = "=SUM(1,2)"
catalog.back = "A"
expectEqual(catalog.add(on:today),1)
expectEqual(catalog.deck?.cards.count,1)
expectEqual(catalog.deck?.cards[0].due,today+1)
expect(catalog.deck!.csv.contains("'=SUM"),"protect formula fields")
catalog.paste = "draft | answer"
catalog.editor = .batch
let bytes = try! JSONEncoder().encode(catalog)
let decoded = try! Catalog.decode(bytes)
expect(decoded == catalog,"deck selection, draft, box dates, and snapshots round trip")
expect((try? Catalog.decode(Data("bad".utf8))) == nil,"reject broken bytes")
catalog.index = 100
let invalid = try! JSONEncoder().encode(catalog)
expect((try? Catalog.decode(invalid)) == nil,"reject invalid index")
catalog.index = 1
catalog.decks[1].cards[0].box = 6
let invalidBox = try! JSONEncoder().encode(catalog)
expect((try? Catalog.decode(invalidBox)) == nil,"reject invalid box")

var batchDeck = Catalog(title:"Physics")
batchDeck.create()
batchDeck.front = "Question in progress"
batchDeck.editor = .batch
batchDeck.paste = (1...1000).map { "Question \($0) | Answer \($0)" }.joined(separator:"\r\n")
expectEqual(batchDeck.add(on:leap),1000)
expectEqual(batchDeck.front,"Question in progress")
expectEqual(batchDeck.total(leap-1),0)
expectEqual(batchDeck.total(leap),1000)
expectEqual(batchDeck.deck?.counts,[1000,0,0,0,0])
expectEqual(batchDeck.deck?.weeks(leap).first?.counts,[0,0,0,0,0])
let first = batchDeck.decks[0].cards[0].id
batchDeck.decks[0].rate(first,true,on:leap)
expectEqual(batchDeck.total(leap),999)
expectEqual(batchDeck.total(leap+2),1000)
expectEqual(batchDeck.decks[0].due(leap+2).last?.id,first)
expectEqual(batchDeck.deck?.weeks(leap).last?.promotions,1)
let mass = try! JSONEncoder().encode(batchDeck)
let restored = try! Catalog.decode(mass)
expect(batchDeck == restored,"bulk deck restored")
