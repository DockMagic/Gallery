import Foundation

func makeJob(_ length:String, _ width:String,_ blade:String, _ parts:[Part]) -> Job {
    Job(length:length,width:width,blade:blade,parts:parts,decimalComma:false)
}
func part(_ a:String,_ b:String,_ count:String = "1",_ grain:Bool = false) -> Part {
    Part(length:a,width:b,quantity:count,grain:grain)
}
expect(Measure.read(" 12 1/8 ",comma:false) == 97000,"mixed fractions are exact")
expect(Measure.read("1/64") == 125,"fine saw width")
expect(Measure.read("1.500,125",comma:true) == 12001000,"decimal comma and grouped lengths")
expect(Measure.read("1,500.125",comma:false) == 12001000,"decimal point and grouped lengths")
expect(Measure.read("0") == nil && Measure.read("0",zero:true) == 0,"zero is allowed only for blade width")
expect(Measure.read(".001",comma:false) == 8,"thousandth")
expect(Measure.read("1000000") == 8000000000 && Measure.read("1000001") == nil,"length boundary")
for bad in [""," ", "1/0","1/3","-2","0.0001","∞","NaN","8e6","12.3.4","1,2","4/2/2",String(repeating:"9",count:3000)] {
    expect(Measure.read(bad,comma:false) == nil,"invalid measurement " + String(bad.prefix(15)))
}
expect(LayoutPlan(Job()).sheets.isEmpty,"no live samples")
let blank = LayoutPlan(makeJob("10","5","0",[]))
expect(blank.percent == "—" && blank.count == 0,"no waste percentage without sheets")
let exact = LayoutPlan(makeJob("10","5","1",[part("10","5")]))
expect(exact.sheets.count == 1 && exact.percent == "0%","no outer kerf for an uncut sheet")
let two = [part("5","5","2")]
expect(LayoutPlan(makeJob("10","5","0",two)).sheets.count == 1,"zero kerf joins exact neighbors")
expect(LayoutPlan(makeJob("10","5","0.001",two)).sheets.count == 2,"one thousandth too little")
let kerf = LayoutPlan(makeJob("10.125","5","1/8",two))
expect(kerf.sheets.count == 1 && kerf.percent == "1.2%","exact blade width counted as waste")
let turn = LayoutPlan(makeJob("10","5","0",[part("5","10")]))
expect(turn.sheets.first?.pieces.first?.turned == true,"rotation enables fit")
let locked = LayoutPlan(makeJob("10","5","0",[part("5","10","1",true),part("11","5"),part("4","5")]))
expect(locked.issues[0] == "Grain blocks fit" && locked.issues[1] == "Too large","different reasons for oversize")
expect(locked.count == 1 && locked.percent == "60%","unplaced parts excluded")
let order = LayoutPlan(makeJob("10","10","0",[part("6","1"),part("3","3")]))
expect(order.sheets.first?.pieces.first?.row == 1,"largest area first")
expect(LayoutPlan(makeJob("10","5","-1",two)).stockIssue != nil,"negative blade width")
let invalid = LayoutPlan(makeJob("10","5","1",["0","-1","1.2","1001",String(repeating:"9",count:200)].map { part("1","1",$0) }))
expect(invalid.count == 0 && invalid.issues.count == 5,"never expand impossible quantities")
let limit = LayoutPlan(makeJob("1000000","1000000","0",[part("1000000","1000000","1000"),part("1","1")]))
expect(limit.sheets.count == 1000 && limit.issues.count == 1 && limit.percent == "0%","maximum area and count avoid overflow")
let mixed = makeJob("96","48","1/8",[part("34","22","2",true),part("26","22","2"),part("25","16","8"),part("36","5","3",true)])
let packed = LayoutPlan(mixed)
expect(packed.count == 15 && packed.sheets.count == 2 && packed.percent == "30.8%","multiple sheets and rounded waste")

// Independently find a full-width or full-height separating cut at each level.
func separable(_ boxes:[BoardRect],_ k:Int) -> Bool {
    if boxes.count <= 1 { return true }
    for vertical in [true,false] {
        func start(_ b:BoardRect)->Int { vertical ? b.x : b.y }
        func end(_ b:BoardRect)->Int { start(b) + (vertical ? b.w : b.h) }
        let sorted = boxes.sorted { start($0) < start($1) }
        var edge = 0
        for i in 1..<sorted.count {
            edge = max(edge,end(sorted[i-1]))
            if start(sorted[i]) >= edge+k && separable(Array(sorted[..<i]),k) && separable(Array(sorted[i...]),k) { return true }
        }
    }
    return false
}
for sheet in packed.sheets {
    expect(separable(sheet.pieces.map(\.rect),1000),"edge-to-edge cut sequence exists with saw clearance")
    expect(sheet.pieces.allSatisfy { p in
        let r = p.rect
        return r.x >= 0 && r.y >= 0 && r.x+r.w <= 768000 && r.y+r.h <= 384000 && !(mixed.parts[p.row].grain && p.turned)
    },"inside stock, respecting grain")
}
expect(Set(packed.sheets.flatMap { $0.pieces.map(\.id) }).count == 15,"each requested copy placed exactly once")
var saved = mixed
saved.parts[0].name = "Left, \"tall\""
saved.parts[0].toggle(1,comma:false)
saved.parts[1].name = "=3+4"
expect(saved.csv.contains("\"Left, \"\"tall\"\"\"") && saved.csv.contains("\"'=3+4\""),"CSV quoting and formula protection")
expect(saved.csv.contains("\"Yes\",\"1\",\"96\",\"48\",\"1/8\""),"CSV includes progress and stock")
let iso = ISO8601DateFormatter()
for instant in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2026-12-31T23:59:59Z","2027-01-01T00:00:00Z"] {
    saved.modified = iso.date(from:instant)
    let decoded = try? Job.restore(saved.encoded())
    expect(saved.modified != nil && decoded == saved,"draft and checkmarks survive " + instant)
}
saved.parts[0].length = "32"
expect(!saved.parts[0].isCut(1,comma:false),"a resized part is not already cut")
saved.parts[0].toggle(0,comma:false)
saved.parts[0].toggle(0,comma:false)
expect(!saved.parts[0].isCut(0,comma:false),"undo cut")
let old = #"{"length":"96","width":"48","blade":"0","parts":[{"id":"CA000000-0000-0000-0000-000000000001","name":"End","length":"22","width":"10","quantity":"1","grain":false}]}"#
expect((try? Job.restore(old))?.parts.first?.name == "End","older list without progress, timestamp or version")
expect((try? Job.restore("{")) == nil,"corrupt save fails closed")
saved.version = 2
expect((try? Job.restore(saved.encoded())) == nil,"never overwrite an unknown schema")
saved.version = 1
saved.parts.append(saved.parts[0])
expect((try? Job.restore(saved.encoded())) == nil,"duplicate keys fail closed")

expect(Measure.read("0.125",comma:true) == 1000,"unambiguous dot for blade width")
expect(Measure.read("1.500",comma:true) == 12000000,"retain local thousands separator")
expect(Measure.read("12,5",comma:true) == 100000,"comma decimals")

// Placement runs in packing order and never needs a repeating clock.
let placement = PlacementTiming(count:7)
expect(placement.progress(0,at:0) == 0 && placement.progress(0,at:0.25) == 1,"first piece takes a quarter second")
expect(placement.progress(0,at:0.05) > 0 && placement.progress(1,at:0.05) == 0,"first piece moves alone initially")
expect(placement.progress(1,at:0.32) > placement.progress(2,at:0.32) && placement.progress(4,at:0.32) == 0,"short overlapping stagger")
expect(PlacementTiming(count:0).duration == 0 && PlacementTiming(count:1).duration == 0.25,"empty and single schedules")
let busy = PlacementTiming(count:Job.maxPieces)
expect(busy.duration < 0.9 && busy.stagger > 0,"a full job finishes within the motion budget")
expect((0..<Job.maxPieces).allSatisfy { busy.progress($0,at:busy.duration) == 1 },"finished frame shows every piece")
expect(Set(packed.sheets.map(\.drawingID)).count == packed.sheets.count,"changing page starts a new drawing")
let recalculated = LayoutPlan(mixed)
expect(recalculated.sheets.first?.drawingID != packed.sheets.first?.drawingID,"identical placements restart on recalculation")
for page in packed.sheets {
    let areas = page.pieces.map { $0.rect.area }
    expect(areas == areas.sorted(by:>),"each page animates largest first")
}

if let stock = packed.stock, let first = packed.sheets.first {
    let drawing = SheetProjection(stock,in:CGSize(width:461,height:257))
    let dock = SheetProjection(stock,in:CGSize(width:36,height:18),miniature:true)
    expect(!drawing.broken && drawing.size.width == drawing.size.height*2,"ordinary stock stays at true aspect ratio")
    expect(drawing.size.height > 225,"preferred drawing uses the added space")
    expect(first.pieces.last.map { drawing.map($0.rect).height > 23 } == true,"rail has label clearance")
    let allRects = first.pieces.map(\.rect) + first.free
    expect(allRects.allSatisfy { rect in
        let a = drawing.map(rect), b = dock.map(rect)
        let scale = drawing.size.width / dock.size.width
        return abs(a.minX-b.minX*scale) < 0.001 && abs(a.minY-b.minY*scale) < 0.001 &&
               abs(a.width-b.width*scale) < 0.001 && abs(a.height-b.height*scale) < 0.001
    },"tile and popup have the same proportions, including offcuts")
} else { expect(false,"expected an example sheet") }
for vertical in [false,true] {
    let board = BoardRect(x:0,y:0,w:vertical ? 120 : 1000000,h:vertical ? 1000000 : 120)
    let projection = SheetProjection(board,in:CGSize(width:461,height:257))
    let mapped = projection.map(board)
    let label = projection.labelBox(mapped)
    expect(projection.broken && projection.thickness >= 64,"extreme board thickness stays legible")
    expect(mapped.size == projection.size,"both edges of broken stock still align")
    expect((vertical ? label.maxY : label.maxX) < projection.seam-projection.halfGap-projection.zig,"break never crosses the label")
}
