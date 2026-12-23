import Foundation
import AVFoundation

let concert = Pitch(octave:4)
expect(concert.hz == 440, "concert.hz == 440")
expect(Pitch().hz == 220, "Pitch().hz == 220")
expect(Pitch(octave:4,a:415).hz == 415, "Pitch(octave:4,a:415).hz == 415")
expect(Pitch(octave:4,a:446).hz == 446, "Pitch(octave:4,a:446).hz == 446")
expect(!Pitch(a:414.99).valid && !Pitch(a:446.01).valid, "!Pitch(a:414.99).valid && !Pitch(a:446.01).valid")
expect(!Pitch(a:.nan).valid && !Pitch(a:.infinity).valid, "!Pitch(a:.nan).valid && !Pitch(a:.infinity).valid")
expect(Pitch(note:Int.max,octave:Int.min).hz == 0, "Pitch(note:Int.max,octave:Int.min).hz == 0")
expect(Pitch(note:12).label == "—", "Pitch(note:12).label == \"—\"")
expect(!Pitch(octave:9).valid && !Pitch(octave:-1).valid, "!Pitch(octave:9).valid && !Pitch(octave:-1).valid")
expect(concert.drag(-10000) == 415 && concert.drag(10000) == 446, "concert.drag(-10000) == 415 && concert.drag(10000) == 446")
expect(concert.drag(.nan) == 440, "concert.drag(.nan) == 440")
let cello = Pitch(note:0,octave:2,a:440,fifth:true)
expect(abs(cello.hz - 65.4063913) < 0.000001, "abs(cello.hz - 65.4063913) < 0.000001")
expect(cello.upper == cello.hz*1.5, "cello.upper == cello.hz*1.5")
let stored = try cello.saved()
let restored = try Pitch.read(stored)
expect(restored == cello && !stored.contains("playing"), "restored == cello && !stored.contains(\"playing\")")
let old = try Pitch.read(#"{"note":9,"octave":4,"a":440}"#)
expect(old == concert, "old == concert")
for bad in ["", "[]", "{}", #"{"note":-1,"octave":4,"a":440}"#, #"{"note":1,"octave":2,"a":1e300}"#, #"{"note":1,"octave":2,"a":440,"fifth":"yes"}"#] {
    expect((try? Pitch.read(bad)) == nil, "(try? Pitch.read(bad)) == nil")
}
var worst = 0.0
for a in [415.0,432.1,440,446] {
    for octave in 0...8 {
        for note in 0..<12 {
            let p = Pitch(note:note,octave:octave,a:a,fifth:true)
            let l = p.loop
            expect(l.cycles%2 == 0, "l.cycles%2 == 0")
            expect(abs(p.sample(2 * .pi * Double(l.cycles))) < 1e-9, "abs(p.sample(2 * .pi * Double(l.cycles))) < 1e-9")
            let actual = Double(l.rate*l.cycles)/Double(l.frames)
            worst = max(worst,abs(1200*log2(actual/p.hz)))
        }
    }
}
expect(worst < 0.001, "worst < 0.001")
for i in 0...1000 { expect(abs(cello.sample(Double(i))) < 1, "abs(cello.sample(Double(i))) < 1") }
let wav = cello.wave()
expect(wav.count == 44 + cello.loop.frames*2, "wav.count == 44 + cello.loop.frames*2")
let sound = try AVAudioPlayer(data:wav)
expect(abs(sound.duration - Double(cello.loop.cycles)/cello.hz) < 0.0001, "abs(sound.duration - Double(cello.loop.cycles)/cello.hz) < 0.0001")
print("Measured. Worst error across 432 pitches in cents",worst)
