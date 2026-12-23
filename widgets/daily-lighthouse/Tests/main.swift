import Foundation
var bad = 0
for seed in -500...2500 {
    let s = Sea(seed:seed)
    if s.boats.count != 3 || s.trace(s.solution).hits.count != 3 ||
       s.trace(s.initial).hits.count == 3 || s.trace(s.initial).edges.count > 144 ||
       s.initial != Sea(seed:seed).initial { bad += 1 }
}
expectEqual(bad,0)
let utc = TimeZone(secondsFromGMT:0)!
let fmt = ISO8601DateFormatter()
func day(_ value:String)->Int { Logbook.day(fmt.date(from:value+"T00:00:00Z")!,zone:utc) }
let d = day("2024-02-29")
expectEqual(day("2024-03-01")-day("2024-02-28"),2)
expectEqual(day("2025-01-01")-day("2024-12-31"),1)
expectEqual(Logbook.day(fmt.date(from:"2024-02-28T17:00:00Z")!,zone:TimeZone(secondsFromGMT:25200)!),d)
expectEqual(Logbook.day(fmt.date(from:"2024-02-28T16:59:59Z")!,zone:TimeZone(secondsFromGMT:25200)!),d-1)
expectEqual(day("2024-03-11")-day("2024-03-10"),1)
expect(Sea.step(5,0)==nil && Sea.step(6,2)==nil && Sea.step(0,3)==nil && Sea.step(35,1)==nil,"edges")
var b = Logbook.restore("malformed",day:d)
expectEqual(b.daily.seed,d)
b.rotate(-1)
expectEqual(b.daily.moves,0)
func solve(_ book:inout Logbook) {
    let r = book.current
    for i in r.slash.symmetricDifference(Sea(seed:r.seed).solution).sorted() { book.rotate(i) }
    expect(book.current.won,"solved by clicks")
}
let piece = Sea(seed:d).prisms.first!
b.rotate(piece)
let savedMove = try b.json
let savedOrientation = b.daily.slash
b = Logbook.restore(savedMove,day:d)
expectEqual(b.daily.slash,savedOrientation)
expectEqual(b.daily.moves,1)
solve(&b)
let count = b.daily.moves
b.rotate(piece)
expectEqual(b.daily.moves,count)
expectEqual(b.streak,1)
b.practice = true
solve(&b)
let savedPractice = try b.json
b = Logbook.restore(savedPractice,day:d+1)
expect(b.extra.won && b.practice && !b.daily.won,"independent saves")
expectEqual(b.streak,1)
b.practice = false
solve(&b)
expectEqual(b.streak,2)
b.update(d+3)
expectEqual(b.streak,0)
b.update(d)
expect(b.daily.won,"already solved date")
var invalid = b
invalid.daily.slash.insert(99)
let invalidSave = try invalid.json
expectEqual(Logbook.restore(invalidSave,day:d).days.count,0)
let ny = TimeZone(identifier:"America/New_York")!
expectEqual(Logbook.day(fmt.date(from:"2024-03-11T03:59:59Z")!,zone:ny),day("2024-03-10"))
expectEqual(Logbook.day(fmt.date(from:"2024-03-11T04:00:00Z")!,zone:ny),day("2024-03-11"))
