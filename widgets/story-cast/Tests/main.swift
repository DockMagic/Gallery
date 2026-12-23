import Foundation

expect(Library().current == nil, "Starts without a book")
expect(" 007 \n".number == 7, "Chapter spaces and leading zeros")
for bad in ["", "0", "-2", "1.0", "3e8", "+4", "1 2", "🌲", String(repeating:"9",count:600)] {
    expect(bad.number == nil, "Reject invalid or overflowing chapter")
}
expect(String(Int.max).number == Int.max, "Largest supported chapter")
expect(Draft(type:.person,text:" \n ").validation != nil, "Empty person rejected")
expect(Draft(type:.person,text:"N",face:Int.min).validation != nil, "Invalid face rejected")
var lib = Library()
lib.draft = Draft(type:.book,text:"  River Song ")
let first = lib.commit()
expect(lib.current?.title == "River Song", "Trimmed title")
lib.draft = Draft(type:.person,text:"Mara",chapter:"1")
let mara = lib.commit()
lib.draft = Draft(type:.person,text:"Will",chapter:"4",face:1)
let will = lib.commit()
expect(lib.current?.people.count == 1, "No future portrait")
lib.draft = Draft(type:.nickname,owner:mara,text:"Étoile",chapter:"3")
let alias = lib.commit()
lib.draft = Draft(type:.note,owner:mara,text:"Keeper of the lighthouse",chapter:"7")
let note = lib.commit()
expect(lib.current?.person(mara)?.matches("etoile") == false, "No nickname leak")
expect(lib.current?.person(mara)?.facts.isEmpty == true, "Hidden facts")
lib.draft = Draft(type:.chapter,chapter:"3")
lib.commit()
expect(lib.current?.person(mara)?.matches("ETOI") == true, "Accent-insensitive substring at exact chapter")
expect(lib.current?.person(mara)?.facts.count == 1, "Notes remain hidden")
expect(Draft(type:.link,owner:mara,other:mara,text:"Rival").validation != nil, "No self-links")
lib.draft = Draft(type:.link,owner:mara,other:will,text:"Friend",chapter:"2")
expect(lib.commit() == nil, "Unknown endpoint rejected")
lib.draft = Draft(type:.chapter,chapter:"12")
lib.commit()
lib.draft = Draft(type:.link,owner:mara,other:will,text:"Parent of",chapter:"3")
let thread = lib.commit()
expect(lib.current?.links.first?.from == mara, "Parent is directional")
lib.books[0].chapter = 3
expect(lib.current?.links.isEmpty == true, "Endpoint chapter also matters")
lib.books[0].chapter = 5
lib.draft = Draft(type:.link,editing:thread,owner:will,other:mara,text:"Friend",chapter:"6")
lib.commit()
expect(lib.current?.links.isEmpty == true, "Hidden link even when both known")
lib.books[0].chapter = 7
expect(lib.current?.links.count == 1 && lib.current?.links.first?.from == will, "Edit replaces thread")
expect(lib.current?.person(mara)?.facts.count == 2, "Note revealed")
lib.draft = Draft(type:.nickname,editing:alias,owner:mara,text:"Star",chapter:"5")
lib.commit()
expect(lib.current?.person(mara)?.matches("star") == true && lib.current?.person(mara)?.matches("étoile") == false, "Edit nickname")
lib.delete(Draft(type:.note,editing:note,owner:mara))
expect(lib.current?.person(mara)?.facts.count == 1, "Delete note only")
if let id = mara {
    let p = lib.current?.person(id)?.point
    lib.books[0].move(id,to:CGPoint(x:CGFloat.nan,y:0))
    expect(lib.current?.person(id)?.point == p, "Reject non-finite drag")
    lib.books[0].move(id,to:CGPoint(x:-200,y:10000))
    expect(lib.current?.person(id)?.point == CGPoint(x:71,y:387), "Keep dragged portrait inside wall")
    if let other = lib.current?.person(will) {
        lib.books[0].move(id,to:other.point)
        expect(lib.current?.person(id)?.point == other.point && lib.current?.person(will)?.x == 71, "Drop swaps occupied positions")
    }
}
lib.draft = Draft(type:.book,text:"Second")
let second = lib.commit()
expect(lib.current?.people.isEmpty == true && lib.current?.chapter == 1, "Separate book")
lib.selected = first
expect(lib.current?.chapter == 7, "Book remembers reading position")
lib.draft = Draft(type:.note,owner:mara,text:"Unfinished\n"+String(repeating:"a",count:2000),chapter:"8")
do {
    let encoded = try lib.encoded()
    let loaded = try Library.read(encoded)
    expect(loaded == lib, "Save and load everything, including draft, IDs and positions")
    let legacy = try JSONEncoder().encode(lib.books)
    let recovered = try Library.read(legacy)
    expect(recovered.books == lib.books, "Earlier array-only library")
    var corrupt = lib
    corrupt.books.append(lib.books[0])
    let broken = try corrupt.encoded()
    expect((try? Library.read(broken)) == nil, "Duplicate book IDs refused")
    expect((try? Library.read(Data("{".utf8))) == nil, "Corruption never treated as empty")
    // A dated note is ordinary user text. A calendar boundary must never
    // reinterpret a chapter tag or schedule a change to the cast.
    for date in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2026-12-31T23:59:59Z","2027-01-01T00:00:00Z"] {
        var journal = loaded
        journal.draft = Draft(type:.note,owner:mara,text:date,chapter:"8")
        journal.commit()
        var reopened = try Library.read(journal.encoded())
        expect(reopened.current?.person(mara)?.facts.contains(where:{ $0.text == date }) == false, "Date cannot reveal a future note")
        reopened.books[0].chapter = 8
        expect(reopened.current?.person(mara)?.facts.last?.text == date,"Month-end and midnight text preserved")
    }
} catch { expect(false, "Persistence \(error)") }
lib.books[0].chapter = 1
lib.delete(Draft(type:.person,editing:mara))
expect(lib.current?.people.isEmpty == true && lib.books[0].links.isEmpty, "Removing a person removes even hidden links")
lib.delete(Draft(type:.book,editing:first))
expect(lib.current?.id == second, "Removing current book selects remaining book")
lib.delete(Draft(type:.book,editing:second))
expect(lib.current == nil && lib.books.isEmpty, "Return to first run")

var crowded = Volume(title:"Far shore")
for i in 1...40 {
    let pt = crowded.nextPlace()
    crowded.people.append(Person(name:String(i),chapter:1,face:i%6,x:pt.x,y:pt.y))
}
expect(crowded.wallHeight > 2600 && crowded.revealed.people.count == 40, "No cast limit at bottom of map")
crowded.people[39].x = crowded.people[0].x
crowded.people[39].y = crowded.people[0].y
let untangled = crowded.revealed
expect(untangled.people[39].point != untangled.people[0].point, "Overlapping saved positions recover")
expect(TagPlace.arrange(SampleCast.book).count == SampleCast.book.links.count, "All sample threads have room for their tags")
expect(TagPlace.arrange(Volume(title:"Empty")).isEmpty,"Empty wall has no labels")
var edits = Library(books:[SampleCast.book])
if let v = edits.current, let p = v.people.first, let t = v.links.first {
    edits.draft = Draft(type:.person,editing:p.id,text:"Renamed",chapter:"1",face:5)
    edits.commit()
    expect(edits.current?.person(p.id)?.facts == p.facts, "Editing the portrait preserves all facts")
    edits.delete(Draft(type:.link,editing:t.id))
    expect(edits.current?.links.count == v.links.count-1,"Remove a single thread")
    edits.draft = Draft(type:.book,editing:v.id,text:"New title")
    edits.commit()
    expect(edits.current?.title == "New title" && edits.current?.people.count == v.people.count, "Rename without replacing cast")
}

func threadMidpoint(_ yarn:Yarn) -> CGPoint {
    CGPoint(x:(yarn.a.x+2*yarn.control.x+yarn.tip.x)/4,
            y:(yarn.a.y+2*yarn.control.y+yarn.tip.y)/4)
}
var cord = Yarn(a:.zero,b:CGPoint(x:120,y:0),progress:0,sag:18)
expect(cord.tip == .zero && cord.control == .zero, "Thread starts on the first pin")
cord.progress = 0.5
expect(threadMidpoint(cord) == CGPoint(x:30,y:9), "Slack grows as the thread pays out")
cord.progress = 1
expect(threadMidpoint(cord) == CGPoint(x:60,y:18), "Wall droop is 18 points")
cord.sag = -3.6
expect(threadMidpoint(cord).y < -3, "Tension carries the thread above straight")
cord.sag = 0
expect(threadMidpoint(cord) == CGPoint(x:60,y:0), "Taut thread finishes straight")
cord.b = CGPoint(x:0,y:160)
cord.sag = 18
expect(abs(threadMidpoint(cord).x) == 18, "Vertical slack bows visibly")
let tags = TagPlace.arrange(SampleCast.book)
expect(tags.filter { $0.direction != nil }.count == 2, "Only parents in the sample have arrows")
for tag in tags where tag.link.label == "Parent of" {
    expect(abs((tag.direction ?? 0) - Double.pi/2) < 0.001,"Parent arrow points down toward the child")
}
var family = SampleCast.book
if let parent = family.people.first, let child = family.people.last {
    family.links = [ThreadLink(from:child.id,to:parent.id,label:"Mentor of",chapter:1)]
    let heading = TagPlace.arrange(family).first?.direction ?? 0
    expect(cos(heading) < 0 && sin(heading) < 0,"Custom arrow follows the target up and left")
    family.move(parent.id,to:child.point)
    let moved = TagPlace.arrange(family).first?.direction ?? 0
    expect(cos(moved) > 0 && sin(moved) > 0,"Arrow follows a portrait after a swap")
}
