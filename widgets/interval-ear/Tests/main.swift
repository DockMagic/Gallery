import Foundation
var progress = Practice()
expect(progress.available == [2,7,12],"Starting choices")
expect(Set(order) == Set(1...12),"Every semitone exactly once")
expect(names[2]=="Major second" && names[7]=="Perfect fifth" && names[12]=="Octave","C to D, G and high C")
expect(abs(Tone.hz(60)-261.626)<0.001,"Middle C")
expect(abs(Tone.hz(67)-391.995)<0.001,"G above middle C")
expect(Tone.hz(69)==440 && Tone.hz(81)==880,"A octave")
expect(Direction.down.steps(7)==[7,0],"Descending fifth")
expect(Direction.up.steps(2)==[0,2],"Ascending second")
let fifth = Round(root:60,gap:7,mode:.up)
let sound = Tone.wav(fifth,7)
expect(sound.count == 50760 && String(decoding:sound.prefix(4),as:UTF8.self)=="RIFF","PCM pair with 600 ms onset spacing")
expect(Tone.wav(Round(root:60,gap:2,mode:.together),2).count==24300,"Together has one note duration")
progress.answer(2)
expect(progress.window.isEmpty,"No question")
progress.round = fifth
progress.answer(Int.max)
progress.answer(1)
expect(progress.window.isEmpty,"Ignore locked and invalid answers")
progress.answer(2)
progress.answer(7)
expect(progress.window == [false] && progress.misses["7/2"]==1,"Only first guess counts")
for i in 1...9 {
 progress.round = fifth
 progress.answer(i<3 ? 2:7)
}
expect(progress.level==3 && progress.right==7,"Seven is insufficient")
progress.round = fifth
progress.answer(7)
expect(progress.level==4 && progress.window.isEmpty,"Sliding eight unlocks once")
for _ in 0..<100 {
 progress.round = fifth
 progress.answer(7)
}
expect(progress.level==12 && progress.window.count==10,"Level and window limits")
progress.misses["7/2"]=Int.max
progress.round = fifth
progress.answer(2)
expect(progress.misses["7/2"]==Int.max,"No overflow")
let saved = try? progress.encoded()
let restored = try? Practice.read(saved)
expect(restored?.level==12 && restored?.round?.guess==2 && restored?.window==progress.window,"Resume answered round")
expect((try? Practice.read(nil))?.pairs.isEmpty==true,"Empty storage")
expect((try? Practice.read("bad"))==nil,"Corruption reported")
let old = #"{"level":3,"window":[],"misses":{}}"#
expect((try? Practice.read(old))?.level==3,"Earlier save without a round")
let midnight = Date(timeIntervalSince1970:1709251200)
let light = Beam(mode:.up,gap:7,start:midnight.addingTimeInterval(-0.2))
expect(abs(midnight.addingTimeInterval(0.4).timeIntervalSince(light.start)-0.6)<0.001,"Playback across leap day midnight")
let wrong = Round(root:60,gap:7,mode:.down,guess:2)
expect(Tone.wav(wrong,2) != Tone.wav(wrong,7),"Comparison plays different audio")
expect(Tone.wav(fifth,7)==sound,"Replay repeats the exact samples")
expect(abs(Tone.hz(62)-293.665)<0.001,"D above middle C")
expect(names == ["Landing","Minor second","Major second","Minor third","Major third","Perfect fourth","Tritone","Perfect fifth","Minor sixth","Major sixth","Minor seventh","Major seventh","Octave"],"Chromatic interval names in order from a unison landing")
let spiral = Spiral(w:180,h:290)
expect(abs(spiral.angle(12)-spiral.angle(0)-2*Double.pi)<0.000001,"Octave turns exactly once")
expect(abs(spiral.angle(1)-spiral.angle(0)-Double.pi/6)<0.000001,"30 degrees per step")
expect((0...12).filter{spiral.back(Double($0))} == Array(5...10),"Rear run behind post")
expect((1...12).allSatisfy{spiral.point(Double($0),1).y < spiral.point(Double($0-1),1).y},"All outside edges rise")
let asc = Beam(mode:.up,gap:12)
let desc = Beam(mode:.down,gap:3)
let chord = Beam(mode:.together,gap:3)
expect((0...12).filter{asc.lights($0,at:0.599)} == [0],"Only landing before octave onset")
expect((0...12).filter{asc.lights($0,at:0.6)} == [0,12],"Both gold panes white at second onset")
expect((0...12).filter{desc.lights($0,at:0)} == [3],"Descending lights high note first")
expect((0...12).filter{desc.lights($0,at:1.14)} == [0,3],"Descending holds both through end")
expect((0...12).filter{chord.lights($0,at:0)} == [0,3],"Together lights both immediately")
var promotion = Practice(level:7,window:[true,true,true,true,true,true,true,false,false],round:fifth)
promotion.answer(7)
expect(promotion.unlocked == 1 && promotion.level == 8,"Eight correct unlocks minor second")
let snapshot = try? promotion.encoded()
expect((try? Practice.read(snapshot))?.unlocked == 1,"Unlock stays visible after relaunch")
expect(Practice().unlocked == nil && Practice().level == 3,"Starting count without unlock announcement")
for gap in 1...12 {
    let playing = Beam(mode:.up,gap:gap)
    let visible = (0...12).filter{playing.lights($0,at:0.8)}
    let pane = spiral.face(gap,small:false)
    let base = spiral.face(0,small:false)
    let width = abs(pane[1].x-pane[0].x)
    let height = pane[2].y-pane[1].y
    expect(visible == [0,gap] && width > 27 && height > 15 && pane[2].y < base[1].y,"Full lit face separate from landing at step \(gap)")
}
