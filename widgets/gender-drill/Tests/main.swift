import Foundation
expect(stock.count == 80 && Set(stock.map(\.word)).count == 80,"80 distinct starter nouns")
for (i,w) in ["Zeitung","Freiheit","Möglichkeit","Freundschaft","Station","Brötchen","Büchlein","Montag","Mai","Winter","Kuchen"].enumerated() {
    let n = stock.first{$0.word == w}
    expect(n?.clue == i && n?.gender == (i < 5 ? 1:i < 7 ? 2:0),w + " article and clue")
}
expect(stock.first{$0.word == "Apfel"}?.plural == "Äpfel","irregular plural")
expect(Noun(word:"   ",plural:"Hunde").clean() == nil,"empty word rejected")
expect(Noun(word:"Hund",plural:"123").clean() == nil,"numeric plural rejected")
expect(Noun(word:"Hund",plural:"Hunde",gender:Int.max).clean() == nil,"unsafe article rejected")
expect(Noun(word:String(repeating:"x",count:257),plural:"X").clean() == nil,"storage bound")
expect(Noun(word:"Kraftfahrzeugversicherung",plural:"Kraftfahrzeugversicherungen",gender:1).clean() != nil,"long noun accepted")
var score = Score(hits:Int.max,tries:Int.max)
score.mark(true)
expect(score.tries == score.hits && score.tries > 0,"counter avoids overflow")
do {
    var d = try Deck.read(nil)
    expect(d.custom.isEmpty && d.scores.isEmpty && d.queue.count == 80,"first run")
    d.draft = Noun(word:"apfel",plural:"Äpfel")
    expect(!d.saveDraft(),"case insensitive duplicate")
    d.draft = Noun(word:"  Frosch ",plural:"Frösche")
    expect(d.saveDraft(),"insert")
    expect(d.current?.word == "Frosch","trim and practice new word")
    let feb = Date(timeIntervalSince1970:1709251199)
    d.answer(1,at:feb)
    expect(d.queue.firstIndex(of:"frosch") == 2,"miss repeats after two")
    var restored = try Deck.read(d.encoded())
    expect(restored.last == feb && restored.queue == d.queue,"leap day and queue survive restart")
    restored.answer(restored.current?.gender ?? -1,at:feb.addingTimeInterval(1))
    expect(restored.queue.last == d.queue.first,"correct goes to back across midnight March 1")
    restored.draft = restored.custom.first
    restored.draft?.word = "Fisch"
    restored.draft?.plural = "Fische"
    expect(restored.saveDraft() && restored.custom.count == 1 && !restored.queue.contains("frosch"),"edit replaces")
    if let n = restored.current {restored.remove(n)}
    expect(restored.custom.isEmpty && restored.queue.count == 80,"remove clears queue")
    let legacy = try Deck.read("[]")
    expect(legacy.queue.count == 80,"old empty collection")
} catch {expect(false,"round trip")}
expect((try? Deck.read("broken")) == nil,"corrupt storage rejected")
var practice = Deck()
expect(practice.weakest == nil,"untried groups have no weakest")
practice.scores = ["-ung":Score(hits:4,tries:5),"No clue":Score(hits:3,tries:10),"Days":Score(hits:1,tries:2)]
expect(practice.weakest == "No clue","lowest accuracy first even for mixed nouns")
expect(practice.ranked.prefix(3).map{clues[$0]} == ["No clue","Days","-ung"],"rank by fraction then place untried last")
practice.queue = ["zeitung","apfel","haus"]
let midnight = Calendar.current.startOfDay(for:Date())
practice.answer(0,at:midnight.addingTimeInterval(-1))
expect(practice.today(midnight).tries == 0,"daily reset at local midnight")
practice.answer(0,at:midnight)
practice.answer(1,at:midnight)
expect(practice.today(midnight).tries == 2 && practice.today(midnight).hits == 1,"today right and wrong")
expect(practice.waiting?.count == 2,"misses carry over")
let backup = try? Deck.read(practice.encoded())
expect(backup?.waiting == practice.waiting && backup?.daily?.tries == 2,"review and daily totals saved")
practice.answer(1,at:midnight)
expect(practice.waiting == ["haus"],"correct review clears waiting noun")
for (word,ending) in [("Gesellschaft","schaft"),("Möglichkeit","keit"),("Information","tion")] {
    let tag = Tag.shortName(word){$0.count <= 8}
    expect(tag.hasSuffix(ending) && tag.first == word.first,"middle abbreviation preserves "+ending)
}
let impact = Flight(0.42,target:0,hit:false,small:false)
expect(impact.height < impact.width*0.5 && abs(impact.tilt)>15,"rim contact compresses and tips")
let arc = Flight(0.63,target:1,hit:false,small:true)
expect(arc.x > 0.3 && arc.y < 0,"center miss arcs sideways")
let hop = Flight(0.90,target:1,hit:false,small:false)
let hop2 = Flight(1.03,target:1,hit:false,small:false)
expect(hop.y < hop2.y && hop2.y < 0,"two diminishing rebounds")
let drop = Flight(0.51,target:2,hit:true,small:true)
expect(drop.y > 1.3 && drop.give > 0.1,"tag drops and crate compresses")
expect(Flight(0.75,target:2,hit:true,small:true).give == 0,"crate returns to shape")
let firstTileHop = Flight(0.90,target:2,hit:false,small:true)
let secondTileHop = Flight(1.03,target:2,hit:false,small:true)
expect(firstTileHop.y > secondTileHop.y && secondTileHop.y > 0.1,"tile rebounds inward away from upper edge")
expect(Flight(1.08,target:2,hit:false,small:true).y == 0,"tile settles on hook")
