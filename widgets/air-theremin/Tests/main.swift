import Foundation
let f = Scale.free
expect(abs(f.hz(1)/f.hz(0)-8)<0.00001,"three octaves")
expect(abs(f.hz(1/3)/f.hz(0)-2)<0.00001,"log spacing")
expect(abs(f.hz(21/36)-440)<0.001,"concert A")
expect(f.pitch(.nan)==0,"invalid input")
expect(f.pitch(1e100)==36,"huge input")
expect(Scale.major.pitch(5/36)==5,"major fourth")
expect(Scale.pent.pitch(5/36)==4,"pentatonic")
expect(Scale.pent.steps.count==16,"guide count")
expect(Move(40,-1,2).t==30,"duration cap")
expect(Move(0,1,1,false).v==0,"release")
var tape = Tape()
expect(tape.moves.isEmpty,"empty")
tape.append(Move(0,0,1))
tape.append(Move(0.001,1,1))
expect(tape.moves.count==1,"sample rate")
tape.append(Move(0.002,0,1,false))
expect(tape.moves.count==2,"preserve quick release")
tape.length = 1
tape.vibrato = 0.42
do {
    let copy = try Tape.read(tape.encode())
    expect(copy.moves.count==2 && copy.vibrato==0.42,"round trip")
    let old = try Tape.read("[{\"t\":2,\"x\":-1,\"v\":9,\"down\":true}]")
    expect(old.length==2 && old.moves.first?.v==1,"legacy")
} catch { expect(false,"decode") }
expect((try? Tape.read("broken")) == nil,"corrupt data")
tape.trim(0)
expect(tape.moves.isEmpty && tape.length==0,"clear")
let midnight = Date(timeIntervalSince1970:1706745600)
expect(Move(midnight.timeIntervalSince(midnight.addingTimeInterval(-5)),0,0).t==5,"month crossing")
var a = Oscillator(), b = Oscillator()
var diff = 0.0
for _ in 0..<4800 {
    diff += Double(abs(a.sample(hz:440,volume:1,depth:0,buzz:false)-b.sample(hz:440,volume:1,depth:1,buzz:true)))
}
expect(diff > 10,"distinct generated tones")
expect(Scale.free.readout(21/36) == "440 Hz","free pitch has no snapped name")
expect(Scale.major.readout(0) == "C3 · 131 Hz","low note")
expect(Scale.major.readout(1/3) == "C4 · 262 Hz","middle C")
expect(Scale.pent.readout(2/3) == "C5 · 523 Hz","third octave guide")
expect(Scale.pent.readout(1) == "C6 · 1047 Hz","upper boundary")
expect(Scale.pent.readout(5/36) == "E3 · 165 Hz","name follows snap")
let initialGain = a.gain
var smooth = initialGain > 0.99
var lastSample: Float = 1
for remaining in (1...576).reversed() {
    let prior = a.gain
    lastSample = a.releaseSample(hz:440,depth:0,buzz:false,remaining:remaining)
    smooth = smooth && a.gain <= prior && prior-a.gain < 0.002
    if remaining == 289 { expect(abs(a.gain-initialGain/2)<0.00001,"halfway through release") }
}
expect(smooth,"no gain step on release")
expect(a.gain == 0 && lastSample == 0,"release ends in silence")
