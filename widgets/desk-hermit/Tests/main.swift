import Foundation
let utc = TimeZone(secondsFromGMT:0)!
let pacific = TimeZone(identifier:"America/Los_Angeles")!
let iso = ISO8601DateFormatter()
for stamp in ["2024-02-29T23:59:59Z","2026-12-31T23:59:59Z","2026-03-08T23:59:59Z"] {
    let d = iso.date(from:stamp)!
    expect(Keepsakes.tide(d,zone:utc) != Keepsakes.tide(d+1,zone:utc),"local midnight")
    expectEqual(Keepsakes.tide(d,zone:pacific), Keepsakes.tide(d+1,zone:pacific))
}
let d = iso.date(from:"2026-03-08T08:00:00Z")!
expectEqual(Keepsakes.tide(d,zone:pacific),Keepsakes.tide(d+22*3600,zone:pacific))
expect(Keepsakes.tide(d,zone:pacific) != Keepsakes.tide(d+23*3600,zone:pacific),"DST")
let cycle = (0..<12).map {Keepsakes.tide(d+Double($0*86400),zone:utc)}
expectEqual(Set(cycle),Set(1...12))
expectEqual(dyes.count,names.count)
var k = try Keepsakes.read(nil)
expectEqual(k, Keepsakes())
k.wear(-1)
k.wear(13)
k.wear(3)
k.wear(3)
k.decor = [0,2]
expectEqual(k.shells,[0,3])
expectEqual(k.worn,3)
let roundTrip = try Keepsakes.read(k.saved())
expectEqual(roundTrip,k)
for bad in ["", "null", "{", #"{"worn":3,"shells":[0],"decor":[]}"#, #"{"worn":0,"shells":[0,0],"decor":[]}"#, #"{"worn":0,"shells":[0,55],"decor":[]}"#, #"{"worn":0,"shells":[0],"decor":[4]}"#] {
    expect((try? Keepsakes.read(bad)) == nil,"reject corrupt saves")
}
expectEqual(Mood.poke(gap:0),Mood.hide)
expectEqual(Mood.poke(gap:0.54),Mood.hide)
expectEqual(Mood.poke(gap:0.55),Mood.rush)
expectEqual(Mood.poke(gap:-1),Mood.rush)
