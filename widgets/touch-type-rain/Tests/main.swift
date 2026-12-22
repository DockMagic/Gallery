import Foundation

expectEqual(Lexicon.letter("Z"), "z", "case folding")
for bad in ["", " ", "ab", "1", "đ", "\n", "🍎"] {
    expect(Lexicon.letter(bad) == nil, "non-letter or multiple characters ignored")
}
for letter in Lexicon.rows.joined().map(String.init) {
    let words = Lexicon.pool([letter])
    expect(words.allSatisfy { $0.contains(letter) }, "single letter focus \(letter)")
    expect(Set(words.map { $0.prefix(1) }).count >= 4, "enough initials for \(letter)")
}
expect(Lexicon.words.allSatisfy { $0.count <= 8 }, "all words fit in a lane")
for rain in Rain.allCases {
    var game = Round(rain:rain, keys:["j","x"])
    expect(game.valid, "valid start")
    expect(game.accuracy == nil, "no accuracy before typing")
    game.advance(600)
    game.advance(-1)
    expectEqual(game.elapsed, 0.0, "sleep and negative deltas ignored")
    for _ in 0..<40 {
        let words = game.lanes.map(\.word)
        expectEqual(Set(words.map { $0.prefix(1) }).count, 3, "unambiguous starts")
        expect(words.allSatisfy { $0.contains("j") || $0.contains("x") }, "focus pool")
        for ch in words[1] { game.type(String(ch)) }
        game.advance(0.25)
    }
    expectEqual(game.caught,40,"catch words without a separator")
    expect(game.lost > 0,"idle lanes reach sill")
    expectEqual(game.accuracy,100,"lost words don't count as typos")
    expect(game.splashes.count <= 6, "retire old splashes")
}
var game = Round(rain:.drizzle, keys:[])
game.lanes = [Falling(word:"rain",birth:-2), Falling(word:"wind",birth:-5), Falling(word:"drop",birth:0)]
game.type("Z")
expectEqual(game.errors["w"],1,"wrong first letter marks most urgent expected key")
game.type("R")
game.type("W")
game.type(" ")
expectEqual(game.target,0,"target stays locked")
expectEqual(game.errors["a"],1,"record expected key instead of actual key")
expectEqual(game.accuracy,33,"accuracy rounding")
for key in ["a","i","n"] { game.type(key) }
expectEqual(game.caught,1,"word removed")
expect(game.target == nil,"focus released")
expectEqual(game.splashes.first?.position,0.2,"splash starts at word position")
game.advance(0.73)
expect(game.splashes.isEmpty,"ripple retires")
game.type("w")
for _ in 0..<5 { game.advance(1) }
expect(game.target == nil && game.lost == 1,"release expired target")
let now = Date(timeIntervalSince1970:1769850000)
var idle = Round(rain:.storm,keys:[])
for _ in 0..<61 { idle.advance(1) }
expect(idle.over && idle.elapsed == 60 && idle.score(now).accuracy == nil, "idle minute")
idle.type(idle.lanes[0].next)
expectEqual(idle.correct,0,"closed scoring")
game.correct = 307
game.errors = ["q":13]
game.elapsed = 60
let result = game.score(now)
expectEqual(result.wpm,61,"standard words rounded")
expectEqual(result.accuracy,96,"accuracy for whole minute")
expect(result.stamp.contains("2026"),"English date includes year")
let first = try Logbook.read(nil)
expect(first.scores.isEmpty && first.keys.isEmpty,"fresh storage")
expect((try? Logbook.read("not json")) == nil,"preserve unreadable history")
var log = Logbook()
log.keys = ["x"]
log.rain = .shower
var saved = Round(rain:log.rain,keys:log.keys)
saved.advance(1.5)
saved.type(saved.lanes[2].next)
log.paused = saved
let restored = try Logbook.read(log.encode())
expectEqual(restored.paused?.target,2,"resume selected lane")
expectEqual(restored.paused?.elapsed,1.5,"only active time persisted")
expectEqual(restored.paused?.lanes[2].index,1,"resume partial word")
var resumed = restored.paused!
for ch in resumed.lanes[2].word.dropFirst() { resumed.type(String(ch)) }
expect(resumed.lanes[2].word.contains("x"),"rebuild focus pool on resume")
log.paused?.target = 9
expect((try? Logbook.read(log.encode())) == nil,"reject invalid lane")
var record = result
record.wpm = 125
log.add(record)
for _ in 0..<370 { log.add(result) }
let final = try Logbook.read(log.encode())
expect(final.paused == nil,"completed round clears checkpoint")
expectEqual(final.best,125,"retain all-time best past rolling history")
expectEqual(final.scores.count,365,"bounded history")
expectEqual(final.scores.last,result,"last result and date survive round-trip")
print("Saved bytes",try log.encode().utf8.count)

let localMidnight = Calendar.current.startOfDay(for: now)
var yesterday = result
yesterday.date = localMidnight.addingTimeInterval(-1)
var today = yesterday
today.date = localMidnight
expect(yesterday.stamp != today.stamp, "local day changes at midnight")
var crossing = Logbook()
crossing.add(yesterday)
crossing.add(today)
let decoded = try Logbook.read(crossing.encode())
expectEqual(decoded.scores, [yesterday,today], "time order preserved across date change")
expectEqual(Lexicon.letter("K"),nil,"ignore non-ASCII even after case folding")
for level in Rain.allCases {
    var r = Round(rain:level,keys:["b"])
    for _ in 0..<1441 { r.advance(1.0/24) }
    expect(r.over && r.elapsed == 60, "60 seconds at play cadence")
    expect(r.lost > 0 && r.caught == 0 && r.correct == 0 && r.misses == 0, "no typing during idle test")
}
