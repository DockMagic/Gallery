import Foundation

var free = Machine([Piece(.marble,4,1)])
free.advance(0.2)
let initial = free.balls[0].v.y
free.advance(0.2)
expect(initial > 6 && free.balls[0].v.y > 1.9*initial,"Gravity accelerates the marble")
expect(abs(free.balls[0].p.y-3.56) < 0.05,"Fixed-step drop distance")
free.advance(6)
expect(abs(free.balls[0].p.y-18.45)<0.01,"Floor settles")

var ramp = Machine([Piece(.marble,5,2),Piece(.ramp,7,5)])
ramp.advance(0.9)
expect(ramp.balls[0].v.x>4 && ramp.balls[0].spin>1,"Rolls and spins downhill")
var bumper = Machine([Piece(.marble,7,2),Piece(.bumper,7,6)])
bumper.advance(0.5)
expect(bumper.balls[0].v.y < -7 && bumper.impact > 10,"Bumper rebound and impact sound threshold")
var pair = Machine([Piece(.marble,4,5),Piece(.marble,6,5)])
pair.balls[0].v.x = 7
pair.advance(0.2)
expect(pair.balls[1].v.x>5 && pair.balls[0].v.x<2,"Marbles exchange momentum")
var funnel = Machine([Piece(.marble,13,3),Piece(.funnel,15,8)])
funnel.advance(0.92)
expect(abs(funnel.balls[0].p.x-15)<1.2 && funnel.balls[0].p.y>9,"Funnel guides through the throat")
var curve = Machine([Piece(.marble,10.8,5),Piece(.curve,10,9)])
curve.advance(0.75)
expect(curve.balls[0].v.x < -2,"Curve redirects")
var run = Machine(Plans.starter)
run.advance(2.35)
expect(abs(run.rotors[3].speed)>0.1,"Off-center collision spins the paddles")
run.advance(997.65)
print("Starter returns in 1,000 seconds",run.deliveries)
expect(run.deliveries>280,"Both marbles continue looping")
var chunked = Machine(Plans.starter)
for _ in 0..<3000 { chunked.advance(1.0/30) }
var direct = Machine(Plans.starter)
direct.advance(100)
expectEqual(chunked.deliveries,direct.deliveries)
expect((chunked.balls[0].p-direct.balls[0].p).length < 0.2,"Frame-rate independence")

let fixes: [[Piece]] = [[Piece(.ramp,11,8)], [Piece(.lift,5,9.5),Piece(.ramp,9,4)], [Piece(.ramp,16,13,22)]]
for i in 6...8 {
    let base = Plans.initial(i)
    var start = Machine(base)
    start.advance(10)
    expect(!start.won,"No automatic win on board \(i)")
    var solved = Machine(base+fixes[i-6])
    solved.advance(8)
    expect(solved.won,"Can solve board \(i)")
}
expect(!Machine([]).won,"Empty board has no victory")
var multi = Machine([Piece(.marble,8,3),Piece(.marble,18,3),Piece(.cup,8,11)])
multi.advance(2)
expect(!multi.won && multi.balls[0].caught,"Each marble must reach a cup")
for part in Part.allCases {
    var piece = Piece(part,16,9.5)
    piece.rotate(-1)
    piece.rotate(1)
    expectEqual(piece.turns,0)
    var inset = true
    for _ in 0..<24 {
        piece.rotate()
        for corner in [V(-10,-10),V(42,30)] {
            piece.snap(corner)
            for v in part.paths.flatMap({$0}) {
                let p = piece.center+v.rotated(piece.angle)
                if min(p.x,p.y,32-p.x,19-p.y)<part.radius+0.3 { inset = false }
            }
        }
    }
    expect(inset,"Board inset after snapping and rotating \(part.rawValue)")
}
var book = Plans()
book.index = 2
book.parts = fixes[1]
book.solved = [7,8]
book.sound = false
do {
    let restored = try Plans.decode(book.encode())
    expect(restored.index==2 && restored.parts==fixes[1] && restored.solved==[7,8] && !restored.sound,"Round-trip edits, sound and solved state")
    expect(restored.layouts[0]==Plans.starter && restored.layouts[3].isEmpty,"Slots stay separate")
    book.index = 99
    let bad = try book.encode()
    expect((try? Plans.decode(bad)) == nil,"Reject invalid board index")
    expect((try? Plans.decode("{}")) == nil,"Reject damaged storage")
} catch { expect(false,"Plan encoding") }
expect(free.settled && !run.settled,"Idle runs can stop without interrupting a lift")
MainActor.assumeIsolated {
    let s = Workshop(preview:"Running")
    let r = s.session!
    let first = r.frame(1,sound:false)
    let moving = r.frame(1.1,sound:false)
    expect(moving.elapsed > first.elapsed,"Moving while open")
    s.pause()
    let paused = !s.playing && r.last == nil
    expect(paused,"Closing clears the animation clock")
    s.go()
    let resumed = r.frame(1.25,sound:false)
    expectEqual(moving.elapsed,resumed.elapsed)
    let wake = r.frame(600,sound:false)
    expectEqual(resumed.elapsed,wake.elapsed)
    let sound = Run.note(710)
    expect(sound.count == 4454 && String(decoding:sound.prefix(4),as:UTF8.self) == "RIFF","Clack PCM data and header")
}
