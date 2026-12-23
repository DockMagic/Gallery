import Foundation
import SwiftUI

let utc = TimeZone(secondsFromGMT:0)!
let west = TimeZone(identifier:"America/Los_Angeles")!
let east = TimeZone(identifier:"Asia/Ho_Chi_Minh")!
func instant(_ iso: String) -> Date { ISO8601DateFormatter().date(from:iso)! }
let jan = instant("2027-01-01T03:00:00Z")
let sun = instant("2027-01-03T23:59:59Z")
let mon = sun.addingTimeInterval(1)
let w = Dates(jan,zone:utc)
expectEqual(w.key,"2026-12-28")
expectEqual(w.title,"Dec 28 – Jan 3, 2027")
expectEqual(w.today,4)
expectEqual(Dates(sun,zone:utc).today,6)
expectEqual(Dates(mon,zone:utc).today,0)
expectEqual(Dates(mon,offset:-1,zone:utc).key,w.key)
expectEqual(Dates(sun,zone:east).key,"2027-1-4")
expectEqual(Dates(mon,zone:west).key,w.key)
expect(Dates(mon,offset:1).today == nil,"No today in a future week")
let leap = Dates(instant("2024-02-29T10:00:00Z"),zone:utc)
expectEqual(leap.number(3),29)
expectEqual(leap.number(4),1)
for date in ["2026-03-08T11:00:00Z","2026-11-01T11:00:00Z"] {
    let day = instant(date)
    let local = Dates(day,zone:west)
    expectEqual(local.today,6)
    expectEqual(local.calendar.component(.hour,from:Dates(day,offset:1,zone:west).days[0]),0)
    expectEqual(Dates(day,offset:1,zone:west).key,Dates(day.addingTimeInterval(86400),zone:west).key)
}

var p = Planner()
expect(p.dinner(jan,zone:utc) == nil,"First run")
expectEqual(p.listText(w.key),"")
let a = Dish(name:"  Rice   bowl ", ingredients:" Rice, eggs, EGGS, ,\r\nOlive  oil\n   Rice  ",drawing:.egg)
let b = Dish(name:"Soup",ingredients:"eggs\nBeans\nolive Oil",drawing:.greens)
p.draft = Dish(name:"  ",ingredients:"A")
p.commit()
expect(p.dishes.isEmpty,"Empty name")
p.draft = Dish(name:"A",ingredients:" ,  \n , ")
p.commit()
expect(p.dishes.isEmpty,"Empty items")
p.draft = a
p.commit()
expectEqual(p.dishes.first?.name,"Rice bowl")
expectEqual(p.dishes.first?.items,["Rice","eggs","Olive oil"])
p.draft = b
p.commit()
let key = w.key
p.place(a.id,in:key,at:-1)
p.place("bad",in:key,at:0)
p.place(a.id,in:key,at:14)
expect(p.weeks.isEmpty,"Invalid drops ignored")
p.place(a.id,in:key,at:8)
expect(p.dinner(jan,zone:utc) == nil,"Lunch isn't dinner")
p.place(b.id,in:key,at:9)
expectEqual(p.dinner(jan,zone:utc)?.id,b.id)
p.place(a.id,in:key,at:13)
expectEqual(p.dinner(sun,zone:utc)?.id,a.id)
expect(p.dinner(mon,zone:utc) == nil,"No rollover into another week")
p.toggle("eggs",in:key)
p.toggle("missing",in:key)
expectEqual(p.listText(key),"☐ Rice ×2\n☑ eggs ×3\n☐ Olive oil ×3\n☐ Beans")
p.place(a.id,in:key,at:9,from:8)
expectEqual(p.dinner(jan,zone:utc)?.id,a.id)
expectEqual(p.weeks[key]?.slots[8],b.id)
p.place(b.id,in:key,at:2,from:8)
expect(p.weeks[key]?.slots[8] == nil,"Move clears source")
p.place(a.id,in:key,at:9,from:9)
expectEqual(p.weeks[key]?.slots[9],a.id)
let next = Dates(mon,zone:utc).key
p.place(a.id,in:next,at:1)
expectEqual(p.weeks[next]?.checked.count,0)
p.draft = a
p.draft?.ingredients = "Soy sauce"
do {
    let saved = try p.encoded()
    let restored = try Planner.read(saved)
    expect(restored == p,"Checked items, draft, dishes and weeks round-trip")
    let empty = try Planner.read(nil)
    expect(empty == Planner(),"No storage")
    var invalid = p
    invalid.weeks[key]?.slots = []
    for value in ["{",try invalid.encoded()] {
        do { _ = try Planner.read(value); expect(false,"Malformed data rejected") } catch {}
    }
} catch { expect(false,"Saving failed") }
p.commit()
expectEqual(p.listText(next),"☐ Soy sauce")
expectEqual(p.weeks[key]?.checked.count,1)
p.delete(b.id)
expectEqual(p.weeks[key]?.checked.count,0)
expectEqual(p.listText(key),"☐ Soy sauce ×2")
p.toggle("soy sauce",in:key)
p.toggle("soy sauce",in:key)
expectEqual(p.weeks[key]?.checked.count,0)
p.delete(a.id)
expect(p.dishes.isEmpty && p.weeks.isEmpty,"Clean up across weeks")
expectEqual(tileName("Roasted sweet potato tacos",width:51,twoLines:false),"Tacos")
print("Checked dates, meal slots, ingredient counts, copy format, persistence and edits.")

let grid = MealGrid()
for i in 0..<14 {
    let r = grid.rect(i)
    expect(r.minX >= 0 && r.maxX < 444 && r.minY > 160 && r.maxY < 574,"Slot within board")
    expectEqual(grid.target(CGPoint(x:r.midX,y:r.midY)), i)
    expectEqual(grid.target(CGPoint(x:r.minX+1,y:r.minY+1)), i)
    expectEqual(grid.target(CGPoint(x:r.maxX-1,y:r.maxY-1)), i)
    expect(grid.target(CGPoint(x:r.midX,y:r.maxY+5)) == nil,"Gap is not a target")
}
expect(grid.target(CGPoint(x:450,y:200)) == nil,"Paper is not a target")
expect(grid.target(CGPoint(x:150,y:70)) == nil,"Shelf is not a target")
print("Checked every slot center, corners, gaps and off-board drops.")

// Measure the actual SwiftUI face, including intermediate Dock sizes the gallery skips.
MainActor.assumeIsolated {
    let tacos = Dish(name:"Roasted sweet potato tacos", drawing:.taco)
    let sizes = (194...200).map { CGSize(width:$0, height:74) } +
        [(86,32),(98,37),(150,54),(330,120),(35,23),(49,31),(70,52),(81,67),(95,75)]
        .map { CGSize(width:$0.0, height:$0.1) }
    let examples: [(Dish?,Phase)] = [(tacos,.ready),(Dish(name:"Ramen"),.ready),
                                     (nil,.ready),(nil,.loading),(nil,.failed)]
    for size in sizes {
        for (dish,phase) in examples {
            let renderer = ImageRenderer(content:MealFace(size:size, dish:dish, phase:phase))
            renderer.proposedSize = ProposedViewSize(size)
            var measured = CGSize.zero
            renderer.render { actual, _ in measured = actual }
            expect(abs(measured.width-size.width) < 0.001 && abs(measured.height-size.height) < 0.001,
                   "\(dish?.name ?? "No meal") \(phase) at \(size) requested \(measured)")
        }
    }
}
