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
checkRoundTrip(b)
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
checkRoundTrip(b)
expectEqual(cents(money(2875)),2875)

func checkRoundTrip(_ book: Book) {
    do {
        let saved = try book.encoded()
        expectEqual(Book.decode(saved), book)
    } catch {
        expect(false, "Could not encode ledger")
    }
}

enum SaveError: Error { case rejected }
final class RejectingEncoder: JSONEncoder, @unchecked Sendable {
    override func encode<T: Encodable>(_ value: T) throws -> Data {
        throw SaveError.rejected
    }
}
do {
    _ = try b.encoded(using: RejectingEncoder())
    expect(false, "Encoding failure must reach the save handler")
} catch SaveError.rejected {
    checkRoundTrip(b)
} catch {
    expect(false, "Unexpected encoding error")
}

var pigBook = Book(allowance:2000,extra:1000)
expectEqual(pigBook.pigWidth,1)
pigBook.draft = "15"
pigBook.log()
let halfWidth = pigBook.pigWidth
expect(abs(halfWidth - 0.84) < 0.001,"half of available budget with carry")
pigBook.draft = "15"
pigBook.log()
expect(pigBook.pigWidth < halfWidth,"slimmer at zero")
let emptyWidth = pigBook.pigWidth
pigBook.draft = "50"
pigBook.log()
expect(pigBook.pigWidth < emptyWidth && pigBook.pigWidth >= 0.58,"thin remains visible")
expectEqual(Book().pigWidth,1)
expect(Deposit(0).y < Deposit(0.2).y && Deposit(0.2).y < Deposit(0.4).y,"coin falls")
expect(Deposit(0).coin > Deposit(0.35).coin,"coin shrinks")
expect(abs(Deposit(0.4).y + 0.30) < 0.001,"coin reaches slot")
for t in [0.4,0.5,0.8,1.0] { expectEqual(Deposit(CGFloat(t)).coin,0) }
expect(Deposit(0.48).shake > 0 && Deposit(0.6).shake < 0,"shake changes direction")
expect(Deposit(0.55).squash > 0 && Deposit(0.85).squash < 0,"squash and rebound")
expectEqual(Deposit(1).shake,0)
expectEqual(Deposit(1).squash,0)
