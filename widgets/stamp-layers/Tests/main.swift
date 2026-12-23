import Foundation

let monday = PrintJob(4)
expect(monday.tray.count == 3,"Monday")
expect(PrintJob(3).tray.count == 7,"Sunday")
expect(PrintJob(Int.min).tray.count >= 3,"Minimum day")
expect(PrintJob(Int.max).tray.count <= 7,"Maximum day")
for day in -7...14 {
    let job = PrintJob(day)
    expect(Set(job.tray).count == job.tray.count, "Unique stamps on day \(day)")
    expect(job.target == PrintJob(day).target,"Same target for day \(day)")
    expect(job.matches(job.answer),"Correct order")
    expect(!job.matches([]),"Empty")
    expect(!job.matches(job.answer.reversed()),"Reversed print differs on day \(day)")
    expect(!job.matches([Int.max]),"Unknown")
}
expect(PrintJob.compose([[0,1],[1,2]],[0,1]).prefix(3).elementsEqual([0,1,1]),"Overprint")
expect(PrintJob.compose([[0],[1]],[0,1]) == PrintJob.compose([[0],[1]],[1,0]),"Independent layers")
var r = Round()
r.press(-1,on:monday)
expect(r.order.isEmpty,"Bad stamp")
for id in monday.answer { r.press(id,on:monday); r.press(id,on:monday) }
expect(r.tries == 1,"No duplicates")
_ = r.order.popLast()
expect(r.tries == 1,"Undo")
if let last = monday.answer.last { r.press(last,on:monday) }
expect(r.tries == 2,"Retry")
r.tries = Int.max
_ = r.order.popLast()
if let last = monday.answer.last { r.press(last,on:monday) }
expect(r.tries == Int.max,"Overflow")
expect(!Round(order:[0,0],tries:-1).valid(monday),"Corrupt round")
var book = Ledger()
book.record(r,job:monday)
expect(book.streak(5)==1,"Yesterday")
expect(book.streak(6)==0,"Break")
let next = PrintJob(5)
book.record(Round(order:next.answer,tries:1),job:next)
expect(book.streak(5)==2,"Consecutive")
let restored = try Ledger.read(book.encoded())
expect(restored.rounds[4]?.order == r.order && restored.streak(5)==2,"Round trip")
let fresh = try Ledger.read(nil)
expect(fresh.wins.isEmpty && fresh.rounds.isEmpty,"First run")
expect((try? Ledger.read("broken")) == nil,"Damaged")
let legacy = String(decoding:try JSONEncoder().encode([4:r]),as:UTF8.self)
let migrated = try Ledger.read(legacy)
expect(migrated.wins.contains(4),"Legacy")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:25200) ?? .current
for parts in [DateComponents(year:2026,month:12,day:23),DateComponents(year:2026,month:5,day:1),DateComponents(year:2024,month:3,day:1),DateComponents(year:2027,month:1,day:1)] {
    guard let date = cal.date(from:parts) else { fatalError("date") }
    expect(PrintJob.day(date,in:cal) == PrintJob.day(date.addingTimeInterval(-1),in:cal)+1,"Local midnight")
}

var attempt = Round()
var progress = Ledger()
for stamp in monday.answer.reversed() { attempt.press(stamp, on: monday) }
progress.record(attempt, job: monday)
expect(attempt.tries == 1, "A complete wrong print counts as one try")
expect(progress.wins.isEmpty, "Wrong print earns no win")
_ = attempt.order.popLast()
progress.record(attempt, job: monday)
let resumed = try Ledger.read(progress.encoded())
expect(resumed.rounds[4]?.order == attempt.order, "Partial print survives reopening")
expect(resumed.rounds[4]?.tries == 1, "Undo preserves previous tries after reopening")
expect(restored.rounds[4]?.tries == Int.max, "Maximum tries survive saving")
expect(!Round(order: [0, 0], tries: 1).valid(monday), "Duplicate stamps are invalid")
expect(!Round(order: [], tries: -1).valid(monday), "Negative tries are invalid")
expect(!Round(order: monday.answer, tries: 0).valid(monday), "Full sheet requires a try")
expect(!Round(order: [Int.max], tries: 0).valid(monday), "Invalid saved stamp")
expect(PrintJob.day(Date(timeIntervalSince1970: -25200), in: cal) == 0, "Midnight in UTC+7 begins January 1")
expect(PrintJob.day(Date(timeIntervalSince1970: -25201), in: cal) == -1, "One second earlier is December 31")
