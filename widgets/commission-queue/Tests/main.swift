import Foundation

let jan = Day(2027,1,1)
let dec = Day(2026,12,31)
expect(dec.countdown(jan) == "1 day late","yesterday remains overdue at New Year")
expect(jan.countdown(dec) == "1 day left","tomorrow across years")
expect(jan.countdown(jan) == "Due today","same day")
expect(Day(2027,1,3).countdown(jan) == "2 days left","two days plural")
expect(Day(2026,12,30).countdown(jan) == "2 days late","two days overdue")
expect(Day(2024,2,28).adding(1) == Day(2024,2,29),"leap day")
expect(Day(2023,2,28).adding(1) == Day(2023,3,1),"common year February")
expect(Day(2024,2,29).adding(1) == Day(2024,3,1),"March boundary")
expect(Day(2024,1,31).shifting(1) == Day(2024,2,1),"jan 31 goes to February")
expect(Day(2024,3,31).shifting(-1) == Day(2024,2,1),"backwards month")
expect(dec.shifting(1) == jan,"December to January")
expect(jan.shifting(-1) == Day(2026,12,1),"January to December")
expect(Day(2024,2,1).length == 29,"leap month length")
expect(Day(2024,2,1).offset == 4,"February 2024 began on Thursday")
expect(!Day(2023,2,29).valid,"invalid saved date")
expect(!Day(Int.max,1,1).valid,"bad year")
expect(Day(2027,3,15).distance(from: Day(2027,3,13)) == 2,"count civil days across daylight saving")
let us = Locale(identifier:"en_US")
expect(Amount.parse("  $1,250.50 ",locale:us) == 125050,"pasted price")
expect(Amount.parse("1.500",locale:Locale(identifier:"vi_VN")) == 150000,"local grouping")
expect(Amount.parse("1.250,50",locale:Locale(identifier:"de_DE")) == 125050,"comma decimal")
expect(Amount.parse("0") == 0,"zero")
expect(Amount.parse(".5") == 50,"half dollar")
expect(Amount.parse("1.234",locale:us) == nil,"excess precision")
expect(Amount.parse("1,23,0",locale:us) == nil,"broken grouping")
expect(Amount.parse("-1") == nil,"negative")
expect(Amount.parse("1.") == nil,"unfinished price")
expect(Amount.parse("   ") == nil,"blank")
expect(Amount.parse("999999999.99") == 99999999999,"highest value")
expect(Amount.parse("1000000000") == nil,"too large")
expect(Amount.parse(String(repeating:"9",count:1000)) == nil,"overflow")
expect(Amount.text(150050) == "$1,500.50","two decimal places")
expect(Amount.text(150000) == "$1,500","whole amount")
expect(Amount.text(0) == "$0","zero amount")
var d = Draft()
d.price="850.75"
d.deposit="300.25"
d.further="50"
d.agreed="1"
d.remind=true
d.due=jan
expect((try? d.make()) == nil,"missing client")
d.client="  Sample  "
d.details="  Blue portrait "
d.size="18 × 24 in"
guard var job=try? d.make() else { throw Problem("Valid job rejected") }
expect(job.client == "Sample" && job.details == "Blue portrait","trim whitespace")
expect(job.balance == 50050,"850.75 minus 300.25 minus 50")
expect(job.format.0 == 0.75,"18 by 24 ratio")
expect(job.alert.map{Day($0)} == Day(2026,12,29),"three days before Jan 1")
expect(job.alert.map{Day.cal.component(.hour,from:$0)} == 9,"9 AM local")
expect(job.update.contains("0 of 1 agreed revision round."),"singular revision")
job.tick(-1)
expect(job.used == 0,"no negative revisions")
job.tick(1)
job.tick(1)
expect(job.used == 1,"agreed limit")
job.tick(-1)
expect(job.used == 0,"undo")
job.agreed=0
job.tick(1)
expect(job.used == 0 && !job.update.contains("revision"),"none agreed")
job.agreed=2
job.tick(1)
job.tick(1)
expect(job.used == 2 && job.update.contains("2 of 2 agreed revision rounds"),"two used")
d.used="2"
expect((try? d.make()) == nil,"used exceeds agreed")
d.used="0"
d.agreed="1000"
expect((try? d.make()) == nil,"round limit")
d.agreed=" -1 "
expect((try? d.make()) == nil,"negative agreement")
d.agreed=" 2 "
d.deposit="1000"
expect((try? d.make()) == nil,"deposit above price")
d.deposit="850.75"
expect((try? d.make()) == nil,"later payment above balance")
d.further="0"
expect((try? d.make())?.balance == 0,"paid")
expect(Stage.enquiry.next == .sketch && Stage.delivery.next == .done && Stage.done.next == nil,"stage transitions")
var rack = Book()
expect(rack.next == nil && rack.unpaid == 0,"empty rack")
rack.put(job)
expect(rack.next == job && rack.unpaid == 50050,"single job")
var second=job
second.id=UUID()
second.due=dec
second.price=50025
rack.put(second)
expect(rack.next == second && rack.unpaid == 65050,"next and total across two")
second.stage = .done
rack.put(second)
expect(rack.next == job && rack.unpaid == 65050 && second.alert == nil,"done clears countdown and reminder but keeps debt")
rack.draft=d
rack.scheduled[job.id.uuidString]=job.alert
let saved = try rack.encode()
let restored = try Book.read(saved)
expect(restored == rack,"save and read back jobs, deadline, revision counts, payments, reminder and draft")
let legacy = String(decoding:try JSONEncoder().encode([job]),as:UTF8.self)
expect((try? Book.read(legacy))?.jobs == [job],"read previous array format")
expect((try? Book.read(nil)) == Book(),"first launch")
expect((try? Book.read("broken")) == nil,"unreadable storage fails closed")
var newer=rack
newer.version=2
expect((try? Book.read(newer.encode())) == nil,"unknown version")
newer=rack
newer.jobs.append(job)
expect((try? Book.read(newer.encode())) == nil,"duplicate IDs")
newer=rack
newer.jobs[0].deposit=Int.max
expect((try? Book.read(newer.encode())) == nil,"invalid saved payment")
rack.jobs.removeAll{$0.id == job.id}
expect(rack.next == nil && rack.unpaid == 15000,"deleted job leaves tile and total")

var storage = LedgerStorage()
expect((try? storage.save(restored)) == nil,"never save before reading")
var localValue:String?
let empty=try storage.read(localValue)
expect(empty.jobs.isEmpty && storage.ready,"new installation is empty and accepts writes")
localValue=try storage.save(restored)
var reboot=LedgerStorage()
let opened=try reboot.read(localValue)
expect(opened == restored && opened.jobs.count == 2,"new instance reads back the entire saved rack")
expect((try? reboot.read("{bad")) == nil,"failure closes the store")
expect((try? reboot.save(Book())) == nil,"do not overwrite failed reads")
expect((try? reboot.read(localValue)) == restored,"recover after a failed read")
expect(zip(Stage.allCases,Stage.allCases.dropFirst()).allSatisfy { $1.fill-$0.fill >= 0.14 },"every forward move adds a visible band of paint")
expect(job.stage == .enquiry && job.update.contains("$500.50"),"status includes exact debt")

var inquiry = Draft()
inquiry.client = "Ada"
inquiry.deposit = ""
let zeroQuote = try inquiry.make()
expect(zeroQuote.price == 0 && zeroQuote.deposit == 0 && zeroQuote.balance == 0,"blank enquiry amounts default to zero")
inquiry.price = "  "
inquiry.deposit = "   "
expect((try? inquiry.make())?.balance == 0,"whitespace counts as blank on enquiry")
inquiry.deposit = "5"
expect((try? inquiry.make()) == nil,"a deposit requires a price at least that large")
inquiry.price = "850"
inquiry.deposit = ""
expect((try? inquiry.make())?.balance == 85000,"blank enquiry deposit leaves whole price owed")
inquiry.deposit = "oops"
expect((try? inquiry.make()) == nil,"invalid deposit is not silently zeroed")
inquiry.price = "unquoted"
inquiry.deposit = "0"
expect((try? inquiry.make()) == nil,"invalid price is not silently zeroed")
inquiry.price = ""
inquiry.stage = .painting
expect((try? inquiry.make()) == nil,"later stages still require a price")
let storedQuote = try Book.read(Book(jobs:[zeroQuote]).encode())
expect(storedQuote.jobs == [zeroQuote] && storedQuote.owedLabel == nil,"zero-price enquiry survives reopening with no debt")

var paidNext = zeroQuote
paidNext.price = 25000
paidNext.deposit = 25000
var finished = Job(client:"Alexandria Meadow",details:"Portrait",size:"18 × 24",price:85000,deposit:30000,due:dec,stage:.done,used:0,agreed:1)
var payments = Book(jobs:[paidNext,finished])
expect(payments.next == paidNext && payments.owedLabel == "$550 owed","paid next client still shows coin for completed debt")
paidNext.stage = .done
payments.put(paidNext)
expect(payments.next == nil && payments.idleLabel == "$550 owed","all finished still displays outstanding balance")
paidNext.deposit = 24950
payments.put(paidNext)
expect(payments.idleLabel == "$550.50 owed","all done total includes cents from multiple jobs")
finished.further = 55000
payments.put(finished)
expect(payments.idleLabel == "$0.50 owed","smallest outstanding debt still appears")
payments.jobs.removeAll { $0.id == paidNext.id }
expect(payments.owedLabel == nil && payments.idleLabel == "All done","deleting last unpaid job clears the coin")
expect(Book().idleLabel == "Add a job" && Book().owedLabel == nil,"empty rack has no money mark")

expect(Amount.shortTotal(55000) == "$550","small balances stay exact")
expect(Amount.shortTotal(1234567) == "≈$12K","mark a shortened balance as approximate")
expect(Amount.shortTotal(100000000) == "$1M","exact million on a tiny tile")
