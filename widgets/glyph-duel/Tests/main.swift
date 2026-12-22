import Foundation

let deck = Sigil.deck
for a in Sigil.allCases {
    for b in Sigil.allCases {
        let beats = a != b && (a == .wild || (a == .flame && b == .stone) ||
            (a == .stone && b == .tide) || (a == .tide && b == .flame))
        let expected = beats ? 3 : 2
        expectEqual(a.power(against:b,previous:nil),expected)
        expectEqual(a.power(against:b,previous:a),expected-1)
    }
}
expectEqual(Rival.watcher.pick(deck,previous:.flame,roll:15),1)
expectEqual(Rival.echo.pick(deck,previous:.flame,roll:15),0)
expectEqual(Rival.smith.pick(deck,previous:nil,roll:15),2)
var g = Duel(streak:3,best:3)
g.cycle(-1)
expectEqual(g.rival,.smith)
g.cycle(1)
expectEqual(g.rival,.watcher)
let fresh = g
g.advance(1)
g.play(-1)
g.play(3)
expectEqual(g,fresh)
expectEqual(g.time,"2:00")
g.committed = 2
g.play(0,rare:false,enemyRare:false)
expectEqual(g.marker,1)
g.cycle(1)
expectEqual(g.rival,.watcher)
g.committed = 2
g.play(1,rare:true,enemyRare:true)
expectEqual(g.marker,1) // Stone beats Tide but Stone repeated
expectEqual(g.hand,[.flame,.wild,.stone])
expectEqual(g.enemy,[.flame,.tide,.wild])
g.committed = 0
g.play(0,rare:true,enemyRare:true)
expectEqual(g.hand,[.flame,.wild,.stone])
expectEqual(g.enemy,[.flame,.tide,.wild])
g.committed = 0
g.play(1,rare:true,enemyRare:false)
expectEqual(g.hand,deck)
expectEqual(g.marker,3)
g.advance(2.1)
expectEqual(g.time,"1:58")
g.advance(-1)
g.advance(1700)
expectEqual(g.time,"1:58")
do {
    let save = try g.encoded()
    let restored = try Duel.decode(save)
    expectEqual(restored,g)
    for invalid in ["", "{}", "{bad", save.replacingOccurrences(of:"Tide",with:"bogus")] {
        expect((try? Duel.decode(invalid)) == nil,"invalid data")
    }
    var bad = g
    bad.committed = 3
    expect((try? Duel.decode(bad.encoded())) == nil,"commit out of bounds")
    bad = g
    bad.hand = [.wild,.wild,.stone]
    expect((try? Duel.decode(bad.encoded())) == nil,"two wilds")
    bad = g
    bad.hand = []
    expect((try? Duel.decode(bad.encoded())) == nil,"empty hand")
} catch { expect(false,"round trip failed") }
g.marker = 4
g.committed = 0
g.play(1)
expectEqual(g.marker,5)
expectEqual(g.phase,.victory)
expectEqual(g.streak,4)
expectEqual(g.best,4)
let won = g
g.play(1)
g.advance(2)
g.finish()
expectEqual(g,won)
g.restart()
expectEqual(g.time,"2:00")
expectEqual(g.streak,4)
g.committed = 0
g.play(2)
g.marker = -4
g.committed = 1
g.play(2)
expectEqual(g.marker,-4)
g.committed = 0
g.play(2)
expectEqual(g.marker,-5)
expectEqual(g.phase,.defeat)
expectEqual(g.streak,0)
expectEqual(g.best,4)
for marker in [-1,0,1] {
    var d = Duel(streak:7,best:8)
    d.play(0)
    d.marker = marker
    for _ in 0..<119 { d.advance(1) }
    expectEqual(d.time,"0:01")
    d.advance(1.1)
    expectEqual(d.time,"0:00")
    expectEqual(d.phase,marker == -1 ? .defeat : marker == 0 ? .draw : .victory)
    expectEqual(d.streak,marker == -1 ? 0 : marker == 0 ? 7 : 8)
}
for rival in Rival.allCases {
    var d = Duel(rival:rival)
    for i in 0..<3000 {
        if d.ended { d.restart() }
        d.play(i%3)
        d.advance(1.5)
        expect(d.hand.count == 3 && Set(d.hand).count == 3,"player hand")
        expect(d.enemy.count == 3 && Set(d.enemy).count == 3,"rival hand")
        expect(abs(d.marker) <= 5,"track limits")
        if i%50 == 0 {
            let saved = try? Duel.decode(d.encoded())
            expect(saved == d,"state restored")
        }
    }
    d.restart()
    d.play(1)
    d.finish(concede:true)
    expectEqual(d.phase,.defeat)
    expectEqual(d.streak,0)
}
print("All matchup, timing, personality, persistence and streak checks completed, including 9000 simulated plays.")
