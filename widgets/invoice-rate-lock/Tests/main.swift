import Foundation

expect(Money.parse("   1,250.45\n") == 1250.45, "Pasted amount with whitespace")
expect(Money.parse("1.250,45") == 1250.45, "European grouping and decimal")
expect(Money.parse("1 200,00") == 1200, "Space grouping")
expect(Money.parse("1.500") == 1500, "Three-digit grouping")
expect(Money.parse("999,999,999,999.99") == Money.limit, "Upper boundary")
expect(Money.parse("1000000000000") == nil, "Above limit")
expect(Money.parse("0.01") == 0.01, "One cent")
expect(Money.parse("0.001") == nil, "No fractional cent treated as one")
expect(Money.parse("0") == nil, "Zero is not a payment")
expect(Money.parse("-4") == nil, "Negative input")
expect(Money.parse("1.") == nil, "Unfinished input")
expect(Money.parse("1,23,45") == nil, "Bad grouping")
expect(Money.parse("1e90") == nil, "No exponent")
expect(Money.parse(String(repeating:"1",count:4000)) == nil, "Oversized paste")
expect(Money.parse("") == nil, "Empty input")
expect(Money.round(Decimal(string:"1.005") ?? 0) == 1.01, "Half cent rounds up")
expect(Money.show(-23.5,"EUR",signed:true) == "−23.50 EUR","Signed loss")
expect(Money.short(0,"EUR") == "€0","No negative zero")
expect(Money.short(2200,"USD",tiny:true) == "+$2.2k","Tiny value retains tenths of thousands")
expect(Money.short(1450,"EUR") == "+€1.45k","Three significant digits in thousands")
expect(Money.short(1450,"EUR",tiny:true) == "+€1.5k","Narrowest label rounds half up")
expect(Money.short(2500,"EUR") == "+€2.5k","No trailing zero or whole-thousand rounding")
expect(Money.short(12400,"EUR") == "+€12.4k","Two whole digits leave room for tenths")
expect(Money.short(-9_500_000_000,"EUR") == "−€9.5B","Loss retains half a billion")
expect(Money.short(-9_500_000_000,"EUR",tiny:true) == "−€9.5B","Narrow billion loss retains precision")
expect(Money.short(1049,"EUR",tiny:true) == "+€1.05k","Avoid a misleading single digit")
expect(Money.short(1449,"EUR",tiny:true) == "+€1.4k","Round only once for a narrow label")
expect(Money.short(123_456,"USD") == "+$123k","Whole hundreds keep three digits")
expect(Money.short(999_500,"EUR") == "+€1M","Carry into the next unit")
expect(Money.short(Decimal(145)/100,"EUR",tiny:true) == "+€1.45","Keep cents for small values")
expect(Day.add("2024-12-31",1) == "2025-01-01","New Year")
expect(Day.add("2025-03-01",-1) == "2025-02-28","End of February")
expect(Day.add("2024-01-31",1,.month) == "2024-02-29","Leap month clamp")
expect(Day.date("2025-02-29") == nil,"Invalid leap day")
expect(Day.age("2024-12-31","2025-01-01") == "1 day ago","Just passed in last year")
expect(Day.age("2024-12-30","2025-01-01") == "2 days ago","Two days")
expect(Day.age(Day.today) == "Today","Today")
expect(Day.age(Day.add(Day.today,1)) == "Tomorrow","Tomorrow")
expect(Day.note("2025-01-18","2025-01-17").contains("Weekend · last published 17 Jan 2025"),"Weekend uses publication date")
expect(Book.count(0) == "0 open invoices","No invoices")
expect(Book.count(1) == "1 open invoice","One invoice")
expect(Book.count(2) == "2 open invoices","Two invoices")
var entry = Entry()
entry.amount = "1000"
entry.issued = Day.add(Day.today,1)
expect(entry.issue != nil,"Future invoice")
entry.issued = "2025-01-15"
entry.paid = "2025-01-14"
expect(entry.issue != nil,"Payment before issue")
entry.paid = "2025-01-18"
entry.home = "USD"
expect(entry.issue != nil,"Same currency")
entry.home = "EUR"
entry.bank = "0"
expect(entry.issue != nil,"Bad bank payment")
entry.bank = ""
expect(entry.issue == nil,"Reference payment with no bank amount")

// Frankfurter response. ECB 15 January 2025: 1 EUR = 1.0300 USD.
// 1 / 1.0300 rounds to 0.97087. Saturday the 18th carries Friday's rate.
let json = #"{"amount":1.0,"base":"USD","start_date":"2025-01-15","end_date":"2025-01-17","rates":{"2025-01-15":{"EUR":0.97087},"2025-01-16":{"EUR":0.97352},"2025-01-17":{"EUR":0.97106}}}"#
let data = Data(json.utf8)
let points = (try? FXSeries.read(data,from:"USD",to:"EUR",start:"2025-01-15",end:"2025-01-18")) ?? []
expect(points.count == 3,"Three real quotes")
expect(points.first?.value == Money.round(Decimal(100) / 103,5),"Independent reciprocal")
expect((try? FXSeries.read(data,from:"EUR",to:"USD",start:"2025-01-15",end:"2025-01-18")) == nil,"Reject swapped response")
expect((try? FXSeries.read(data,from:"USD",to:"JPY",start:"2025-01-15",end:"2025-01-18")) == nil,"Reject missing currency")
expect((try? FXSeries.read(Data("{}".utf8),from:"USD",to:"EUR",start:"2025-01-15",end:"2025-01-18")) == nil,"Malformed response")
let bad = Data(#"{"base":"USD","amount":1,"rates":{"2025-01-15":{"EUR":-1}}}"#.utf8)
expect((try? FXSeries.read(bad,from:"USD",to:"EUR",start:"2025-01-15",end:"2025-01-18")) == nil,"Reject negative rate")
var invoice = Invoice(amount:1000,foreign:"USD",home:"EUR",issued:"2025-01-15")
expect((try? invoice.apply(points,today:"2025-01-18")) != nil,"Accept reference range")
expect(invoice.original == 970.87,"Issue valuation")
expect(invoice.value == Decimal(97106) / 100,"Weekend valuation")
expect(invoice.difference == 0.19,"Open gain")
expect(invoice.last?.day == "2025-01-17","Friday retained")
var second = Invoice(amount:500,foreign:"USD",home:"EUR",issued:"2025-01-16")
try? second.apply(points,today:"2025-01-18")
expect(second.difference == -1.23,"500 times 0.97106 minus 486.76")
var book = Book()
expect(book.net == nil,"No pretend zero")
book.put(invoice)
expect(book.net == 0.19,"One open")
book.put(second)
expect(book.net == -1.04,"Two open")
expect(abs((book.history.last ?? 0)+1.04) < 0.0001,"Last plotted point equals net")
var paid = entry.invoice(previous:invoice) ?? invoice
try? paid.apply(points,today:"2025-01-19")
expect(paid.difference == 0.19 && !paid.open,"Payment by date")
invoice.paid = "2025-01-18"
invoice.received = 950
book.put(invoice)
expect(invoice.difference == -20.87,"Actual credit overrides reference")
expect(book.net == -1.23,"Paid invoice immediately excluded")
book.delete(second.id)
expect(book.net == nil && book.rows.count == 1,"Deletion removes final open invoice")
book.put(second)
let other = Invoice(amount:1,foreign:"EUR",home:"GBP",issued:"2025-01-15",rates:[Rate(day:"2025-01-15",value:0.85)],checked:"2025-01-15")
book.put(other)
expect(book.homes.count == 2 && book.net == 0,"Different currencies never summed")
book.focus = "EUR"
expect(book.net == -1.23,"Selecting EUR restores EUR net")
book.draft = entry
var archive = Archive()
expect((try? archive.save(book)) == nil,"Write before read forbidden")
expect((try? archive.open(nil)) == Book(),"First run")
let saved = try? archive.save(book)
expect(saved != nil,"Save book")
var restarted = Archive()
expect((try? restarted.open(saved)) == book,"Read back invoices, draft, received payment, rates and selection")
expect((try? restarted.open("broken")) == nil,"Bad storage rejected")
expect((try? restarted.save(book)) == nil,"Write after read failure forbidden")
expect((try? restarted.open(#"{"version":77,"rows":[]}"#)) == nil,"Unknown future version protected")
expect((try? restarted.open(#"{"rows":[]}"#))?.version == 1,"Earlier unversioned book")
let old = (try? JSONEncoder().encode([invoice])) ?? Data()
expect((try? restarted.open(String(decoding:old,as:UTF8.self)))?.rows == [invoice],"Legacy invoice array preserved")

let beforePublication = Data(#"{"amount":1,"base":"USD","rates":{"2026-12-22":{"EUR":0.93545},"2026-12-23":{"EUR":0.9365}}}"#.utf8)
let prior = (try? FXSeries.read(beforePublication,from:"USD",to:"EUR",start:"2026-12-24",end:"2026-12-24")) ?? []
var fresh = Invoice(amount:2000,foreign:"USD",home:"EUR",issued:"2026-12-24")
try? fresh.apply(prior,today:"2026-12-24")
expect(fresh.original == 1873 && fresh.difference == 0,"Before publication use yesterday for both sides")
expect(fresh.first?.day == "2026-12-23","Preserve prior publication date")
expect((try? fresh.apply([],today:"2026-12-25")) == nil && fresh.value == 1873,"Failed update keeps last good value")
var notYet = Entry(second)
notYet.paid = "2025-01-17"
let waiting = notYet.invoice(previous:second)
expect(waiting?.difference == nil && waiting?.open == false,"Never display issue rate as a missing settlement")
notYet.bank = "480"
expect(notYet.invoice(previous:second)?.difference == Decimal(-676)/100,"Offline actual payment uses known issue rate")
expect(Money.show(12345,"EUR") == "12,345.00 EUR","Readable thousands")

expect(Money.parse("1,234,567.89") == Decimal(123456789)/100,"Multiple thousands groups")
expect(Money.parse("1,234,567,89") == nil,"Ambiguous repeated decimal separator")
let frame = CGRect(x:0,y:0,width:522,height:268)
let uncut = TornEdge(stub:false,ripped:0).path(in:frame)
let split = TornEdge(stub:false,ripped:1).path(in:frame)
expect(uncut.boundingRect.maxX == 377.5 && split.boundingRect.maxX < 377.5,"Tear separates the paper along the perforation")
let line = RateLine(values:[1,3,2]).path(in:frame)
expect(line.boundingRect.width == 522 && line.boundingRect.height == 268,"Trace covers full plot")
let dates = (0..<90).map { Rate(day:Day.add("2025-01-15",$0),value:Decimal($0+100)/100) }
let large = Book(rows:(0..<160).map{ _ in Invoice(amount:50,foreign:"USD",home:"EUR",issued:"2025-01-15",rates:dates,checked:"2025-04-14") })
let reduced = try? restarted.save(large)
expect(reduced != nil,"Large cached histories fit after resampling")
let restored = try? restarted.open(reduced)
expect(restored?.rows.map(\.id) == large.rows.map(\.id) && restored?.net == 7120,"All invoices and original endpoints survive resampling")

// Publication dates and successful refresh dates are independent.
var saturday = Book(rows:[second])
expect(second.last?.day == "2025-01-17" && !saturday.isStale(today:"2025-01-18",failed:false),"Friday's rate checked Saturday is current")
expect(saturday.isStale(today:"2025-01-18",failed:true),"Offline after a successful check still shows age")
expect(saturday.isStale(today:"2025-01-19",failed:false),"Unverified next day shows age")
try? saturday.rows[0].apply(points,today:"2025-01-19")
expect(!saturday.isStale(today:"2025-01-19",failed:false) && saturday.oldest == "2025-01-17","Sunday verification keeps Friday publication and normal labels")
let morning = Book(rows:[fresh])
expect(!morning.isStale(today:"2026-12-24",failed:false) && morning.oldest == "2026-12-23","Before publication, a successful check is current")
expect(morning.isStale(today:"2026-12-24",failed:true) && morning.net == 0,"Offline keeps cached morning value")
var holiday = fresh
try? holiday.apply(prior,today:"2026-12-25")
expect(!Book(rows:[holiday]).isStale(today:"2026-12-25",failed:false),"Holiday carry-forward is current after a check")
expect(Book(rows:[holiday,fresh]).isStale(today:"2026-12-25",failed:false),"Every invoice in the displayed group needs a current check")
expect(!Book(rows:[holiday,other],focus:"EUR").isStale(today:"2026-12-25",failed:false),"Unselected currency does not age this group")

var bankInvoice = Invoice(amount:2000,foreign:"USD",home:"EUR",issued:"2026-12-22",paid:"2026-12-23",received:1812)
expect(bankInvoice.valueRateCaption == "Bank rate 0.90600","Implied bank rate works offline")
try? bankInvoice.apply(prior,today:"2026-12-24")
expect(bankInvoice.bankRate == Decimal(906)/1000 && bankInvoice.valueRateCaption == "Bank rate 0.90600","Bank rate is credited amount divided by original amount")
expect(bankInvoice.last?.caption == "ECB 0.93650","Payment reference is explicitly labelled ECB")
expect(bankInvoice.difference == Decimal(-589)/10,"Actual payment minus issue value of 1870.90")
bankInvoice.received = nil
expect(bankInvoice.bankRate == nil && bankInvoice.valueRateCaption == "ECB 0.93650","Date-only payment uses the ECB rate")
expect(fresh.valueRateCaption == "ECB 0.93650","Unpaid value labels its reference source")
bankInvoice.amount = 0
bankInvoice.received = 1812
expect(bankInvoice.bankRate == nil,"Invalid zero invoice cannot produce a bank rate")

let added = Invoice(amount:2000,foreign:"USD",home:"EUR",issued:"2026-12-24")
var fetching = Book(rows:[added])
expect(fetching.mergeRates(requested:[added],results:[added]).isEmpty && fetching.current?.first == nil,"No lock on a missing response")
var arrived = added
try? arrived.apply(prior,today:"2026-12-24")
expect(fetching.mergeRates(requested:[added],results:[arrived]) == [added.id] && fetching.current?.first != nil,"Only the first accepted fetch closes the lock")
var later = arrived
try? later.apply(prior+[Rate(day:"2026-12-24",value:Decimal(94)/100)],today:"2026-12-24")
expect(fetching.mergeRates(requested:[arrived],results:[later]).isEmpty && fetching.current?.first == later.first,"New publication updates the rate without replaying the shackle")
var modified = Book(rows:[added])
modified.rows[0].amount = 100
expect(modified.mergeRates(requested:[added],results:[arrived]).isEmpty && modified.current?.first == nil,"An obsolete fetch cannot lock an edited invoice")
modified.delete(added.id)
expect(modified.mergeRates(requested:[added],results:[arrived]).isEmpty && modified.rows.isEmpty,"An obsolete fetch cannot lock a deleted invoice")
let lockFrame = CGRect(x:0,y:0,width:30,height:36)
let raised = Shackle(alignment:0,drop:0).path(in:lockFrame).boundingRect
let seated = Shackle(alignment:1,drop:1).path(in:lockFrame).boundingRect
expect(seated.minX-raised.minX == 5 && seated.minY-raised.minY == 8,"The shackle aligns five points and drops eight")
expect(raised.maxY == seated.maxY,"The pivot leg stays seated")
