import Foundation
var p = Project(name:"One")
let start = Date(timeIntervalSince1970:1709251190)
p.start(start)
expect(!p.running && !p.ready,"empty blocked")
p.add("  ","Before",true)
p.add("Test","Bad",true)
p.add(String(repeating:"x",count:241),"After",true)
expect(p.steps.isEmpty,"invalid input")
p.add(" Test ","Before",true)
p.add("test","Before",true)
p.add("Polish","After",false)
expectEqual(p.steps.count,2)
p.start(start)
p.add("Extra","After",false)
expectEqual(p.steps.count,2)
expectEqual(p.left,1)
p.version = "1"
p.finish(start)
expect(p.history.isEmpty,"required guard")
if !p.steps.isEmpty { p.steps[0].tick = true }
expect(p.ready,"optional does not block")
p.version = " "
p.finish(start)
expect(p.running,"blank version")
p.version = "2"
p.note = "Released"
let b = Book(projects:[p])
do {
    let restored = try Book.read(b.encode())
    expect(restored.current?.ready == true,"resume")
    expectEqual(restored.current?.note ?? "","Released")
    let old = try Book.read(String(decoding:JSONEncoder().encode([p]),as:UTF8.self))
    expectEqual(old.current?.version ?? "","2")
} catch { expect(false,"round trip") }
expect((try? Book.read("{")) == nil,"corruption")
expect((try? Book.read(nil))?.projects.isEmpty == true,"first run")
p.finish(start.addingTimeInterval(20))
expectEqual(p.history.first?.seconds ?? -1,20)
expectEqual(p.history.first?.skipped ?? [],["After · Polish"])
expectEqual(p.most ?? "","After · Polish  (1×)")
expect(!p.running && p.left == 1,"reset")
if var r = p.history.first {
    r.seconds = Double.greatestFiniteMagnitude
    expectEqual(r.duration,"10,000+ days")
    r.seconds = .nan
    expectEqual(r.duration,"Unknown")
}
for i in 0...105 { p.add(String(i),"During",true) }
expectEqual(p.steps.count,99)
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let friday = start.addingTimeInterval(10)
expectEqual(cal.component(.day,from:friday),1)
expect(!Project.warn(friday.addingTimeInterval(43199),cal),"morning")
expect(Project.warn(friday.addingTimeInterval(43200),cal),"noon")
expect(!Project.warn(friday.addingTimeInterval(64800),cal),"evening")
expect(!Project.warn(friday.addingTimeInterval(129600),cal),"Saturday")
var full = Book()
full.name = String(repeating:"x",count:480000)
expect((try? full.encode()) == nil,"storage limit")
var ordered = Project(name:"Ordered")
ordered.add("Deploy","During",true)
ordered.add("Check","Before",true)
ordered.add("Review","Before",false)
ordered.start(start)
if let first = ordered.ordered.first, let last = ordered.ordered.last {
    ordered.toggle(last.id)
    expectEqual(ordered.left,2)
    ordered.toggle(first.id)
    expectEqual(ordered.left,1)
    ordered.toggle(last.id)
    expect(ordered.ready,"optional may be passed")
    ordered.toggle(first.id)
    expect(!ordered.ready,"undo restores hold")
} else { expect(false,"phase order") }
var card = Project(name:"Alpha")
card.add("Check","Before",false)
card.add("Ship","During",true)
card.add("Read","Before",false)
if let id = card.steps.first?.id {
    card.move(id,true)
    expectEqual(card.ordered.first?.title ?? "","Check")
    card.move(id,false)
    expectEqual(card.ordered.map(\.title),["Read","Check","Ship"])
    card.start(start)
    card.move(id,true)
    expectEqual(card.ordered.first?.title ?? "","Read")
    if let ship = card.ordered.last { card.toggle(ship.id) }
    card.version = "1"
    card.finish(start)
    var book = Book(projects:[card,Project(name:"Beta")],selected:card.id)
    book.edit(card.id) { $0.renameDraft = " beta " }
    expect(!book.rename(card.id),"duplicate project")
    book.edit(card.id) { $0.renameDraft = " Gamma " }
    expect(book.rename(card.id),"rename project")
    expectEqual(book.current?.name ?? "","Gamma")
    book.edit(card.id) { $0.renameStep = id; $0.renameDraft = "Read" }
    expect(!book.rename(card.id),"duplicate step")
    book.edit(card.id) { $0.renameDraft = "Verify" }
    expect(book.rename(card.id),"rename step")
    expectEqual(book.current?.ranking.last?.key ?? "","Before · Verify")
    expectEqual(book.current?.history.first?.skipped.last ?? "","Before · Check")
    book.deleteProject(card.id)
    expectEqual(book.current?.name ?? "","Beta")
    if let last = book.current { book.deleteProject(last.id) }
    expect(book.current == nil,"delete final project")
}
expectEqual(Ledger(sample:"History").book.current?.ranking.map(\.value) ?? [],[3,2,1])
