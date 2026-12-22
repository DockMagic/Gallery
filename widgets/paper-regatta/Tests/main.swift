import Foundation
var book = Logbook()
book.record(Race())
expectEqual(book.place,[0,0,0])
for i in 0..<3 {
    var a = Race(course:i,running:true)
    var b = a
    a.advance(8)
    a.advance(-1)
    expectEqual(a.time,0)
    a.steer(1)
    a.steer(1)
    expectEqual(a.target,0.24)
    for _ in 0..<72 {
        b.advance(1.0/24)
        a.advance(1.0/24)
    }
    expect(a.distance>b.distance,"pad penalty")
    var r = Race(course:i,running:true)
    r.puff()
    expectEqual(r.boost,105)
    r.advance(0.25)
    let savedBoost = r.boost
    r.puff()
    expectEqual(r.boost,savedBoost)
    for _ in 0..<1200 where r.running {
        if abs(r.needle)<0.2 { r.puff() }
        if let next = r.pads.first(where:{$0.0 > r.distance}) {
            if next.1 <= 0 && r.target<0.2 { r.steer(1) }
            if next.1 > 0 && r.target > -0.2 { r.steer(-1) }
        }
        r.advance(1.0/24)
    }
    print(i,r.rank,r.time,r.distance)
    expect(r.finished && r.rank==1,"winnable")
    let time = r.time
    r.advance(0.4)
    expectEqual(time,r.time)
    book.record(r)
    for _ in 0..<50 { b.advance(1) }
    expect(b.finished && b.rank==3,"drift")
    book.record(b)
    expectEqual(book.best[i],time)
    expectEqual(book.place[i],3)
}
expectEqual(book.wins,3)
let raw = String(decoding:try JSONEncoder().encode(book),as:UTF8.self)
expectEqual(Logbook.read(raw)?.best,book.best)
expectEqual(Logbook.read(raw)?.place,book.place)
expectEqual(Logbook.read(raw)?.wins,3)
expect(Logbook.read("bad")==nil,"invalid data")
book.best = []
expect(Logbook.read(String(decoding:try! JSONEncoder().encode(book),as:UTF8.self))==nil,"short array")
var second = Race(time:17.9,distance:1650)
expectEqual(second.rank,2)
var reduced = Race(running:true,stepped:true)
reduced.puff()
expectEqual(reduced.boost,196)
reduced.advance(1)
expect(abs(reduced.needle)>0.99,"stepped peak")
reduced.advance(1)
expect(abs(reduced.needle)<0.01,"stepped center")
var slow = Race(running:true)
var fast = slow
slow.puff()
fast.puff()
slow.advance(1)
for _ in 0..<24 { fast.advance(1.0/24) }
expect(abs(slow.distance-fast.distance)<1,"consistent drift across frame rates")
