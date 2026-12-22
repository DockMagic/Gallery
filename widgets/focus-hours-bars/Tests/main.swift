import Foundation
let midnight = Hours.cal.date(from:DateComponents(year:2024,month:1,day:1))!
let sun = midnight.addingTimeInterval(-10)
expectEqual(Hours.key(Hours.monday(sun)),"2023-12-25")
expectEqual(Hours.monday(midnight),midnight)
expectEqual(Hours.key(Hours.day(Hours.cal.date(from:DateComponents(year:2024,month:3,day:1))!,-1)),"2024-02-29")
var book = Hours()
book.toggle(midnight)
expect(book.since == nil,"empty")
book.draft = "    "
book.add()
expect(book.names.isEmpty,"trim")
book.draft = "  I, \"Art\" "
book.add()
book.draft = "i, \"art\""
book.add()
expectEqual(book.names.count,1)
book.toggle(sun)
book.tick(midnight.addingTimeInterval(10))
expectEqual(book.totals(Hours.monday(sun)),[10])
expectEqual(book.totals(midnight),[10])
for n in 1...119 { book.tick(midnight.addingTimeInterval(Double(n*15+10))) }
book.tick(midnight.addingTimeInterval(1799))
expectEqual(book.totals(midnight)[0]/1800,0)
book.goal = 35
book.draft = "=4"
let encoded = try! JSONEncoder().encode(book)
var restored = try! JSONDecoder().decode(Hours.self,from:encoded)
expectEqual(restored.goal,35)
expectEqual(restored.elapsed,1809)
restored.toggle(midnight.addingTimeInterval(1800))
restored.add()
expectEqual(restored.selected,1)
expectEqual(restored.totals(midnight),[1800,0])
expect(restored.csv(midnight).contains("\"I, \"\"Art\"\"\",1800,0.5000,1"),"quoted")
expect(restored.csv(midnight).contains("\"'=4\""),"safe")
restored.toggle(midnight)
restored.tick(midnight.addingTimeInterval(46))
expect(restored.since == nil && restored.elapsed == 0,"pause")
restored.toggle(midnight)
restored.tick(sun)
expect(restored.since == nil,"clock reversal")
expectEqual(duration(3661),"1h 1m")
