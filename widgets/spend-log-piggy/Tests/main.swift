import Foundation
let us = Locale(identifier:"en_US")
expectEqual(cents(" 1,234.50 ",locale:us),123450)
expectEqual(cents("1.500,05",locale:Locale(identifier:"de_DE")),150005)
expectEqual(cents(".07",locale:us),7)
for bad in ["0","-2","3.141","12,34,567","abc","1e3","1000000000",""] { expect(cents(bad,locale:us) == nil,bad) }
let iso = ISO8601DateFormatter()
let zone = TimeZone(identifier:"America/New_York")!
let start = day(iso.date(from:"2024-03-10T05:00:00Z")!,zone:zone)
expectEqual(day(iso.date(from:"2024-03-11T04:00:00Z")!,zone:zone),start+1)
expectEqual(day(iso.date(from:"2024-03-11T03:59:59Z")!,zone:zone),start)
var b = Book()
b.advance(start)
b.allowance = 2000
b.roll = true
b.selected = 4
b.draft = "5"
b.log()
expectEqual(b.left,1500)
b.draft = "7"
expectEqual(Book.decode(b.encoded()),b)
b.advance(start+3)
expectEqual(b.left,7500)
expectEqual(b.past[start],500)
b.advance(start+3)
expectEqual(b.left,7500)
b.draft = "76"
b.log()
expectEqual(b.word,"Thin")
expectEqual(b.left,-100)
b.advance(start+4)
expectEqual(b.left,2000)
b.roll = false
b.advance(start+8)
expectEqual(b.extra,0)
expect(b.past[start] == nil,"week trimmed")
expectEqual(short(-1200000),"−12K")
let newYear = iso.date(from:"2026-12-31T17:00:00Z")!
let local = TimeZone(identifier:"Asia/Ho_Chi_Minh")!
expectEqual(day(newYear,zone:local),day(newYear.addingTimeInterval(-1),zone:local)+1)
expectEqual(day(newYear,zone:local),day(newYear,zone:zone)+1)
b.draft = "20"
b.log()
expectEqual(b.left,0)
expectEqual(b.word,"Plump")
b.draft = "0"
b.log()
expectEqual(b.purchases.count,1)
_ = b.purchases.popLast()
expectEqual(b.left,2000)
expectEqual(Book.decode(b.encoded()),b)
expectEqual(cents(money(2875)),2875)
