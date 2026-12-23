import Foundation
let us = Locale(identifier:"en_US")
let de = Locale(identifier:"de_DE")
expectEqual(Quote.cents("1,500.09",locale:us),150009)
expectEqual(Quote.cents("1.500,5",locale:de),150050)
expectEqual(Quote.cents("999999999.99",locale:us),99999999999)
for s in ["","-2","1.555","1e3","NaN","12,34","1000000000",String(repeating:"9",count:5000)] {
    expect(Quote.cents(s,locale:us) == nil,"Reject invalid price \(s.prefix(10))")
}
expect(Quote(client:"  ",price:"1").job == nil,"Empty client")
expect(Quote(client:"Fair",included:10,price:"1").job == nil,"Allowance limit")
expect(Quote(client:"Fair",price:"1",currency:"USD").job != nil,"Valid quote")
expect(Ledger().busiest == nil,"Empty list")
let midnight = Date(timeIntervalSince1970:1709251200)
if let utc = TimeZone(secondsFromGMT:0) {
    expectEqual(Entry("x",midnight.addingTimeInterval(-1),zone:utc).day,"Feb 29, 2024")
    expectEqual(Entry("x",midnight,zone:utc).day,"Mar 1, 2024")
}
var j = Job(client:"Fair",included:2,rate:1025,currency:"USD")
j.draft = "  "
j.punch()
expectEqual(j.count,0)
j.draft = "  Cover\nupdate "
j.punch(midnight)
expect(!j.used,"One left")
var second = j
second.id = UUID()
second.draft = "Type"
second.punch(midnight.addingTimeInterval(100))
j.draft = "Palette"
j.punch(midnight)
expect(j.used && j.total == 0,"Red at quota with no fee")
expectEqual(Ledger(jobs:[j,second]).busiest?.id,second.id)
j.draft = "Index"
j.punch(midnight)
expectEqual(j.total,1025)
expect(j.note.contains("Cover update") && j.note.contains("Round 3") && j.note.contains(j.entries.first?.day ?? "missing") && !j.note.contains("\n"),"Client paragraph")
expectEqual(Ledger(jobs:[j,second]).busiest?.id,j.id)
j.finished = true
j.draft = "Saved draft"
j.punch()
expectEqual(j.count,3)
let ledger = Ledger(jobs:[j,second])
expectEqual(ledger.busiest?.id,second.id)
do {
    let restored = try Ledger.read(ledger.encode())
    expect(restored == ledger,"Round trip including draft and finished jobs")
    let legacy = String(decoding:try JSONEncoder().encode([j]),as:UTF8.self)
    let old = try Ledger.read(legacy)
    expect(old.jobs == [j],"Legacy array")
} catch { expect(false,"Restore failed") }
for raw in ["{","{}",#"{"version":5,"jobs":[]}"#] {
    expect((try? Ledger.read(raw)) == nil,"Refuse corrupt or future data")
}
j.finished = false
j.rate = 99999999999
for _ in 0...100 { j.draft = "Edit"; j.punch() }
expectEqual(j.count,99)
expectEqual(j.total,9699999999903)
let extraSample = Ledger.example("Extra")
expectEqual(extraSample.busiest?.total,7500)
let stackSample = Ledger.example("Stack")
expectEqual(stackSample.jobs.filter { $0.finished == true }.count,2)
expectEqual(stackSample.busiest?.client,"Book fair")
var editedQuote = Quote()
editedQuote.adjust(true)
expectEqual(editedQuote.included,3)
for _ in 0..<12 { editedQuote.adjust(true) }
expectEqual(editedQuote.included,9)
editedQuote.adjust(false)
expectEqual(editedQuote.included,8)
for _ in 0..<12 { editedQuote.adjust(false) }
expectEqual(editedQuote.included,1)
let savedQuote = try? Ledger(quote:editedQuote).encode()
expectEqual((try? Ledger.read(savedQuote))?.quote?.included,1)
