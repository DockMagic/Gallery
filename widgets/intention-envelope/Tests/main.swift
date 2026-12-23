import Foundation
func restore(_ raw: String?) -> Letter? { try? Letter.read(raw) }
expectEqual(restore(nil), Letter())
expectEqual(restore(" null "), Letter())
expect(restore("{") == nil, "Reject broken JSON")
let start = Date(timeIntervalSince1970: 1700000000)
for duration in Letter.choices {
    var letter = Letter(note:"  Write a page  ", minutes:duration)
    expectEqual(restore(try? letter.encoded()), letter)
    letter.seal(start)
    expectEqual(letter.note, "Write a page")
    expectEqual(letter.seconds(start), duration * 60)
    let end = start.addingTimeInterval(Double(duration * 60))
    expectEqual(letter.seconds(end.addingTimeInterval(-0.01)), 1)
    letter.open(start)
    letter.record(.yes, start)
    expect(!letter.opened && letter.end == end, "No early answer")
    expectEqual(restore(try? letter.encoded()), letter)
    expectEqual(letter.seconds(end), 0)
    letter.open(end)
    expectEqual(restore(try? letter.encoded()), letter)
    letter.record(.partly,end)
    expectEqual(letter.days,1)
    expectEqual(letter.note,"")
    expectEqual(restore(try? letter.encoded()), letter)
}
expectEqual(Letter.clock(3600),"60:00")
expectEqual(Letter.clock(9),"0:09")
expect(!Letter(note:"  \n").valid, "Blank")
expect(Letter(note:String(repeating:"🌱",count:240)).valid, "Unicode limit")
expect(!Letter(note:String(repeating:"a",count:241)).valid, "Too long")
expect(restore(try? Letter(minutes:0).encoded()) == nil, "Invalid duration")
expect(restore(try? Letter(opened:true).encoded()) == nil, "Missing deadline")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
var history = Letter()
for (day,answer,count) in [(9,Letter.Answer.no,1),(9,.yes,1),(10,.partly,2),(11,.no,3),(13,.yes,1)] {
    let date = cal.date(from:DateComponents(year:2024,month:3,day:day,hour:12))!
    history.note = "Plan"
    history.seal(date.addingTimeInterval(-1500))
    history.open(date)
    history.record(answer,date,cal)
    expectEqual(history.days,count)
    expectEqual(history.answer,answer)
}
let finish = start.addingTimeInterval(2.2)
expectEqual(Array(Countdown(end:finish).entries(from:start,mode:.normal)).count,4)
expectEqual(Array(Countdown(end:finish,visible:false).entries(from:start,mode:.normal)).count,1)
expectEqual(Array(Countdown(end:start).entries(from:start,mode:.normal)).count,1)
