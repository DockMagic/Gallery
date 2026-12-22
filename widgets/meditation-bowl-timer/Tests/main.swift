var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
let day = cal.date(from:DateComponents(year:2026,month:3,day:7,hour:12))!
var p = Practice(minutes:3,interval:1)
p.start(day)
var bells = [Int]()
for i in 1...180 {
 let cue = p.advance(day.addingTimeInterval(Double(i)),calendar:cal)
 if cue == .bell { bells.append(i) }
 if i==180 { expect(cue == .finish, "Practice case 1") }
}
expect(bells == [60,120] && p.total==3 && p.streak==1 && !p.active, "Practice case 2")
for delta in [0,1,3] {
 let end = cal.date(byAdding:.day,value:delta,to:day)!.addingTimeInterval(3600)
 p.elapsed = 179
 p.start(end.addingTimeInterval(-1))
 let cue = p.advance(end,calendar:cal)
 expect(cue == .finish && p.streak == (delta==1 ? 2 : 1), "Practice case 3")
}
expect(p.total==12 && p.days(day.addingTimeInterval(6*86400),cal)==0, "Practice case 4")
p.start(day)
_ = p.advance(day.addingTimeInterval(2.4))
expect(p.clock=="02:58", "Practice case 5")
let raw = String(decoding:try! JSONEncoder().encode(p),as:UTF8.self)
let restored = try! Practice.read(raw)
expect(!restored.running && restored.elapsed==p.elapsed && restored.total==12 && restored.interval==1 && restored.last==p.last, "Practice case 6")
expect((try? Practice.read("broken")) == nil, "Practice case 7")
expect((try! Practice.read(nil)).clock=="10:00", "Practice case 8")
let gap = p.advance(day.addingTimeInterval(100))
expect(gap == .gap && !p.running && p.elapsed==restored.elapsed, "Practice case 9")
p.reset()
p.interval=0
p.start(day)
for i in 1...179 { let cue = p.advance(day.addingTimeInterval(Double(i))); expect(cue == .quiet, "Practice case 10") }
let wave = bowlWave()
expect(wave.count==396944 && wave.prefix(4)==Data("RIFF".utf8), "Practice case 11")
print("Passed interval, finish, same day, DST, missed day, totals, clock, storage, gap, silent intervals and WAV checks", bells, wave.count)
var invalid = Practice(minutes:60,interval:60)
expect((try? Practice.read(String(decoding:try! JSONEncoder().encode(invalid),as:UTF8.self))) == nil,"invalid interval")
invalid.interval = 59
expectEqual(invalid.clock,"60:00")
invalid.start(day)
_ = invalid.advance(day.addingTimeInterval(1))
invalid.end = nil
invalid.start(day.addingTimeInterval(500))
expectEqual(invalid.advance(day.addingTimeInterval(501)),.quiet)
expectEqual(invalid.clock,"59:58")
