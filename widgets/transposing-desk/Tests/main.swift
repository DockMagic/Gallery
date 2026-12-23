import Foundation
var checks = 0
func check(_ ok:Bool, _ message:String) {
    checks += 1
    if !ok {print("FAILED", message)}
    expect(ok,message)
}
for (part,expected) in zip(Part.allCases,["D4","D4","A4","G4","D5","A5","C4"]) {
    let d = Desk(line:"C4",part:part)
    check(d.render().output == expected,part.rawValue)
    check(Desk(line:expected,part:part,reverse:true,fifths:d.destination).render().output == "C4","reverse")
}
check(Desk(line:"B3 Bb4 F#4").render().output == "C♯4 C5 G♯4","octave")
check(Desk(line:"Cmaj7/E | Dm7 G7",chords:true).render().output == "Dmaj7/F♯ | Em7 A7","chords")
check(Desk(line:"C# E# B#",fifths:7).render().output == "E♭ G D","enharmonic")
check(Desk(line:"C",reverse:true).render().output == "B♭","flat")
check(Desk(line:"C-1",part:.bari,reverse:true).render().output == "E♭-3","negative")
check(Desk().signature == "2 sharps","signature")
check(Desk(minor:true).key(2) == "B minor","minor")
check(Desk().render().tones.isEmpty,"empty")
for bad in ["H","C999999999999999999999","D#x","A10","C///","F"+String(repeating:"9",count:10000)] {
    check(!Desk(line:bad).render().error.isEmpty,"invalid")
}
check(!Desk(line:"C/G/",chords:true).render().error.isEmpty,"bass")
let draft = Desk(line:"Gm7/B♭",part:.horn,reverse:true,chords:true,minor:true,fifths:-4)
check(Desk.restore(draft.saved() ?? "") == draft,"round trip")
check(Desk.restore(#"{"line":"B","fifths":99}"#)?.fifths == 7,"legacy")
check(Desk.restore("invalid") == nil,"broken")
for day in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z"] {
    check(Desk.restore(#"{"line":"C","date":"\#(day)"}"#)?.render().output == "D","legacy date ignored")
}
check(Desk(line:String(repeating:"C ",count:1000)).render().tones.count == 1000,"long part")
for (name,step,y) in [("C4",0,80),("D4",1,75),("E4",2,70),("G4",4,60),("B4",6,50),("F5",10,30),("A5",12,20)] {
    let note = Desk(line:name,part:.flute).render().tones.first
    check(note?.step == step && Treble.y(Double(note?.step ?? 99),middle:50,gap:10) == Double(y),name+" treble position")
}
check(Treble.ledgers(1).isEmpty && Treble.ledgers(11).isEmpty,"outside spaces")
check(Treble.ledgers(0) == [0] && Treble.ledgers(12) == [12],"first ledgers")
check(Treble.ledgers(-5) == [0,-2,-4] && Treble.ledgers(16) == [12,14,16],"multiple ledgers")
check(Treble.signature(2) == [10,7] && Treble.signature(-2) == [6,9],"key placement")
let passage = Desk(line:"F#4 F4 F4 F#4 F4 F5 | F4 ||",part:.flute,fifths:1).render().tones
check(passage.map{$0.mark} == ["","♮","","♯","♮","♮","♮"],"natural, restoration, octave and measure")
check(passage.last?.barsBefore == 1 && passage.last?.barsAfter == 2,"barlines")
check(Desk(line:"Bb B B Bb",part:.flute,fifths:-1).render().tones.map{$0.mark} == ["","♮","","♭"],"flat key")
let rising = Desk(line:"C4",part:.bari).render().tones.first
check(rising?.position(0) == 0 && rising?.position(0.5) == 6 && rising?.position(1) == 12,"baritone ascent")
let falling = Desk(line:"D5",part:.tenor,reverse:true).render().tones.first
check(falling?.position(0) == 8 && falling?.position(1) == 0,"tenor descent")
print(checks,"checks passed")
