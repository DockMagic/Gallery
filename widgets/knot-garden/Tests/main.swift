import Foundation
var book = Logbook()
for level in 1...11 {
    book.level = level
    var r = book.fresh
    expect(r.conflicts().1>0,"tangled")
    let target = RoundState.ring(level+4)
    r.points = target
    expectEqual(r.conflicts().1,0)
    r.move(0,to:target[1])
    r.move(1,to:target[1])
    expectEqual(r.moves,0)
    r.points[0] = CGPoint(x:242,y:186)
    r.move(0,to:target[0])
    expectEqual(r.best,1)
    book.game = r
    book.reset()
    expectEqual(book.game.best,1)
    expectEqual(book.game.moves,0)
}
book.level = 0
for day in 20261201...20261231 {
    book.roll(day)
    expect(book.game.conflicts().1>0,"daily tangled")
    expectEqual(book.game.points,book.fresh.points)
}
book.game.best = 3
book.game.moves = 8
let raw = String(decoding:try! JSONEncoder().encode(book),as:UTF8.self)
let saved = try! Logbook.parse(raw)
expect(saved.cleared,"daily record")
expectEqual(saved.game.points,book.game.points)
expectEqual(saved.game.moves,8)
book.roll(20270101)
expect(!book.cleared,"new day")
expectEqual(book.games[11]?.best,1)
expect((try? Logbook.parse("{}")) == nil,"invalid JSON structure")
expectEqual(Logbook.date(Date(timeIntervalSince1970:0),zone:TimeZone(secondsFromGMT:-3600)!),19691231)
expectEqual(Logbook.date(Date(timeIntervalSince1970:0),zone:TimeZone(secondsFromGMT:3600)!),19700101)
let a = CGPoint.zero, b = CGPoint(x:10,y:10), c = CGPoint(x:10,y:0), d = CGPoint(x:0,y:10)
expect(Line.intersects(a,b,c,d),"cross")
expect(!Line.intersects(a,c,d,b),"parallel")
expect(Line.intersects(a,b,CGPoint(x:1,y:1),b),"overlap")
expectEqual(RoundState.clamp(CGPoint(x:-40,y:700)),CGPoint(x:34,y:338))
