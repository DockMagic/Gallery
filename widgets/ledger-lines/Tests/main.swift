import Foundation

let utc = TimeZone(secondsFromGMT:0)!
let east = TimeZone(secondsFromGMT:7*3600)!
let west = TimeZone(secondsFromGMT:-8*3600)!
let iso = ISO8601DateFormatter()
let leap = iso.date(from:"2024-02-29T17:00:00Z")!
expectEqual(SewingBook.day(leap,in:utc),20240229)
expectEqual(SewingBook.day(leap,in:east),20240301)
expectEqual(SewingBook.day(leap.addingTimeInterval(-1),in:east),20240229)
expectEqual(SewingBook.day(iso.date(from:"2027-01-01T01:00:01Z")!,in:west),20261231)

let grid = Pasture(n:2,sheep:[1,2],numbers:[0:1,3:1],solution:[0,1])
expect(!grid.inspect([]).solved,"Multiple clues require a fence")
expect(grid.inspect([]).wrong.isEmpty,"A possible split should not warn")
expect(grid.inspect([0,1]).solved,"Two columns")
expect(grid.inspect([2,3]).solved,"Two rows are equally valid")
expectEqual(grid.inspect([0,2]).wrong,Set([0,1,2,3]))
expectEqual(grid.inspect([0,1,2,3]).matched.count,0)
expect(!grid.inspect([0,1,2,3]).solved,"No singletons")
let blank = Pasture(n:2,sheep:[1],numbers:[0:1],solution:[])
let isolated = blank.inspect([1,3])
expectEqual(isolated.wrong,Set([3]))
expectEqual(isolated.happy,Set([0,1,2]))
expect(!isolated.solved,"All numbers correct with one empty pen is not a win")
let wrong = Pasture(n:2,sheep:[1,2],numbers:[0:2,3:1],solution:[])
expectEqual(wrong.inspect([0,1]).matched,Set([3]))
expectEqual(wrong.inspect([0,1]).wrong,Set([0,2]))

for m in GameMode.allCases {
    let b = Pasture.make(m,seed:20261223)
    let n = m.side
    expectEqual(b.solution,Pasture.make(m,seed:20261223).solution)
    expectEqual(b.numbers,Pasture.make(m,seed:20261223).numbers)
    expectEqual(b.sheep,Pasture.make(m,seed:20261223).sheep)
    expect(b.numbers != Pasture.make(m,seed:20261224).numbers,"Next board")
    for e in 0..<b.edgeCount {
        let (a,z) = b.segment(e)
        expectEqual(b.hit(CGPoint(x:(a.x+z.x)/2,y:(a.y+z.y)/2)),Optional(e))
        expectEqual(b.stroke(from:a,to:z),[e])
        expectEqual(b.stroke(from:z,to:a),[e])
    }
    expectEqual(b.stroke(from:CGPoint(x:0,y:1),to:CGPoint(x:n,y:1)),Array(n*(n-1)..<(n*n)))
    expectEqual(b.stroke(from:CGPoint(x:1,y:n),to:CGPoint(x:1,y:0)),(0..<n).reversed().map{$0*(n-1)})
    expect(b.hit(CGPoint(x:1,y:1)) == nil,"corner")
    expect(b.hit(CGPoint(x:0.5,y:0.5)) == nil,"cell center")
    expect(b.hit(CGPoint(x:0,y:0.5)) == nil,"fixed border")
    expect(b.hit(CGPoint(x:-1,y:1.5)) == nil,"outside")
    for seed in 1...120 {
        let p = Pasture.make(m,seed:seed)
        expectEqual(p.numbers.count,m.penCount)
        expectEqual(p.sheep.count,p.numbers.values.reduce(0,+))
        expect(p.sheep.isDisjoint(with:p.numbers.keys),"Sheep clear of numbers")
        expect(!p.inspect([]).solved,"starts unfinished")
        let result = p.inspect(p.solution)
        expect(result.solved && result.wrong.isEmpty,"solvable")
        expectEqual(result.matched.count,m.penCount)
        expect(!p.inspect(Set(0..<p.edgeCount)).solved,"all closed")
    }
    print(m.rawValue,"120 boards and edge checks passed")
}
do {
    var book = try SewingBook.load(nil,day:20260227)
    expect(!book.todayDone,"Fresh")
    book.current.completed = true
    book.current.fences = [1,3]
    book.mode = .large
    book.current.fences = [6,7,8]
    book.current.remember([6])
    book.mistakes = true
    var copy = try SewingBook.load(book.encode(),day:20260227)
    expect(copy.todayDone && copy.mistakes,"Saved daily and toggle")
    expectEqual(copy.mode,GameMode.large)
    expectEqual(copy.current.fences,Set([6,7,8]))
    copy.current.undo()
    expectEqual(copy.current.fences,Set([6]))
    copy.current.undo()
    expectEqual(copy.current.fences,Set([6]))
    copy.prepare(day:20260228)
    expect(!copy.todayDone,"New day")
    expectEqual(copy.current.fences,Set([6]))
    copy.mode = .daily
    expect(copy.current.fences.isEmpty,"New daily fences")
    for _ in 0...100 { copy.current.remember([0]) }
    expectEqual(copy.current.history.count,70)
    copy.current.fences = [60]
    let invalid = try copy.encode()
    for text in ["", "{}", "not JSON",invalid] {
        expect((try? SewingBook.load(text,day:20260228)) == nil,"Bad saved state")
    }
    print("Dates, region counts, saved state, undo and invalid data passed")
} catch { expect(false,"Unexpected storage error") }

@MainActor func testSession() {
    let game = FlockGame(example:"Start")
    game.sew([0,1],erase:false)
    game.sew([1,2],erase:false)
    game.finish()
    expectEqual(game.book.current.fences,Set([0,1,2]))
    expectEqual(game.book.current.history.count,1)
    game.sew([1],erase:true)
    game.finish()
    expectEqual(game.book.current.fences,Set([0,2]))
    game.undo()
    expectEqual(game.book.current.fences,Set([0,1,2]))
    game.clear()
    expect(game.book.current.fences.isEmpty,"Reset")
    game.undo()
    expectEqual(game.book.current.fences,Set([0,1,2]))
    game.clear()
    game.sew(Array(game.board.solution),erase:false)
    game.finish()
    expect(game.report.solved && game.book.todayDone,"Daily complete")
    game.undo()
    expect(game.book.todayDone && !game.report.solved,"Daily stays earned")
    game.select(.small)
    game.sew([2],erase:false)
    game.select(.large)
    game.select(.small)
    expectEqual(game.book.current.fences,Set([2]))
    let old = game.book.current.seed
    game.select(.small,fresh:true)
    expect(game.book.current.fences.isEmpty && game.book.current.seed != old,"Fresh practice")
}
MainActor.assumeIsolated { testSession() }

expectEqual(FlockMotion.hop(age:0),0)
expectEqual(FlockMotion.hop(age:0.275),1)
expectEqual(FlockMotion.hop(age:0.55),0)
expectEqual(FlockMotion.hop(age:4),0)
expect(FlockMotion.stitch(age:0) < 0.1,"Stitch begins at the endpoint")
expectEqual(FlockMotion.stitch(age:0.12),0.5)
expectEqual(FlockMotion.stitch(age:0.24),1)
expectEqual(FlockMotion.stitch(age:1),1)
