let json = #"[{"pages":1},[{"country":{"id":"US"},"indicator":{"id":"FP.CPI.TOTL"},"date":"2023","value":139.735793563259},{"country":{"id":"US"},"indicator":{"id":"FP.CPI.TOTL"},"date":"2024","value":143.857336014607},{"country":{"id":"US"},"indicator":{"id":"FP.CPI.TOTL"},"date":"2025","value":null}]]"#
let prices = (try? IndexBook.decode(Data(json.utf8),country:"US")) ?? [:]
expect(prices.count == 2 && prices[2025] == nil,"null year unavailable")
expect((try? IndexBook.decode(Data(json.utf8),country:"GB")) == nil,"reject wrong country")
expect((try? IndexBook.decode(Data("{}".utf8),country:"US")) == nil,"bad response")
expect(IndexBook.ranges([1999,2000,2002]) == "1999–2000, 2002","gap across century")
expect(IndexBook.ranges([]).isEmpty,"empty years")
var t = Trip(country:"US",amount:"100",from:2023,to:2024,title:"Test")
expect(t.result(prices).map{IndexBook.percent($0.annual ?? 0)} == "+2.9%","US annual average inflation rounds to 2.9 percent")
expect(t.result([2023:100]) == nil,"never extrapolate")
t.from = 2022
let known = [2022:100.0,2024:121.0]
let r = t.result(known)
expect(r?.value == 121,"two years of ten percent")
expect(abs((r?.annual ?? 0)-10)<0.0001,"geometric mean")
expect(t.result([2022:50,2024:100])?.power == -50,"doubling halves buying power")
t.from = 2024
t.to = 2022
t.amount = "121"
expect(abs((t.result(known)?.value ?? 0)-100)<0.0001,"backwards amount")
expect(abs((t.result(known)?.annual ?? 0)-10)<0.0001,"historical inflation independent of direction")
t.to = 2024
expect(t.result(known)?.annual == nil && t.result(known)?.value == 121,"same year")
expect(IndexBook.number(" 1,234.56 ") == 1234.56,"grouping")
for bad in ["","1,2","NaN","1e8","-1","0","1.345",String(repeating:"9",count:500)] {
    expect(IndexBook.number(bad) == nil,"invalid price "+String(bad.prefix(8)))
}
expect(IndexBook.number("1000000000000000") == 1e15,"maximum")
expect(IndexBook.money(12.3) == "12.30","cents")
var b = Ledger()
b.save()
expect(b.saved.isEmpty,"empty draft")
b.cache["US"] = known
b.draft = t
b.save()
b.draft.title = "Edited"
b.save()
expect(b.saved.count == 1 && b.saved.first?.title == "Edited","edit in place")
let data = try? JSONEncoder().encode(b)
let restored = data.flatMap{try? JSONDecoder().decode(Ledger.self,from:$0)}
expect(restored?.saved.first?.id == t.id && restored?.prices == known,"offline round trip")
b.remove(t.id)
expect(b.saved.isEmpty && b.draft.country.isEmpty,"clear last deletion")
expect(IndexBook.percent(-30.49) == "−30.5%","shared percentage precision")
expect((t.result([2024:10])?.scale ?? 0) == 0.8,"neutral basket")
t.from = 2022
expect((t.result(known)?.scale ?? 1) < 0.8,"shrinks when prices rise")
expect((t.result([2022:100,2024:50])?.scale ?? 0) > 0.8,"grows when prices fall")
expect((try? JSONDecoder().decode(Ledger.self,from:Data("broken".utf8))) == nil,"reject unreadable storage")
let notice = #"[{"message":[{"id":"120","key":"Invalid value","value":"The provided parameter value is not valid"}]}]"#
let absent = #"[{"page":0,"pages":0,"total":0},null]"#
expect((try? IndexBook.decode(Data(notice.utf8), country:"AQ"))?.isEmpty == true,"unsupported country notice")
expect((try? IndexBook.decode(Data(absent.utf8), country:"TW"))?.isEmpty == true,"zero pages means no series")
expect((try? IndexBook.decode(Data(notice.replacingOccurrences(of:"120",with:"500").utf8), country:"AQ")) == nil,"other errors still fail")
var history = Ledger()
history.cache["US"] = known
history.draft = Trip(country:"US",amount:"100",from:2022,to:2024)
let firstID = history.draft.id
history.save()
history.draft = Trip()
expect(history.tileTrip?.id == firstID,"New retains comparison")
history.select("US")
history.draft.amount = "200"
expect(history.tileTrip?.amount == "200","complete draft replaces saved")
history.draft.amount = ""
expect(history.tileTrip?.amount == "200","retyping retains last valid value")
let historyData = try? JSONEncoder().encode(history)
let recovered = historyData.flatMap{try? JSONDecoder().decode(Ledger.self,from:$0)}
expect(recovered?.tileTrip?.amount == "200","incomplete draft survives restart with tile")
history.draft = history.saved.first ?? Trip()
history.draft = Trip()
history.remove(firstID)
expect(history.tileTrip == nil,"delete clears retained comparison")
expect(IndexBook.tileMoney(143.857336) == "143.86","equivalent on tile")
expect((r?.groceries ?? 8) < 8,"less buying power lowers groceries")
expect(t.result([2022:50,2024:100])?.buyingWords == "50% less","plain side tile loss")
expect(t.result([2022:100,2024:50])?.buyingWords == "100% more","plain side tile gain")
expect(ResultPrice(value:100,ratio:1,years:0).groceries == 8,"neutral basket has eight items")
expect(ResultPrice(value:143.857336,ratio:1.43857336,years:14).groceries == 6,"2010 to 2024 leaves six items")
expect(ResultPrice(value:100,ratio:10.0/3,years:20).groceries == 2,"70 percent less leaves two items")
expect(ResultPrice(value:50,ratio:0.5,years:-10).groceries == 16,"double power keeps all sixteen including overflow")
expect(ResultPrice(value:2000,ratio:20,years:25).groceries == 0,"under half an item rounds to zero")
expect(Ledger.preview(.failed).tileTrip == nil && Ledger.preview(.empty).tileTrip == nil && Ledger.preview(.loading).tileTrip == nil,"no groceries for unavailable results")
