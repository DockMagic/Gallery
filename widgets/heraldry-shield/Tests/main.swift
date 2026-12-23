import SwiftUI
for band in Ordinary.allCases {
    for charge in [Charge.star, .crescent, .tower] {
        for n in 1...3 {
            let design = Arms(field:.gules,ordinary:band,charge:charge,count:n)
            var fits = design.marks.count == n
            let boundary = design.bandPath
            for mark in design.marks {
                let rect = mark.boundingRect
                for x in stride(from:rect.minX,to:rect.maxX,by:0.5) {
                    for y in stride(from:rect.minY,to:rect.maxY,by:0.5) {
                        let pt = CGPoint(x:x,y:y)
                        if mark.contains(pt,eoFill:true) && (!Paint.shape.contains(pt) || (band != .none && !boundary.contains(pt))) { fits = false }
                    }
                }
            }
            expect(fits,"\(n) \(charge) marks fit the shield and \(band) band")
        }
    }
}

let png = MainActor.assumeIsolated { FlatArms.png(Arms(field:.gules,charge:.tower)) }
expect(png?.prefix(8) == Data([137,80,78,71,13,10,26,10]),"PNG signature")
if let png, let bitmap = NSBitmapImageRep(data:png) {
    expect(bitmap.pixelsWide == 1560 && bitmap.pixelsHigh == 1800, "PNG is full resolution")
    expect(bitmap.colorAt(x:0,y:0)?.alphaComponent == 0, "No board behind the exported shield")
} else { expect(false,"PNG can be decoded") }

expect(Tincture.allCases.filter(\.metal) == [.or,.argent],"Or and Argent alone are metals")
expect(Tincture.allCases.filter { !$0.metal } == [.gules,.azure,.vert,.sable,.purpure],"Five colours")
expect(Arms.start(.azure).blazon == "Azure.", "Plain field")
expect(Arms(field:.argent,ordinary:.fess,band:.gules).blazon == "Argent, a fess Gules.", "Austria's colours reversed")
expect(Arms(field:.gules,ordinary:.fess,band:.argent).blazon == "Gules, a fess Argent.", "Austrian shield")
expect(Arms(field:.azure,charge:.crescent,pigment:.or).blazon == "Azure, a crescent Or.", "Crescent on a field")
expect(Arms(field:.vert,charge:.tower,pigment:.argent).blazon == "Vert, a tower Argent.", "Single tower")
expect(Arms(field:.or,charge:.star,pigment:.azure,count:2).blazon == "Or, two mullets in fess Azure.", "Two stars are side by side")
expect(Arms(field:.argent,charge:.star,pigment:.gules,count:3).blazon == "Argent, three mullets Gules.", "Default two and one")
let quarterly = Arms(field:.azure,division:.quarterly,second:.gules,ordinary:.chevron,band:.or,charge:.star,pigment:.sable,count:3)
expect(quarterly.blazon == "Quarterly Azure and Gules, on a chevron Or three mullets Sable.", "Field, ordinary then tertiary charges")
expect(quarterly.cautions.isEmpty, "Adjoining field colours and contrasting layers")
expect(quarterly.partition.contains(CGPoint(x:75,y:25)) && quarterly.partition.contains(CGPoint(x:25,y:73)) && !quarterly.partition.contains(CGPoint(x:25,y:25)), "Quartering order")
let bend = Arms(field:.argent,ordinary:.bend,band:.azure,charge:.crescent,pigment:.or,count:3)
expect(bend.blazon == "Argent, on a bend Azure three crescents Or.", "Charges on a bend")
expect(bend.bandPath.contains(CGPoint(x:21,y:21)) && !bend.bandPath.contains(CGPoint(x:79,y:21)), "Bend begins at viewer's upper left")
expect(Charge.crescent.silhouette.contains(CGPoint(x:0,y:0.38)) && !Charge.crescent.silhouette.contains(CGPoint(x:0,y:-0.35)), "Crescent horns upward")
expect(Charge.tower.silhouette.contains(CGPoint(x:0,y:-0.1),eoFill:true) && !Charge.tower.silhouette.contains(CGPoint(x:0,y:0.42),eoFill:true), "Open doorway and solid wall")
var halves = Arms(field:.or,division:.pale,second:.argent)
expect(halves.blazon == "Per pale Or and Argent." && halves.cautions.isEmpty,"Adjacent metals are allowed")
halves.add(.star)
expect(halves.cautions.isEmpty && !halves.pigment.metal,"Default contrasting charge")
halves.pigment = .or
expect(halves.cautions.first?.contains("metal on metal") == true,"Metal on metal")
halves.paintField(.azure,other:false)
halves.pigment = .gules
expect(halves.cautions.isEmpty,"Distinct charge on mixed ground")
halves.pigment = .azure
expect(halves.cautions.first?.contains("blends") == true,"Same paint as half of mixed ground")
halves.paintField(.argent,other:false)
expect(halves.field == .argent && halves.second == .azure,"Matching field selection swaps divided paints")
let both = Arms(field:.azure,ordinary:.chevron,band:.vert,charge:.tower,pigment:.purpure)
expect(both.cautions.count == 2 && both.cautions.allSatisfy { $0.contains("colour on colour") },"Both layers are checked")
expect(!Arms(field:.or,count:0).valid && !Arms(field:.or,count:Int.max).valid && !Arms(field:.or,count:-1).valid,"Impossible quantities")
expect(!Arms(field:.or,division:.fess,second:.or).valid,"A division needs distinct paints")
expect(!Paint.sweep(0).contains(CGPoint(x:1,y:10)) && Paint.sweep(1).contains(CGPoint(x:99,y:10)),"Stroke crosses both edges")
expect(Paint.sweep(0.5).contains(CGPoint(x:35,y:20)) && !Paint.sweep(0.5).contains(CGPoint(x:65,y:20)),"Halfway through the pass, only the left side is wet")

expect(BenchBook.example("Tincture advice").current?.tileSubtitle == "Per pale", "Crescent on a split field names the division")
expect(BenchBook.example("Quarterly fess").current?.tileSubtitle == "Quarterly", "Bare fess on a quarterly field names the division")
expect(Arms(field:.or,division:.fess,second:.argent,charge:.tower).tileSubtitle == "Per fess", "Horizontal division with a tower")
let blankSplit = Arms(field:.azure,division:.pale,second:.vert)
expect(blankSplit.subject == "Per pale" && blankSplit.tileSubtitle == "Azure and Vert", "Uncharged field shows both paints below the division")
expect(Arms(field:.vert,charge:.tower).tileSubtitle == "Vert field", "Plain field keeps its paint name")
expect(quarterly.tileSubtitle == "Or chevron", "An ordinary bearing charges keeps its description")

var journal = BenchJournal()
expect((try? journal.record(BenchBook())) == nil,"No write before first read")
do {
    var book = try journal.restore(nil)
    expect(book.current == nil && book.shelfTitle == "No saved shields","First run is blank")
    book.save()
    expect(book.shields.isEmpty,"No saving an unfinished shield")
    var calendar = Calendar(identifier:.gregorian)
    calendar.timeZone = .current
    let today = calendar.date(from:DateComponents(year:2024,month:12,day:31,hour:12)) ?? .distantPast
    for (offset,answer) in [(-1,"30 Dec 2024"),(0,"31 Dec 2024"),(1,"1 Jan 2025")] {
        let day = calendar.date(byAdding:.day,value:offset,to:today) ?? .distantPast
        book.current = quarterly
        book.save(at:day)
        expect(book.shields.first?.stamp == answer,"Yesterday, today and tomorrow around New Year: \(answer)")
    }
    let march = calendar.date(from:DateComponents(year:2024,month:3,day:1)) ?? .distantPast
    book.save(at:march.addingTimeInterval(-1))
    expect(book.shields.first?.stamp == "29 Feb 2024","One second before March in a leap year")
    expect(book.shelfTitle == "1 saved shield","Updating keeps one record")
    book.current = bend
    book.save(at:today,copy:true)
    expect(book.shelfTitle == "2 saved shields","Saving a copy preserves the earlier shield")
    book.current = both
    expect(book.changed,"Editing a copy keeps a draft")
    let stored = try journal.record(book)
    var reopened = BenchJournal()
    var restored = try reopened.restore(stored)
    expect(restored == book, "Read back the complete saved book and draft in a fresh journal")
    if let id = restored.editing {
        restored.delete(id)
        expect(restored.current == both && restored.editing == nil && restored.changed, "Deleting the edited shield keeps its unsaved painting as a new draft")
        expect(restored.shields.map { $0.arms } == [quarterly], "Only the selected shelf entry is removed")
        let afterDeletion = try reopened.record(restored)
        var fresh = BenchJournal()
        var draft = try fresh.restore(afterDeletion)
        expect(draft == restored && draft.changed, "Detached draft survives another launch")
        draft.save(at:today)
        expect(draft.editing != nil && draft.editing != id && draft.shields.count == 2 && draft.shields.first?.arms == both, "Saving the draft creates a new shelf entry")
        if let other = draft.shields.last?.id {
            let openID = draft.editing
            draft.current = bend
            draft.delete(other)
            expect(draft.editing == openID && draft.current == bend && draft.changed, "Deleting a different entry preserves the active edit")
        }
        restored.open(restored.shields.first?.id)
        expect(restored.current == quarterly,"Other design can still be opened")
        if let unchangedID = restored.editing { restored.delete(unchangedID) }
        expect(restored.current == nil && restored.editing == nil && restored.shields.isEmpty, "Deleting an unchanged open shield still clears the bench")
    } else { expect(false,"Saved identity survives reopening") }
    let legacy = try reopened.restore(#"{"version":1,"shields":[]}"#)
    expect(legacy.version == 2 && legacy.shields.isEmpty,"Upgrade an earlier book")
    for bad in ["", "  ", "{", #"{"version":3,"shields":[]}"#, #"{"version":2,"shields":[{}]}"#, #"{"version":2,"shields":[],"current":{"field":"unknown"}}"#] {
        expect((try? reopened.restore(bad)) == nil,"Malformed or unsupported book fails closed")
        expect((try? reopened.record(book)) == nil,"Failed read protects the existing book")
    }
    var huge = BenchBook()
    huge.shields = (0..<3000).map { _ in SavedArms(arms:bend,saved:today) }
    expect((try? journal.record(huge)) == nil,"Report capacity instead of truncating the shelf")
} catch { expect(false,"Round trip succeeds: \(error)") }

// Mortimer History Society, Module 5, "On a chevron".
let worked = Arms(field:.or,ordinary:.chevron,band:.gules,charge:.crescent,pigment:.or,count:3)
expect(worked.blazon == "Or, on a chevron Gules three crescents Or.", "A chevron charged with three crescents")
expect(worked.cautions.isEmpty, "Crescents touch the chevron, not the gold field")
let separate = Arms(field:.azure,division:.pale,second:.or,charge:.tower,pigment:.vert,count:2)
expect(separate.cautions.first?.contains("colour on colour") == true, "A tower lies wholly on the blue half")
expect(Arms(field:.argent,ordinary:.bend,band:.azure).cautions.isEmpty, "Azure bend on silver")
expect(!Arms(field:.argent,ordinary:.bend,band:.or).cautions.isEmpty, "Gold bend on silver")
