import Foundation
let a = Card(term:"ETA",words:"Estimated time of arrival",note:"When it gets here",team:"Dispatch",misses:4)
let b = Card(term:"ETA",words:"Estimated time available",note:"Time left",team:"Planning",misses:2)
let u = Card(term:"WIP",team:"Studio")
var file = Catalog(cards:[a,b,u],draft:u)
expect(Catalog().today(Date()) == nil,"empty drawer")
expect(file.waiting == 1,"only incomplete card counted")
expect(file.groups(" eta ",later:false,first:nil).map { $0.first?.group } == ["Dispatch","Planning"],"duplicate meanings by team")
expect(file.groups("HERE",later:false,first:nil).first == [a],"plain text match")
expect(file.groups("stud",later:true,first:nil).first == [u],"team match in pile")
expect(file.groups("ETA",later:true,first:nil).isEmpty,"known entries excluded")
expect(Card(term:" \n ").filed(true) == nil,"reject blank")
expect(u.filed(false) == nil,"require complete meaning")
expect(Card(term:"  X\n Y ").filed(true)?.term == "X Y","normalize whitespace")
expect(a.filed(true)?.unknown == true,"move back to pile")
expect(file.quiz == [a,b],"exclude unresolved from quiz")
expect(file.encoded().flatMap(Catalog.read) == file,"round trip including draft")
expect(Catalog.read("{") == nil,"broken payload")
expect(Catalog.read(#"{"cards":[],"version":99}"#) == nil,"future format protected")
let old = #"[{"id":"12345678-1234-1234-1234-123456789012","term":"ABC","words":"A B C","team":"Lab","note":"Alphabet"}]"#
expect(Catalog.read(old)?.known.first?.score == 0,"legacy card with no scores")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
expect(file.today(Date(timeIntervalSince1970:0),cal) == a,"January 1 1970 UTC")
expect(file.today(Date(timeIntervalSince1970:2678399),cal) == a,"January 31 23:59:59 UTC is day 30")
expect(file.today(Date(timeIntervalSince1970:2678400),cal) == b,"February 1 at midnight is day 31")
var change = u
change.words = "Work in progress"
change.note = "Still being made"
file.put(change)
expect(file.cards.count == 3 && file.waiting == 0,"resolve in place")
change.misses = Int.max
change.miss()
expect(change.score == Int.max,"saturate misses")
for n in [8,7,6,1] { file.put(Card(term:"T",words:"Test",misses:n)) }
expect(file.quiz.map(\.score) == [8,7,6,4,2],"five highest miss counts")
expect(Catalog(draft:Card(term:String(repeating:"x",count:510000))).encoded() == nil,"storage limit")
let lookup = Catalog(cards:[a,b,u])
expect(lookup.groups("e",later:false,first:a).first?.first?.id == a.id,"prefix beats a match in the explanation")
expect(lookup.groups("et",later:false,first:a).first?.first?.id == a.id,"typing another letter keeps the same top card")
expect(lookup.groups("eta",later:false,first:a).first?.first?.id == a.id,"exact match keeps the same top card")
expect(lookup.groups("plan",later:false,first:a).first?.first?.id == b.id,"changing the matching team changes the top card")
expect(lookup.groups("",later:false,first:b).first?.first?.id == b.id,"newly filed meaning comes first across teams")
expect(lookup.groups("",later:true,first:u).first?.first?.id == u.id,"new unresolved card leads Find out")
