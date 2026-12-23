import Foundation

var b = Book()
expect(b.featured == nil,"empty book")
b.draft = Phrase(text:"   ",meaning:"A",situation:"Shop",language:"French")
b.commit()
expect(b.phrases.isEmpty && b.draft != nil,"reject whitespace and preserve draft")
let p = Phrase(text:"  Café  ",meaning:"Coffee",situation:"Bakery",language:"French")
let midnight = Date(timeIntervalSince1970: 1709251200)
b.draft = p
b.commit(at:midnight.addingTimeInterval(-1))
expect(b.featured?.text == "Café","trim text")
expect(b.pin == p.id,"first automatically pinned")
expect(p.matches("cafe", "BAKERY"),"fold accents and case")
expect(!p.matches("Coffee","Shop"),"filter before search")
expect(p.matches("french",nil),"search language")
expect(p.voiceIndex(["en-US","fr-FR"]) == 1,"English language name")
expect(p.voiceIndex(["de-DE"]) == nil,"unavailable language")
expect(Phrase(language:"en_GB").voiceIndex(["en-US","en-GB"]) == 1,"prefer region")
expect(Phrase(language:"").voiceIndex([]) == nil,"no installed voices")
let q = Phrase(text:"Deux",meaning:"Two",situation:"bakery",language:"fr")
b.draft = q
b.commit(at:midnight)
expect(b.tabs.count == 1,"same tab across case")
expect(b.featured?.id == p.id,"pin survives insertion")
b.draft = Phrase(text:String(repeating:"9",count:3000))
do {
    let copy = try Book.read(b.encoded())
    expect(copy.phrases == b.phrases,"leap day through March midnight")
    expect(copy.pin == p.id && copy.draft == b.draft,"draft and pin survive restart")
    let old = try Book.read(String(decoding:JSONEncoder().encode(b.phrases),as:UTF8.self))
    expect(old.featured?.id == q.id,"legacy array")
} catch { expect(false,"round trip") }
expect((try? Book.read("broken")) == nil,"reject damaged book")
expect((try? Book.read(#"{"version":77,"phrases":[]}"#)) == nil,"reject future format")
b.draft = Phrase(text:String(repeating:"x",count:500001))
expect((try? b.encoded()) == nil,"storage limit")
b.draft = p
b.draft?.text = "Merci"
b.commit()
expect(b.phrases.count == 2 && b.featured?.text == "Merci","edit in place")
b.remove(p)
expect(b.featured == b.phrases.first && b.pin == q.id,"replace deleted pin")
b.remove(q)
expect(b.pin == nil && b.tabs.isEmpty,"remove last phrase")
expect(snippet("Good morning everyone",width:44,size:11) == "Good…","whole word on narrow tile")
expect(lines("One loaf please",width:51,minimum:16,stack:true) == "One\nloaf…","use both lines")
expect(Phrase(language:"-").voiceIndex(["en-US"]) == nil,"invalid language tag")
expect(Phrase(language:"fr-CA").voiceIndex(["fr-FR"]) == 0,"fallback within language")

var rotating = Book.example
rotating.selectTab("BAKERY")
expect(rotating.pinnedTab == "Bakery" && rotating.cycle.count == 2,"pin a folded situation")
let first = rotating.pin
rotating.advance()
expect(rotating.pin != first && rotating.featured?.situation == "Bakery","stay within tab")
let second = rotating.pin
do {
    let saved = try Book.read(rotating.encoded())
    expect(saved.pinnedTab == "Bakery" && saved.pin == second,"restore cycle position")
} catch { expect(false,"read pinned situation") }
rotating.advance()
expect(rotating.pin == first,"wrap cycle")
rotating.advance(back:true)
expect(rotating.pin == second,"previous wraps")
if let shown = rotating.featured {
    rotating.draft = shown
    rotating.draft?.situation = "Shop"
    rotating.commit()
    expect(rotating.pin == first,"moved phrase leaves pinned situation")
}
if let shown = rotating.featured { rotating.remove(shown) }
expect(rotating.pinnedTab == nil && rotating.pin != first,"removing last entry clears group")
rotating.selectTab("Shop")
if let fixed = rotating.phrases.last {
    rotating.selectPhrase(fixed)
    rotating.advance()
    expect(rotating.pinnedTab == nil && rotating.pin == fixed.id,"individual pin stops cycle")
}
let example = Book.longExample
expect(example.tabs.map { example.tabIndex($0) } == [0,1,2,3],"tab colours follow order")
expect(example.tabIndex("bakery") == example.tabIndex("BAKERY"),"folded names share colour")
for width in [23.0,37,86,125] {
    let long = lines("Could you say that more slowly, please? I missed the last few words.",width:width,minimum:11,stack:width>100)
    expect(long.hasSuffix("…"),"mark every shortened phrase")
}
expect(lines("Hello",width:50,minimum:11,stack:false) == "Hello","no ellipsis if complete")
expect(lines(String(repeating:"界",count:200),width:60,minimum:12,stack:true).hasSuffix("…"),"long unspaced phrase")
