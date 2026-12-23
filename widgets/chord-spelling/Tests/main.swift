import Foundation

let examples: [(Chord,[String])] = [
    (Chord(letter:.B,sign:.sharp,quality:.aug),["B♯","D𝄪","F♯𝄪"]),
    (Chord(letter:.D),["D","F♯","A"]),
    (Chord(letter:.C,quality:.minor),["C","E♭","G"]),
    (Chord(letter:.B,quality:.dim),["B","D","F"]),
    (Chord(letter:.G,sign:.sharp,quality:.aug),["G♯","B♯","D𝄪"]),
    (Chord(letter:.G,quality:.dom7),["G","B","D","F"]),
    (Chord(letter:.E,sign:.flat,quality:.maj7),["E♭","G","B♭","D"]),
    (Chord(letter:.F,quality:.min7),["F","A♭","C","E♭"]),
    (Chord(letter:.D,sign:.flat,quality:.half),["D♭","F♭","A♭♭","C♭"]),
    (Chord(letter:.C,sign:.flat,quality:.dim),["C♭","E♭♭","G♭♭"]),
    (Chord(letter:.B,sign:.sharp,quality:.maj7),["B♯","D𝄪","F𝄪","A𝄪"])
]
for (chord,names) in examples {
    expect(chord.tones().map(\.name) == names,"spelling " + chord.name)
}
let dom = Chord(letter:.G,quality:.dom7)
let major = Chord(letter:.C)
expect(dom.tones(3).map(\.name) == ["F","G","B","D"],"third inversion starts with seventh")
expect(major.tones(1).map(\.midi) == [64,67,72],"C major first inversion")
expect(major.tones(Int.max).map(\.midi) == [67,72,76],"huge inversion clamped to second")
expect(major.tones(Int.min) == major.tones(),"negative inversion clamped to root")
expect(Chord.pool.count == 168,"all roots, accidentals and types")
var fits = true
var pitchCorrect = true
for chord in Chord.pool {
    for inversion in chord.quality.intervals.indices {
        let tones = chord.tones(inversion)
        let keys = tones.map(\.midi)
        fits = fits && keys.allSatisfy(PianoRange.contains) && keys.sorted() == keys && tones.allSatisfy { (-2...3).contains($0.alter) && (0...12).contains($0.step) }
        pitchCorrect = pitchCorrect && chord.grade(keys).correct
    }
}
expect(fits,"all 588 voicings fit keyboard, staff and accidental range")
expect(pitchCorrect,"all inversions accepted in quiz")
expect(major.grade([79,60,64]).correct,"any order and octave")
let wrong = major.grade([60,63,67])
expect(wrong.extra == [63] && wrong.missing.first?.role == "Third" && wrong.missing.first?.name == "E","identify minor third in major")
expect(!major.grade([60,64,67,72]).correct,"no doubled pitch")
expect(!major.grade([Int.max,Int.min,60,64,67]).correct,"invalid MIDI input")
expect(dom.grade([]).missing.count == 4,"empty keyboard")
let half = Chord(letter:.D,sign:.flat,quality:.half)
let picked = [73,64,67,70]
expect(KeyMark.resolve(71,tones:half.tones(),picks:picked,graded:true,mini:false) == .missed("C♭"),"missing seventh has a distinct C flat marker")
expect(KeyMark.resolve(70,tones:half.tones(),picks:picked,graded:true,mini:false) == .wrong,"wrong B flat key gets a cross")
expect(KeyMark.resolve(73,tones:half.tones(),picks:picked,graded:true,mini:false) == .note("D♭"),"correct D flat marked in the selected octave")
expect(KeyMark.resolve(61,tones:half.tones(),picks:picked,graded:true,mini:false) == .plain,"no duplicate or false miss in the staff octave")
expect(KeyMark.resolve(67,tones:half.tones(),picks:picked,graded:true,mini:false) == .note("A♭♭"),"correct G key keeps double-flat spelling")
expect(KeyMark.resolve(71,tones:[],picks:picked,graded:false,mini:false) == .plain,"unanswered quiz gives no hint")
var p = Practice()
expect(p.today(Date()) == nil,"empty practice has no sample")
p.current = major
p.start(major)
expect(p.today(Date()) == major && p.tileTones(for:major).isEmpty,"matching quiz hides tile keys but keeps the name")
for key in [60,64,67] { p.toggle(key) }
expect(p.tileTones(for:major).isEmpty,"full selection stays hidden until checked")
p.check()
expect(p.tileTones(for:major) == major.tones(),"checked quiz restores the dots")
p.start(dom)
expect(p.tileTones(for:major) == major.tones(),"unrelated quiz leaves the daily chord visible")
p.toggle(67)
p.toggle(79)
expect(p.selection.isEmpty,"same pitch in another octave toggles off")
for key in [Int.min,67,71,74,78,80] { p.toggle(key) }
expect(p.selection == [67,71,74,78],"quiz respects size and range")
p.check()
p.check()
expect(p.weaknesses?[dom.name] == 1,"answer counted once")
expect(p.today(Date()) == dom,"missed chord wins over current")
p.start(dom)
expect(p.tileTones(for:dom).isEmpty && p.selection.isEmpty,"retry clears picks and hides the answer")
for key in [67,71,74,77] { p.toggle(key) }
p.check()
expect(p.checked == true && p.weaknesses?[dom.name] == 1 && p.today(Date()) == dom,"correct Try again cannot erase a miss")
expect(p.tileTones(for:dom) == dom.tones(),"checking a retry restores tile notes")
p.start(dom)
p.start(dom)
p.toggle(67)
do {
    var retryStore = PracticeStore()
    _ = try retryStore.read(nil)
    let snapshot = try retryStore.save(p)
    var nextSession = PracticeStore()
    var retry = try nextSession.read(snapshot)
    expect(retry.tileTones(for:dom).isEmpty,"reopened retry remains concealed")
    for key in [71,74,77] { retry.toggle(key) }
    retry.check()
    expect(retry.checked == true && retry.weaknesses?[dom.name] == 1,"repeated restart and reload preserve retry scoring")
} catch { expect(false,"retry round trip threw") }
p.start(major)
p.start(dom)
for key in [67,71,74,77] { p.toggle(key) }
p.check()
expect(p.weaknesses?[dom.name] == nil && p.today(Date()) == major,"correct fresh question reduces weakness")
p.weaknesses = [major.name:2,dom.name:2]
var calendar = Calendar(identifier:.gregorian)
if let zone = TimeZone(secondsFromGMT:25200) { calendar.timeZone = zone }
if let date = calendar.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59,second:59)) {
    expect(p.today(date,calendar:calendar) == p.today(date.addingTimeInterval(-3600),calendar:calendar),"stable during leap day")
    expect(p.today(date,calendar:calendar) != p.today(date.addingTimeInterval(1),calendar:calendar),"local midnight month rollover")
} else { expect(false,"create leap day") }
var store = PracticeStore()
expect((try? store.save(p)) == nil,"no write before read")
do {
    let empty = try store.read(nil)
    expect(empty == Practice(),"new install")
    p.inversion = 1
    let saved = try store.save(p)
    var relaunched = PracticeStore()
    let loaded = try relaunched.read(saved)
    expect(loaded == p,"saved study, grade and quiz survive a fresh store")
    let legacy = try store.read(#"{"current":{"letter":"C","sign":0,"quality":"Major"},"inversion":999999}"#)
    expect(legacy.current == major && legacy.position == 2,"unversioned practice restored")
} catch { expect(false,"round trip threw") }
for bad in ["broken",#"{"version":99}"#,#"{"keys":[999]}"#,#"{"inversion":1e100}"#,#"{"other":1}"#] {
    expect((try? store.read(bad)) == nil,"reject bad or incompatible data")
    expect((try? store.save(p)) == nil,"failed read blocks writes")
}
let sweep = Strike(notes:[64,67,72])
expect(sweep.delay(60,miniature:true) == 0.30 && sweep.delay(60,miniature:false) == nil,"tile wraps octave, popup preserves it")
let wav = PianoSound.wave(69)
expect(wav.count == 88244 && String(decoding:wav.prefix(4),as:UTF8.self) == "RIFF","two seconds of mono PCM")
