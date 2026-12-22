let date = Book.formatter("yyyy-MM-dd").date(from:"2026-12-22")!
expectEqual(Book.day(date,back:29),"2026-11-23")
expectEqual(Book.day(Book.formatter("yyyy-MM-dd").date(from:"2024-03-01")!,back:1),"2024-02-29")
expectEqual(Book.amount("1.500,25",locale:Locale(identifier:"vi_VN")),1500.25)
expectEqual(Book.amount("1,500.25",locale:Locale(identifier:"en_US")),1500.25)
for s in ["","-1","NaN","1e3","1000000000","1..2"] { expect(Book.amount(s) == nil,"invalid "+s) }
expectEqual(Book.amount("0"),0)
var b = Book()
b.rows = try Book.parse(sample("fx.json"),now:date)
print(b.points.count,b.points.last as Any)
for code in Book.codes where code != "EUR" {
    b.from = code
    expect(!b.points.isEmpty,code)
}
b.from = "USD"
b.to = "VND"
b.input = "123.45"
let rate = b.points.last!.rate
b.reverse()
expect(abs(b.points.last!.rate*rate-1)<0.000001,"inverse rate")
let saved = try JSONEncoder().encode(b)
let read = Book.restore(saved)
expectEqual(read.input,b.input)
expectEqual(read.points,b.points)
expectEqual(read.from,"VND")
expectEqual(Book.restore(Data()).from,"USD")
expect((try? Book.parse(Data("[]".utf8),now:date)) == nil,"empty")
expect((try? Book.parse(Data("invalid".utf8),now:date)) == nil,"bad")
let sampleBook = Book.preview(nil)
expectEqual(sampleBook.points.max(by:{$0.rate<$1.rate})?.day,"2026-06-09")
expect(abs(sampleBook.points.last!.rate*100-92.8)<0.0001,"conversion")
expect(Balance.tilt(1,2,0)>0 && Balance.tilt(2,1,0)<0,"tilts")
expect(Balance.tilt(1,1,0.1)>0 && Balance.tilt(1,1,0.3)<0,"wobble")
expectEqual(Balance.tilt(1,1,1),0)
expectEqual(compact(0.00003712, limit:8),"0.000037")
let fixture = Data("""
[{"date":"2026-11-22","base":"EUR","quote":"USD","rate":1.2},
 {"date":"2026-11-23","base":"EUR","quote":"USD","rate":1.1},
 {"date":"2026-12-19","base":"EUR","quote":"USD","rate":1.3},
 {"date":"2026-12-21","base":"EUR","quote":"USD","rate":0},
 {"date":"2026-12-23","base":"EUR","quote":"USD","rate":1.4}]
""".utf8)
let valid = try Book.parse(fixture, now:date)
expectEqual(valid.count,1)
expectEqual(valid.first?.date,"2026-11-23")
let roundTrip = read.points.last!.rate*rate
expect(abs(roundTrip-1)<0.000001,"restored inverse")
