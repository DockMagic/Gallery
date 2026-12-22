let utc = TimeZone(secondsFromGMT:0)!
let fmt = ISO8601DateFormatter()
func day(_ s:String,_ z:TimeZone)->Int { daily(fmt.date(from:s)!,zone:z) }
expect(day("2026-01-01T00:00:00Z",utc)==0, "day(\"2026-01-01T00:00:00Z\",utc)==0")
expect(day("2026-01-01T00:00:00Z",TimeZone(identifier:"America/New_York")!)==25, "day(\"2026-01-01T00:00:00Z\",TimeZone(identifier:\"America/New_York\")!)==25")
expect(day("2026-01-27T00:00:00Z",utc)==0, "day(\"2026-01-27T00:00:00Z\",utc)==0")
let ny = TimeZone(identifier:"America/New_York")!
expect(day("2026-03-09T04:00:00Z",ny)==(day("2026-03-08T05:00:00Z",ny)+1)%26, "day(\"2026-03-09T04:00:00Z\",ny)==(day(\"2026-03-08T05:00:00Z\",ny)+1)%26")
expect(day("2028-03-01T00:00:00Z",utc)==(day("2028-02-28T00:00:00Z",utc)+2)%26, "day(\"2028-03-01T00:00:00Z\",utc)==(day(\"2028-02-28T00:00:00Z\",utc)+2)%26")
expect(letters("A-z 1!é🏴a")==[0,25,0] && letters("").isEmpty, "letters(\"A-z 1!é🏴a\")==[0,25,0] && letters(\"\").isEmpty")
expect(letters(names.map{String($0.prefix(1))}.joined())==Array(0..<26), "letters(names.map{String($0.prefix(1))}.joined())==Array(0..<26)")
var log = Logbook.restore("bad")
log.word="Sail"
for k in 0..<500 {
 let old = log.round.target
 log.round.next()
 expect(log.round.valid && log.round.target != old, "log.round.valid && log.round.target != old")
 log.round.answer(-1)
 log.round.answer(k%2==0 ? log.round.target : log.round.choices.first{$0 != log.round.target}!)
 log.round.answer(log.round.target)
}
let saved = Logbook.restore(log.json)
expect(saved.word=="Sail" && saved.round.total==500 && saved.round.correct==250 && saved.round.picked==log.round.picked, "saved.word==\"Sail\" && saved.round.total==500 && saved.round.correct==250 && saved.round.picked==log.round.picked")
log.round.target = 99
expect(Logbook.restore(log.json).round.valid, "Logbook.restore(log.json).round.valid")
print("Passed")
