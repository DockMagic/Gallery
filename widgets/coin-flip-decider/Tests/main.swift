var l = try Ledger.read(nil)
expect(l.name(false) == "Yes" && l.name(true) == "No", "Check l.name(false) == 'Yes' && l.name(true) == 'No'")
l.undo()
l.first = "   "
expect(l.name(false) == "Yes", "Check l.name(false) == 'Yes'")
l.first = Ledger.clean("Market\nStreet Deli!")
expect(l.first == "Market Street Deli", "Check l.first == 'Market Street Deli'")
l.flip(false)
l.first = "Cafe"
expect(l.recent.first?.word == "Market Street Deli", "Check l.recent.first?.word == 'Market Street Deli'")
for i in 0..<100 { l.flip(i%3 == 0) }
expect(l.heads == 67 && l.tails == 34, "Check l.heads == 67 && l.tails == 34")
let prior = l.recent.prefix(10).map{$0.word}
l.flip(true)
var r = try Ledger.read(l.encoded())
r.undo()
r.undo()
expect(r.heads == 67 && r.tails == 34 && r.recent.map{$0.word} == prior, "Check r.heads == 67 && r.tails == 34 && r.recent.map{$0.word} == prior")
expect((try? Ledger.read("broken")) == nil, "Check (try? Ledger.read('broken')) == nil")
r.heads = -1
expect((try? Ledger.read(r.encoded())) == nil, "Check (try? Ledger.read(r.encoded())) == nil")
for start in [false,true] { for end in [false,true] {
let a = ((start ? 1.0 : 0) + (start == end ? 6.0 : 7.0))*Double.pi
expect((cos(a) < 0) == end, "Check (cos(a) < 0) == end")
}}
expectEqual(Ledger.clean(String(repeating:"a",count:50)).count,18)
