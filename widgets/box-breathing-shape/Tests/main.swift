for (p,sequence) in [(Pattern.box,[0,1,2,3]),(.long,[0,1,2]),(.calm,[0,2])] {
 var t = 0
 for i in sequence {
  let n = p.beats[i]
  for j in 0..<n {
   let phase = p.phase(Double(t+j)+0.001)
   expect(phase.index == i && phase.count == n-j, "breathing logic")
  }
  let mid = p.phase(Double(t)+Double(n)/2)
  if i%2 == 1 { expect(mid.square == 1 && mid.fullness == (i == 1 ? 1 : 0), "breathing logic") }
  else { expect(abs(mid.fullness-0.5)<0.001 && mid.square == 0, "breathing logic") }
  t += n
 }
 expect(p.phase(Double(t)).index == 0, "breathing logic")
 print(p.title,t)
}
var s = Session(pattern:.calm,minutes:60,tones:true,elapsed:3599)
expect(Session.restore(s.encoded).encoded.count == s.encoded.count, "breathing logic")
let copy = Session.restore(s.encoded)
expect(copy.pattern == .calm && copy.tones && copy.elapsed == 3599 && copy.minutes == 60, "breathing logic")
expect(!s.advance(4) && !s.advance(-1) && s.elapsed == 3599, "breathing logic")
expect(s.advance(0.25) && !s.advance(0.75) && s.elapsed == 0, "breathing logic")
for n in [0,61] { s.minutes = n; expect(Session.restore(s.encoded).minutes == 3, "breathing logic") }
expect(Session.restore("bad").minutes == 3, "breathing logic")
print("Passed")
