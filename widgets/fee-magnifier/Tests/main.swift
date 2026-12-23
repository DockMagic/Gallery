import Foundation

let pair = Pair(from: "GBP", to: "INR")
let now = Lookup(pair: pair, day: nil)
let past = Lookup(pair: pair, day:"2025-02-01")
let recent = #"{"amount":1.0,"base":"GBP","date":"2026-12-23","rates":{"INR":118.49}}"#
let saturday = #"{"amount":1.0,"base":"GBP","date":"2025-01-31","rates":{"INR":107.63}}"#
expect(now.url == "https://api.frankfurter.dev/v1/latest?from=GBP&to=INR", "send only the chosen pair")
expect(past.url == "https://api.frankfurter.dev/v1/2025-02-01?from=GBP&to=INR", "dated lookup uses the offer day")
let friday = Reference(pair:pair,day:"2025-01-31",rate:Decimal(10763)/100)
expect(past.read(saturday) == friday,"Saturday returns Friday's last publication")
expect(Lookup(pair:pair,day:"2026-12-23").read(recent)?.rate == Decimal(11849)/100, "Frankfurter rate is INR per GBP")
expect(abs(Decimal(991450)/8367 - Decimal(11849)/100) < Decimal(1)/100,"ECB 23 Dec 2026 cross from 99.1450 INR and 0.83670 GBP per EUR agrees within a paisa")
expect(past.read(recent) == nil,"no future rate for past date")
expect(past.read("bad JSON") == nil,"unreadable network response")
expect(past.read(saturday.replacingOccurrences(of:"GBP",with:"EUR")) == nil,"wrong base")
expect(past.read(saturday.replacingOccurrences(of:"INR",with:"USD")) == nil,"wrong quote")
expect(past.read(saturday.replacingOccurrences(of:"107.63",with:"0")) == nil,"zero rate")
expect(past.read(saturday.replacingOccurrences(of:"1.0,",with:"4.0,")) == nil,"reject non-unit quote")
expect(!Pair(from:"GBP",to:"GBP").valid,"identical currencies")
expect(!Pair(from:"GBP",to:"ABC&junk").valid,"unknown currency")
expect(Pair.codes.count == 30 && Set(Pair.codes).count == 30,"29 ECB quotes plus euro")
expect(Days.date("2024-02-29") != nil && Days.date("2025-02-29") == nil,"leap day validation")
expect(Days.date("2025-04-31") == nil && Days.date("2025-13-30") == nil,"invalid month and day")
if let end = Days.date("2024-01-31"), let dec = Days.date("2024-12-31") {
    expect(Days.key(Days.first(end,offset:1)) == "2024-02-01","calendar moves from Jan 31 to February")
    expect(Days.key(Days.first(dec,offset:1)) == "2025-01-01","midnight at year boundary")
    expect(Days.key(Days.first(dec,offset:-1)) == "2024-11-01","back from end of year")
} else { expect(false,"build sample dates") }
let en = Locale(identifier:"en_US")
let de = Locale(identifier:"de_DE")
expect(Figures.parse("1,500.40",locale:en) == Decimal(15004)/10,"grouped English money")
expect(Figures.parse("1.500",locale:de) == 1500,"grouped German money")
expect(Figures.parse("1.500,40",locale:de) == Decimal(15004)/10,"localized cents")
expect(Figures.parse("0,000041",rate:true) == Decimal(41)/1000000,"small rate and comma decimal")
expect(Figures.parse("1,0,0",locale:en) == nil,"invalid grouping")
expect(Figures.parse("1.239",locale:en) == nil,"extra cents")
expect(Figures.parse("-.2") == nil && Figures.parse("-2") == nil,"reject negative fees")
expect(Figures.parse("1e99") == nil && Figures.parse("NaN") == nil,"no special values")
expect(Figures.parse(String(repeating:"9", count:10000)) == nil,"huge paste rejected")
expect(Figures.parse("999999999999999.99") != nil && Figures.parse("1000000000000000") == nil,"money input boundary")
expect(Figures.parse("9999999.9999999999",rate:true) != nil && Figures.parse("10000000",rate:true) == nil,"rate boundary")
expect(Figures.money(1234) == "1,234.00","two cents digits and grouping")
expect(Figures.money(Decimal(1005)/1000) == "1.01","round half up")
expect(Figures.money(-Decimal(1)/1000) == "0.00","no negative zero")
expect(Figures.rate(Decimal(42526)/1000000000) == "0.000042526","preserve small rates with five significant digits")
expect(Figures.money(Decimal(999999999999999)*100000) == "99,999,999,999,999,900,000.00","preserve money beyond binary precision")
// At 100 vs 98 INR, each 100 pounds loses two pounds of value.
let onTop = ResultLine(amount:500,rate:98,fee:5,reference:100,deducted:false)
expect(onTop?.benchmark == 50000,"no-fee ECB payout")
expect(onTop?.received == 49000,"fee paid separately")
expect(onTop?.markup == 2,"hidden markup excludes flat fee")
expect(onTop?.cost == 15,"505 paid minus 490 pounds of value received")
let net = ResultLine(amount:500,rate:98,fee:5,reference:100,deducted:true)
expect(net?.received == 48510,"495 pounds converted at 98")
expect(net?.cost == Decimal(149)/10,"500 less 485.10 of value received")
expect(ResultLine(amount:100,rate:101,fee:0,reference:100,deducted:true)?.cost == -1,"better-than-reference rate is signed")
expect(ResultLine(amount:500,rate:98,fee:0,reference:100,deducted:false)?.cost == 10,"no fee can still cost money")
expect(ResultLine(amount:50,rate:10,fee:50,reference:10,deducted:true) == nil,"deduction must leave a positive conversion")
expect(ResultLine(amount:0,rate:10,fee:0,reference:10,deducted:true) == nil,"zero principal")
expect(ResultLine(amount:100,rate:0,fee:0,reference:10,deducted:true) == nil,"zero offered rate")
expect(ResultLine(amount:100,rate:10,fee:0,reference:0,deducted:true) == nil,"zero reference")
var store = BookStore()
expect((try? store.write(Book())) == nil,"cannot save before reading")
var book = (try? store.read(nil)) ?? Book()
expect(book.saved.isEmpty && !book.draft.complete && book.draft.filled == 0,"empty first run")
book.draft.pair = pair
book.draft.amount = "500"
book.draft.offers[1].fee = "7"
expect(!book.draft.complete,"a fee without a rate is unfinished")
book.draft.offers[0] = Offer(name:"Counter",rate:"100",fee:"")
book.draft.offers[1].rate = "101"
book.draft.offers[2].rate = "102"
expect(book.draft.complete && book.draft.filled == 3,"three offers, optional fee and names")
expect(book.draft.result(3,friday) == nil,"out of range offer")
let didSave = book.save(friday,today:"2025-02-01")
expect(didSave && book.saved.first?.sheet.day == "2025-02-01","freeze the offer date")
expect(book.saved.first?.sheet.pin == friday && book.draft.pair == pair && book.draft.filled == 0,"retain quote and usual pair separately")
book.draft.amount = "99"
book.edit = book.saved.first
book.current.amount = "750"
book.latest = friday
var restarted = BookStore()
let raw = try? store.write(book)
let recovered = try? restarted.read(raw)
expect(raw != nil && recovered == book,"write persisted document and restore all fields in a new store")
expect(recovered?.edit?.sheet.amount == "750" && recovered?.draft.amount == "99","pending edits survive independently")
let updated = book.save(friday,today:"2025-02-02")
expect(updated && book.saved.count == 1 && book.saved.first?.sheet.amount == "750","editing replaces the original")
if let id = book.saved.first?.id { book.remove(id) }
expect(book.saved.isEmpty,"delete the final entry")
let old = #"{"draft":{"amount":"40","pair":{"from":"GBP","to":"INR"},"offers":[{"name":"Cash","rate":"99","fee":"1"}]},"saved":[]}"#
let migrated = try? store.read(old)
expect(migrated?.draft.offers.count == 3 && migrated?.draft.deducted == false && migrated?.draft.offers.first?.name == "Cash","legacy one-offer book preserves data")
expect((try? store.read("broken")) == nil && !store.ready,"failed read closes storage")
expect((try? store.write(book)) == nil,"no writes after failed read")
expect((try? store.read(old.replacingOccurrences(of:"{\"draft\"",with:"{\"version\":99,\"draft\""))) == nil,"newer data is protected")
var large = Book()
large.draft.amount = String(repeating:"x",count:500000)
expect((try? restarted.write(large)) == nil,"refuse oversized data without truncating history")

let empty = Sheet()
expect(!empty.complete && empty.result(0,friday) == nil,"no invented offers or payout")
expect(Offer(rate:"-1").problem(amount:500,deducted:false) != nil,"negative rate feedback")
expect(Offer(rate:"99",fee:"500.01").problem(amount:500,deducted:true) != nil,"refuse excessive deduction")
expect(Figures.rate(Decimal(11849)/100) == "118.49","same reference string for both views")
expect(Figures.percent(Decimal(35784)/10000) == "3.58%","human markup precision")
expect(Figures.money(Decimal(500)*(friday.rate-100)/friday.rate) == "35.45","500 GBP at 100 rather than 107.63 INR costs 35.45 GBP")
expect(Lookup(pair:pair,day:"1999-01-03").url == nil,"no query before ECB reference history")
expect(past.read(saturday.replacingOccurrences(of:"107.63",with:"-1")) == nil,"negative service quote")
expect(past.read(saturday.replacingOccurrences(of:"2025-01-31",with:"2024-02-30")) == nil,"invalid publication date")
expect(Figures.parse(" 1 000,60 ",locale:de) == Decimal(10006)/10,"pasted amount with spaces")
expect(Figures.parse("1.2.3",rate:true) == nil && Figures.parse(".") == nil,"separators need digits")
expect(Figures.parse("0.00000000001",rate:true) == nil,"reject greater precision than accepted")
expect(Figures.parse("12.345,678.90",locale:de) == nil,"reject inconsistent grouping")
expect(Figures.rate(0) == "Unavailable","invalid reference never shown as a price")
expect(Figures.rate(Decimal(1)/10000000) == "0.0000001","smallest accepted reference")
expect(Figures.money(Decimal(12345678901234567)/100) == "123,456,789,012,345.67","large cents survive formatting")
expect((try? store.read(old.replacingOccurrences(of:"\"offers\":[",with:"\"offers\":[{},{},{}, "))) == nil,"damaged offer list is protected")
expect((try? store.write(book)) == nil,"failed migration cannot overwrite old entries")


var checkSheet = Sheet()
checkSheet.pair = pair
let unitRef = Reference(pair:pair,day:"2025-01-31",rate:100)
checkSheet.offers[0].rate = "80"
checkSheet.offers[1].rate = "120"
checkSheet.offers[2].rate = "79.999"
expect(checkSheet.rateWarning(0,unitRef) == nil,"exactly 20 percent under the reference is allowed")
expect(checkSheet.rateWarning(1,unitRef) == nil,"exactly 20 percent over the reference is allowed")
expect(checkSheet.rateWarning(2,unitRef) != nil,"warn before display rounding or entering an amount")
checkSheet.offers[0].rate = "120.001"
expect(checkSheet.rateWarning(0,unitRef) != nil,"warn above the upper threshold too")
expect(checkSheet.rateWarning(0,nil) == nil,"no warning without a reference")
expect(checkSheet.rateWarning(3,unitRef) == nil,"ignore nonexistent offers")
expect(Offer(rate:"0").reciprocal == nil && Offer(rate:"oops").reciprocal == nil,"no division by zero or invalid input")
expect(Offer(rate:"0.008").reciprocal == "125","invert a fractional offer")
let idrPair = Pair(from:"IDR",to:"GBP")
let idrRef = Reference(pair:idrPair, day:"2026-12-23",rate:Decimal(42526)/1000000000)
expect(checkSheet.rateWarning(1,idrRef) == nil,"skip a mismatched reference")
checkSheet.pair = idrPair
checkSheet.offers[0] = Offer(name:"Counter",rate:"24,000",fee:"40")
expect(checkSheet.offers[0].price == 24000,"read the grouped bank quote")
expect(checkSheet.rateWarning(0,idrRef) != nil,"catch the inverse IDR quote")
let fixedRate = checkSheet.offers[0].reciprocal
expect(fixedRate == "0.0000416667","one pound per 24000 rupiah rounded to ten decimals")
checkSheet.offers[0].rate = fixedRate ?? ""
expect(checkSheet.rateWarning(0,idrRef) == nil,"the inverted rate is near the reference")
expect(checkSheet.offers[0].price == Decimal(416667)/10000000000,"reciprocal survives input parsing")
expect(checkSheet.offers[0].fee == "40" && checkSheet.offers[1].rate == "120","correct only the selected quote")

var tileData = Display(sheet:checkSheet,phase:.loading,rate:idrRef)
expect(tileData.tileReference == idrRef && tileData.cacheNote == "Cached · 23 Dec","show the cached publication while checking")
tileData.phase = .offline
expect(tileData.tileReference == idrRef && tileData.cacheNote == "Offline · 23 Dec","keep a dated offline rate")
tileData.phase = .failed
expect(tileData.tileReference == idrRef && tileData.cacheNote == "Cached · 23 Dec","a failed refresh keeps the previous rate")
tileData.phase = .ready
expect(tileData.tileReference == idrRef && tileData.cacheNote == nil,"successful refresh clears the cached label")
tileData.rate = friday
expect(tileData.tileReference == nil,"a previous currency pair cannot appear as the new one")
tileData.phase = .offline
expect(tileData.tileReference == nil && tileData.cacheNote == nil,"mismatched offline rate is hidden")
tileData.rate = nil
expect(tileData.tileReference == nil && tileData.cacheNote == nil,"no cache is distinct from a cached value")

let commaLegacy = old.replacingOccurrences(of:"\"99\"",with:"\"1,234\"")
var legacyStore = BookStore()
let preserved = try? legacyStore.read(commaLegacy)
expect(preserved?.draft.offers.first?.price == Decimal(1234)/1000,"legacy comma rates retain their original decimal meaning")
expect(preserved?.version == 2,"mark migrated quotes with the new input format")
var newBook = Book()
newBook.draft.pair = idrPair
newBook.draft.offers[0].rate = "24,000"
let newRaw = try? legacyStore.write(newBook)
let newBookReloaded = try? legacyStore.read(newRaw)
expect(newBookReloaded?.draft.offers.first?.price == 24000,"current grouped quote survives a restart unchanged")
expect(Figures.parse("0,875",rate:true,locale:en) == Decimal(875)/1000,"leading zero comma fractions are not thousands")
expect(Figures.parse("24,000",rate:true,locale:de) == 24000,"recognize the pasted English whole-thousands quote")
expect(Figures.parse("24000,123",rate:true,locale:en) == Decimal(24000123)/1000,"long integer part is not a thousands group")

let directionExample = Display.preview(nil, "Check direction")
let slips = directionExample.sheet
expect(slips.rateWarning(0,idrRef) == .direction(inverse:"0.0000416667"),"slip A offers only the plausible inverse")
expect(slips.rateWarning(1,idrRef) == nil,"slip B needs no warning")
expect(slips.rateWarning(2,idrRef) == .quote(percent:"29%"),"slip C warns about price without offering inversion")
expect(slips.result(2,idrRef)?.received == 750,"slip C keeps the quoted GBP payout")
expect(slips.result(2,idrRef).map { Figures.money($0.cost) } == "7,364,730.42","slip C retains its IDR cost including the fee")
let largeExample = Display.preview(nil, "Large amount")
expect(largeExample.sheet.rateWarning(0,largeExample.rate) == .quote(percent:"8439431%"),"large rate is far away in both directions")
var boundary = Sheet()
boundary.pair = pair
let five = Reference(pair:pair,day:"2025-01-31",rate:5)
boundary.offers[0].rate = "0.25"
expect(boundary.rateWarning(0,five) == .direction(inverse:"4"),"exactly 20 percent below is a valid inverse")
boundary.offers[0].rate = "0.2500000001"
expect(boundary.rateWarning(0,five) == .quote(percent:"95%"),"do not suggest a reciprocal just below the band")
boundary.offers[0].rate = "0.1666666667"
expect(boundary.rateWarning(0,five) == .direction(inverse:"5.9999999988"),"reciprocal just inside the high end")
boundary.offers[0].rate = "0.1666666666"
expect(boundary.rateWarning(0,five) == .quote(percent:"97%"),"do not suggest a reciprocal just above the band")
boundary.offers[0].rate = "0.0000000001"
expect(boundary.rateWarning(0,five) == .quote(percent:"100%"),"unrepresentable inverse still gives a quote warning")
