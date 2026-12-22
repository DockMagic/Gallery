let midnight = Date(timeIntervalSince1970: 1709251200)
expect(Journal.date(midnight,zone:TimeZone(secondsFromGMT:0)!) == 20240301, "game rule")
expect(Journal.date(midnight,zone:TimeZone(secondsFromGMT:-3600)!) == 20240229, "game rule")
var j = Journal(20261231)
j.daily.letters = "PAINTER".map(String.init)
expect(j.daily.type("p"), "game rule")
expect(!j.daily.type("P") && !j.daily.type("pa") && !j.daily.type("9") && !j.daily.type("z"), "game rule")
expect(j.submit() == nil && j.daily.score == 0, "game rule")
for l in "air" { expect(j.daily.type(String(l)), "game rule") }
expect(j.submit() == [] && j.daily.score == 16 && j.daily.cool == [0,1,2,6], "game rule")
for l in "paint" { expect(j.daily.type(String(l)), "game rule") }
expect(j.submit() == [0,1,2] && j.daily.score == 41 && j.daily.cool == [3,4,6], "game rule")
j.free = true
j.rack.draft = [1,4]
let raw = try! JSONEncoder().encode(j)
var copy = try! JSONDecoder().decode(Journal.self,from:raw)
expect(copy.free && copy.rack.word == j.rack.word && copy.daily.cool == j.daily.cool && copy.daily.score == 41, "game rule")
copy.rollover(20270101)
expect(copy.daily.score == 0 && copy.daily.letters == Rack(20270101).letters && copy.rack.word == j.rack.word && copy.best == ["PAINT","PAIR"], "game rule")
for n in 1...Rack.sets.count {
 var r = Rack(n)
 for _ in 0..<15 {
 let w = Rack.playable.reversed().first { Set($0.map(String.init)).isSubset(of:r.letters) }!
 for l in w { expect(r.type(String(l)), "game rule") }
 let old = r.score
 expect(r.fire() != nil && r.score == old + w.count*w.count && Set(r.letters).count == 7, "game rule")
 }
}
print("Passed", Rack.sets.count, Rack.words.count)
var invalid = Rack(1)
invalid.letters = "PAINTER".map(String.init)
invalid.draft = [0,2,1]
expect(invalid.fire() == nil && invalid.word == "PIA" && invalid.cool.isEmpty, "Unknown word leaves draft and heat alone")
expect((try? JSONDecoder().decode(Journal.self,from:Data("bad".utf8))) == nil, "Reject unreadable save")
