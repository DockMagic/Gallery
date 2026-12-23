let date = Book.formatter("yyyy-MM-dd").date(from:"2026-12-22")!
expectEqual(Book.day(date,back:29),"2026-11-23")
expectEqual(Book.day(Book.formatter("yyyy-MM-dd").date(from:"2024-03-01")!,back:1),"2024-02-29")
expectEqual(Book.amount("1.500,25",locale:Locale(identifier:"vi_VN")),1500.25)
expectEqual(Book.amount("1,500.25",locale:Locale(identifier:"en_US")),1500.25)
for s in ["","-1","NaN","1e3","1000000000","1..2"] { expect(Book.amount(s) == nil,"invalid "+s) }
expectEqual(Book.amount("0"),0)
// Trimmed from https://api.frankfurter.dev/v2/rates on 2026-12-23.
let response = """
[{"date":"2026-12-23","base":"EUR","quote":"USD","rate":1.0699},
 {"date":"2026-12-23","base":"EUR","quote":"VND","rate":27909}]
"""
let asOf = Book.formatter("yyyy-MM-dd").date(from:"2026-12-23")!
var b = Book()
b.rows = try Book.parse(Data(response.utf8),now:asOf)
expectEqual(b.rows.count,2)
expectEqual(b.points,[Point(day:"2026-12-23",rate:1/1.0699)])
let broken = String(response.dropLast())
for body in [broken, "[]", ""] {
    expect((try? Book.parse(Data(body.utf8),now:asOf)) == nil,"reject invalid response: "+body)
}

// Exercise every supported currency independently of the short service response.
var catalog = Book()
catalog.rows = Book.codes.filter { $0 != "EUR" }.map {
    Quote(date:"2026-12-23",base:"EUR",quote:$0,rate:2)
}
for code in Book.codes where code != "EUR" {
    catalog.from = code
    expectEqual(catalog.points.first?.rate,0.5)
}
b.from = "USD"
b.to = "VND"
b.input = "123.45"
let rate = 27909 / 1.0699
expectEqual(b.points,[Point(day:"2026-12-23",rate:rate)])
b.reverse()
expectEqual(b.points,[Point(day:"2026-12-23",rate:1.0699/27909)])
let saved = try JSONEncoder().encode(b)
let read = Book.restore(saved)
expectEqual(read.input,b.input)
expectEqual(read.points,b.points)
expectEqual(read.from,"VND")
expectEqual(Book.restore(Data()).from,"USD")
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
let roundTrip = (read.points.last?.rate ?? 0)*rate
expect(abs(roundTrip-1)<0.000001,"restored inverse")
