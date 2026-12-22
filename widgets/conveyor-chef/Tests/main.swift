import Foundation

expectEqual(Round.number("1"), 1)
expectEqual(Round.number("6"), 6)
for invalid in ["", "x", "0", "7", "11", " 2", "1.0", "-1"] {
    expect(Round.number(invalid) == nil, "reject non-key \(invalid)")
}
expectEqual(Kitchen.delta(0.75), 0.75)
expectEqual(Kitchen.delta(20), 0)
expectEqual(Kitchen.delta(-60), 0)
expectEqual(Round.distance(0),0)
expect(Round.distance(90)-Round.distance(89) > Round.distance(1), "acceleration")
expect(abs(Round.distance(90)-71.1) < 0.0001,"belt integral")
var r = Round()
expectEqual(r.clock,"1:30")
expectEqual(r.visible(at:0,reduced:false),[0,1,2,3,4])
r.pick(-1)
r.pick(5)
expect(r.plate.isEmpty,"no offscreen picks")
r.pick(2)
r.pick(2)
expectEqual(r.plate,[.egg])
r.pick(0)
r.pick(1)
expectEqual(r.score,100)
expectEqual(r.lives,3)
expect(r.feedback == .correct,"serve in any order")
r.pick(3)
expectEqual(r.lives,3)
r.advance(to:0.79)
expect(r.feedback == nil && r.plate.isEmpty && Set(r.ticket).count == 3,"new order after bounce")
r.advance(to:30)
expectEqual(r.clock,"1:00")
r.advance(to:15)
r.advance(to:.nan)
expectEqual(r.elapsed,30)
r.advance(to:89.999)
expectEqual(r.clock,"0:01")
r.advance(to:91)
expect(r.ended && r.clock == "0:00","end exactly at 90")
expectEqual(r.elapsed,90)
let count = r.taken.count
r.pick(72)
expectEqual(r.taken.count,count)

var wrong = Round()
wrong.batch = Sushi.allCases + Sushi.allCases
wrong.pick(0)
wrong.advance(to:2)
wrong.pick(5)
expect(wrong.feedback == .wrong && wrong.lives == 2,"duplicate ingredient")
wrong.advance(to:3)
expect(wrong.plate.isEmpty && wrong.taken.contains(5),"clear plate")
wrong.pick(3)
wrong.advance(to:4)
wrong.pick(4)
expect(wrong.ended && wrong.lives == 0 && wrong.score == 0,"three strikes")
wrong.advance(to:90)
expectEqual(wrong.elapsed,4)
var missed = Round()
missed.advance(to:2)
missed.pick(0)
expect(missed.plate.isEmpty && missed.lives == 3,"rolled away")

var book = Cookbook()
expectEqual(book.best,0)
for plates in [3,8,2,13,6,6,4,0] {
    var next = Round()
    book.update(next)
    next.served = plates
    next.advance(to:90)
    book.update(next)
    book.update(next)
}
expectEqual(book.scores,[1300,800,600,600,400])
expectEqual(book.best,1300)
do {
    let empty = try Cookbook.load(nil)
    expect(empty.round == nil && empty.scores.isEmpty,"first run")
    var partial = Round()
    partial.pick(0)
    partial.advance(to:2.375)
    book.update(partial)
    let copy = try Cookbook.load(book.encode())
    expectEqual(copy.round?.plate,[.salmon])
    expectEqual(copy.round?.ticket,partial.ticket)
    expectEqual(copy.round?.batch,partial.batch)
    expectEqual(copy.round?.elapsed,partial.elapsed)
    expectEqual(copy.round?.taken,[0])
    expectEqual(copy.scores,book.scores)
    partial.batch = []
    book.round = partial
    let broken = try book.encode()
    for bad in [broken,"invalid","{}","{\"scores\":[-100]}","{\"scores\":[400,900]}"] {
        expect((try? Cookbook.load(bad)) == nil,"reject damaged save")
    }
} catch { expect(false,"save failed \(error)") }

// Play whole rounds with normal and reduced motion, including every batch boundary.
for reduced in [true,false] {
    var minServed = 99
    for _ in 0..<20 {
        var sim = Round()
        let fps = reduced ? 1 : 24
        var consistent = true
        for frame in 0...90*fps {
            sim.advance(to: Double(frame)/Double(fps))
            let ids = sim.visible(at:sim.elapsed,reduced:reduced)
            consistent = consistent && Set(ids.map(Round.key)).count == ids.count && sim.valid
            if sim.feedback == nil {
                for id in ids {
                    if let sushi = sim.food(id), sim.ticket.contains(sushi), !sim.plate.contains(sushi) {
                        sim.pick(id,reduced:reduced)
                    }
                }
            }
        }
        expect(consistent && sim.ended && sim.valid && sim.lives == 3,"valid full round")
        minServed = min(minServed,sim.served)
    }
    print("Minimum plates in simulated rounds (reduced motion \(reduced)): \(minServed)")
    expect(minServed > 10,"enough matching ingredients throughout")
}

// A new batch can reach the edge between two presentation frames.
var scroll = Round()
var fits = true
for i in 0...2160 {
    scroll.advance(to:Double(i)/24)
    let moving = scroll.carriers(at:scroll.elapsed,reduced:false)
    fits = fits && (4...5).contains(moving.count)
    for id in moving {
        let x = Round.position(id,at:scroll.elapsed,reduced:false)
        let half = min(1,min(x,5-x)/0.47)*43
        fits = fits && x*93.6 >= half && (5-x)*93.6 >= half && scroll.food(id) != nil
    }
}
expect(fits,"moving targets and their keycaps stay inset")
var lastMoment = Round()
lastMoment.advance(to:89.999)
let lastIDs = lastMoment.visible(at:lastMoment.elapsed,reduced:false)
let lastSet = Array(lastIDs.prefix(3))
lastMoment.ticket = lastSet.compactMap { lastMoment.food($0) }
for id in lastSet { lastMoment.pick(id) }
lastMoment.advance(to:90)
expect(lastMoment.score == 100 && lastMoment.ended,"last second serve counts")
