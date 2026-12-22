import SwiftUI
import Foundation

let treble = Pitch(clef:.treble,step:3)
let bass = Pitch(clef:.bass,step:6)
let initial = Lesson(note:treble)
expectEqual(initial.pitches(.treble).map(\.name),["C4","D4","E4","F4","G4","A4","B4","C5","D5","E5","F5","G5","A5"])
expectEqual(initial.pitches(.bass).map(\.name),["E2","F2","G2","A2","B2","C3","D3","E3","F3","G3","A3","B3","C4"])
expectEqual(treble.midi,69)
expectEqual(bass.midi,53)
expectEqual(Pitch(clef:.bass,step:10).midi,60)
expectEqual(Pitch(clef:.treble,step: -2).midi,60)
expectEqual(Pitch.key("a"),5)
expectEqual(Pitch.key("G"),4)
for bad in ["","?", "H", " A", "C4", "A♭","bb","🎵"] { expect(Pitch.key(bad) == nil, "reject invalid input") }
for clef in Clef.allCases {
    for p in initial.pitches(clef) {
        expectEqual(p.keyboardMidi(Pitch.semitones[p.index]),p.midi)
        expectEqual(Pitch.key(String(p.name.prefix(1))),p.index)
        for k in 0..<12 {
            expectEqual(p.keyboardMidi(k) % 12,k)
            expectEqual(p.keyboardMidi(k) - p.keyboardMidi(0), k)
        }
    }
}
let formatter = ISO8601DateFormatter()
let instant = formatter.date(from:"2024-02-28T16:59:59Z")!
let vietnam = TimeZone(identifier:"Asia/Ho_Chi_Minh")!
let utc = TimeZone(secondsFromGMT:0)!
let before = Pitch.daily(instant,zone:vietnam)
let after = Pitch.daily(instant.addingTimeInterval(1),zone:vietnam)
expect(before != after,"midnight changes the tile")
expectEqual(Pitch.daily(instant.addingTimeInterval(1),zone:utc),before)
expectEqual(Pitch.daily(instant.addingTimeInterval(86400),zone:vietnam),after)
let pacific = TimeZone(identifier:"America/Los_Angeles")!
let spring = formatter.date(from:"2026-03-08T08:00:00Z")!
expectEqual(Pitch.daily(spring,zone:pacific),Pitch.daily(spring.addingTimeInterval(23*3600-1),zone:pacific))
expect(Pitch.daily(spring,zone:pacific) != Pitch.daily(spring.addingTimeInterval(23*3600),zone:pacific),"23 hour day")
let yearEnd = formatter.date(from:"2026-12-31T23:59:59Z")!
let cycle = (0..<26).map { Pitch.daily(yearEnd.addingTimeInterval(Double($0)*86400),zone:utc).id }
expectEqual(Set(cycle).count,26)

var l = initial
l.advance(-1)
l.advance(.infinity)
l.advance(3600)
expectEqual(l.practiceTime,0)
l.advance(5.5)
l.answer(9)
expectEqual(l.totals.tries,0)
l.answer(0)
expectEqual(l.note,treble)
expectEqual(l.records[treble.id]?.seconds,5.5)
l.answer(3)
l.answer(treble.index)
expectEqual(l.totals.tries,1)
expectEqual(l.totals.wins,0)
expect(l.note != treble,"retry advances without a second score")
expectEqual(l.practiceTime,0)
l.advance(1.5)
l.answer(l.current.index)
expectEqual(l.streak,1)
expectEqual(l.totals.wins,1)
l.advance(30)
expectEqual(l.practiceTime,12)
l.changeClef(.bass)
expectEqual(l.note.clef,.bass)
expectEqual(l.practiceTime,0)
expectEqual(Lesson.restore(l.encoded!),l)

var adaptive = initial
let quick = Pitch(clef:.treble,step:4)
let mistake = Pitch(clef:.treble,step:5)
adaptive.log(treble,5,true)
adaptive.log(quick,0.5,true)
adaptive.log(mistake,0.5,false)
var counts = [String:Int]()
for n in 0..<3200 {
    counts[adaptive.pick(.treble,after:nil,draw:Double(n)/3200).id,default:0] += 1
}
expect(counts[treble.id]! > counts[quick.id]! * 3,"slow note returns more")
expect(counts[mistake.id]! > counts[quick.id]! * 2,"missed note returns more")
adaptive.log(treble,1,true)
expect(abs(adaptive.records[treble.id]!.seconds - 3.6) < 0.00001,"moving average")
for n in 0...100 { expect(adaptive.pick(.treble,after:quick,draw:Double(n)/100) != quick,"avoid repeats") }

var run = initial
run.start()
expectEqual(run.round?.queue.count,10)
for i in 1..<10 { expect(run.round!.queue[i-1] != run.round!.queue[i],"no repeated neighbors") }
run.advance(1)
run.answer(run.current.index)
run.answer(run.current.index)
expectEqual(run.totals.tries,1)
expectEqual(run.round?.score,1)
run.advance(900)
expectEqual(run.round?.elapsed,1)
run = Lesson.restore(run.encoded!)!
expectEqual(run.round?.choice,run.current.index)
run.advance(2)
expectEqual(run.round?.slot,1)
expect(run.round?.choice == nil,"unlocks next note")
run.advance(2)
run.advance(1)
expectEqual(run.totals.tries,2)
expectEqual(run.streak,0)
run.answer((run.current.index + 1) % 7)
expectEqual(run.round?.score,1)
for _ in 0..<24 { run.advance(1) }
expectEqual(run.round?.slot,10)
expect(run.round!.done,"ends on time")
run.answer(run.current.index)
expectEqual(run.totals.tries,10)
expectEqual(run.totals.wins,1)
expectEqual(Lesson.restore(run.encoded!),run)
run.start()
expectEqual(run.round?.score,0)
for _ in 0..<10 {
    run.advance(1)
    run.answer(run.current.index)
    run.advance(2)
}
expectEqual(run.round?.score,10)
expectEqual(run.streak,10)
run.changeClef(.bass)
expect(run.round == nil,"no stale queue after clef changes")
for bad in ["", "{}", "[1,2]", "{junk"] { expect(Lesson.restore(bad) == nil,"corrupt save") }
var invalid = initial
invalid.note.step = 101
expect(Lesson.restore(invalid.encoded!) == nil,"out of bounds pitch")
invalid = initial
invalid.round = Round(queue:[])
expect(Lesson.restore(invalid.encoded!) == nil,"empty timed queue")
invalid = initial
invalid.records[treble.id] = Record(tries:1,wins:2)
expect(Lesson.restore(invalid.encoded!) == nil,"invalid counts")

expectEqual(Piano.frequency(69),440)
expect(abs(Piano.frequency(60)-261.625565) < 0.001,"middle C")
for midi in [40,60,69,81] {
    let pcm = Piano.wave(midi)
    expectEqual(pcm.count,57644)
    expectEqual(String(data:pcm.prefix(4),encoding:.ascii),"RIFF")
    expectEqual(String(data:pcm[8..<12],encoding:.ascii),"WAVE")
    expectEqual(pcm.suffix(2),Data([0,0]))
    var crossings = 0
    var last = 0
    var peak = 0
    for i in stride(from:44,to:48044,by:2) {
        let v = Int(Int16(bitPattern:UInt16(pcm[i]) | UInt16(pcm[i+1]) << 8))
        peak = max(peak,abs(v))
        if last <= 0 && v > 0 { crossings += 1 }
        last = v
    }
    expect(peak > 5500 && peak < 25000,"signal amplitude")
    expect(abs(Double(crossings)-Piano.frequency(midi)) <= 2,"rendered frequency")
}
print("Checked notation, local calendar, weighted practice, rounds, persistence and synthesized audio.")

for size in [CGSize(width:350,height:96),CGSize(width:570,height:98),CGSize(width:350,height:220),CGSize(width:570,height:160)] {
    let staff = StaffLayout(size:size)
    let a = staff.space
    expect(staff.x(-1) >= 3.9*a,"bar clears clef")
    expect(staff.x(2) <= size.width - 1.6*a,"leading notes clear final bar")
    expect(staff.x(1)-staff.x(0) > 3*a,"upcoming notes have room")
    expect(staff.center-5.8*a > 3*a,"departing note clears clef")
    expect(staff.mid > a*3.7,"clef clears top and bottom")
}
