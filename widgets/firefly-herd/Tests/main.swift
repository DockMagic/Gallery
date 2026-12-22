import Foundation

var game = Meadow()
expectEqual(game.total,12)
expectEqual(game.caught,0)
expectEqual(game.cleared,0)
game.reset(0)
game.reset(2)
game.reset(Int.max)
expectEqual(game.level,1)
expectEqual(Meadow.clock(0),"0:00.0")
expectEqual(Meadow.clock(59.95),"1:00.0")
expectEqual(Meadow.clock(3599.99),"1:00:00")
expectEqual(Meadow.clock(90000),"1d 1h")
expectEqual(Meadow.clock(.nan),"0:00.0")
expectEqual(Meadow.clock(-3),"0:00.0")
expectEqual(V(3,4).limited(2.5),V(1.5,2))
expectEqual(V.zero.limited(1),V.zero)
let start = game.flies[0].p
let oldWind = game.breeze
let brightness = game.flies.map { $0.light(0) }
expect(brightness.max()! - brightness.min()! > 0.6,"independent blink phases")
let frog = game.frog(0)
var maxHop = 0.0
for _ in 0..<144 {
    game.advance(1/12,pointer:nil)
    maxHop = max(maxHop,game.frog(0).hop)
}
expect(maxHop > 0.95,"frog hops")
expect(game.frog(0).p != frog.p,"frog changes position")
expect(oldWind != game.breeze,"breeze changes")
expect(game.flies[0].p != start,"idle drift")
expectEqual(game.elapsed,0)
expectEqual(game.caught,0)
var twin = game
let pointer = game.flies[0].p - V(32,0)
game.advance(0.1,pointer:pointer)
twin.advance(0.1,pointer:nil)
expect(game.flies[0].v.x > twin.flies[0].v.x+10,"pointer repels")
expect(abs(game.elapsed-0.1) < 1e-6,"timer starts on encounter")
let instant = game.t
game.advance(3600,pointer:pointer)
game.advance(-1,pointer:pointer)
game.advance(.nan,pointer:pointer)
expectEqual(game.t,instant)
game.advance(1,pointer:nil)
expect(abs(game.elapsed-1.1)<1e-6,"normal one-second steps")
do {
    let fresh = try Meadow.restore(nil)
    expectEqual(fresh.total,12)
    let roundTrip = try Meadow.restore(game.encoded())
    expectEqual(roundTrip.flies[3].p,game.flies[3].p)
    expectEqual(roundTrip.elapsed,game.elapsed)
    expectEqual(roundTrip.started,true)
    var invalid = game
    invalid.level = -1
    let malformed = try invalid.encoded()
    expect((try? Meadow.restore(malformed)) == nil,"bad level")
    invalid = game
    invalid.records = []
    let missing = try invalid.encoded()
    expect((try? Meadow.restore(missing)) == nil,"bad record count")
    expect((try? Meadow.restore("{")) == nil,"bad JSON")
} catch { expect(false,"save failed") }

game.reset(1)
for n in 1...8 {
    game.reset(n)
    expectEqual(game.level,n)
    expectEqual(game.total,10+2*n)
    expectEqual(game.frogCount,1+n/2)
    var inBounds = true
    var inFlight = false
    var checkedMidCatch = false
    for _ in 0..<1800 {
        let far = game.flies.filter { $0.landing == nil }.max { ($0.p-Meadow.jar).length < ($1.p-Meadow.jar).length }
        let q = far.map { $0.p + ($0.p-Meadow.jar).limited(52) }
        game.advance(0.05,pointer:q)
        for i in game.flies.indices {
            let p = game.position(i)
            inBounds = inBounds && (40...584).contains(p.x) && (40...376).contains(p.y)
            if let phase = game.flies[i].landing, phase < 1 { inFlight = true }
        }
        if inFlight && !checkedMidCatch {
            checkedMidCatch = true
            if let restored = try? Meadow.restore(game.encoded()) { game = restored }
            else { expect(false,"mid-catch restore") }
        }
        if game.finished { break }
    }
    print("Level",n,game.caught,"caught in",Meadow.clock(game.elapsed))
    expect(inBounds,"inside meadow")
    expect(inFlight,"curved entry")
    expect(game.finished,"level can be cleared")
    expectEqual(game.cleared,n)
    expectEqual(game.best,game.elapsed)
    let time = game.elapsed
    game.advance(0.2,pointer:.zero)
    expectEqual(game.elapsed,time)
}
if let stored = try? Meadow.restore(game.encoded()) {
    expect(stored.finished,"restore finished round")
    expectEqual(stored.cleared,8)
    expectEqual(stored.records,game.records)
} else { expect(false,"restore records") }

let first = game.records[0]
for extra in [100.0,1.0] {
    game.reset(1)
    game.started = true
    game.t = extra
    game.elapsed = extra
    for i in game.flies.indices { game.flies[i].landing = 0.99 }
    game.advance(0.08,pointer:nil)
    expectEqual(game.improved,extra == 1)
    expectEqual(game.cleared,8)
    expectEqual(game.best,extra == 1 ? game.elapsed : first)
}

for n in 1...8 {
    game.reset(n)
    var closest = 999.0
    for sample in 0..<3600 {
        game.t = Double(sample)/12
        for i in 0..<game.frogCount {
            let p = game.frog(i).p
            closest = min(closest, (Meadow.jar-p).length-20)
            for j in 0..<i {
                closest = min(closest,(p-game.frog(j).p).length)
            }
        }
    }
    expect(closest > 52,"room to hop on level \(n)")
}
