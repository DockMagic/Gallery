import Foundation
var b = Book()
expect(b.active == nil, "empty book")
b.load()
expect(b.rolls.isEmpty,"blank setup rejected")
var s = Setup(stock:" Silver ",camera:"SLR",iso:" 200 ",count:"2",shift:"-1")
for bad in ["0","-1","1000","3.5",String(repeating:"9",count:500)] {
    var x = s
    x.count = bad
    expect(x.error != nil,"invalid capacity")
}
var x = s
x.count = "999"
expect(x.error == nil,"maximum capacity")
x.iso = "1e300"
expect(x.error != nil,"overflow ISO")
x.iso = "-1"
expect(x.error != nil,"negative ISO")
b.setup = s
b.load()
expectEqual(b.active?.setup.stock,"Silver")
expectEqual(b.active?.setup.iso,"200")
var r = b.rolls[0]
r.draft.note = " \n"
r.log()
expect(r.frames.isEmpty,"blank frame")
let end = Date(timeIntervalSince1970:1709251199)
r.draft = Shot(aperture:"f/2",shutter:"1/30",lens:"35 mm",note:"one, \"two\"\nthree")
r.log(end)
expectEqual(r.draft.note,"")
expectEqual(r.draft.lens,"35 mm")
expectEqual(r.draft.shutter,"1/30")
expectEqual(r.draft.aperture,"f/2")
r.draft.note = "=1+1"
r.log(end.addingTimeInterval(1))
r.log()
expectEqual(r.frames.count,2)
expect(r.csv.contains("2024-02-29T23:59:59Z"),"leap day")
expect(r.csv.contains("2024-03-01T00:00:00Z"),"midnight")
expect(r.csv.contains("\"one, \"\"two\"\"\nthree\""),"CSV escaping")
expect(r.csv.contains("'=1+1"),"formula escaped")
b.rolls[0] = r
b.setup = Setup(stock:"Color",camera:"Pocket")
b.load()
expectEqual(b.active?.setup.camera,"Pocket")
b.finish(b.rolls[0].id)
expectEqual(b.active?.id,r.id)
b.rolls[0].status = "At lab"
b.setup?.stock = "unfinished"
do {
    let saved = try b.encoded()
    let restored = try Book.read(saved)
    expectEqual(restored.active?.csv,r.csv)
    expectEqual(restored.setup?.stock,"unfinished")
    expectEqual(restored.rolls.first?.status,"At lab")
    b.version = nil
    b.setup = nil
    b.current = nil
    let old = try Book.read(b.encoded())
    expectEqual(old.current,r.id)
    expect(old.setup != nil,"legacy draft")
    b.version = 7
    let future = try b.encoded()
    expect((try? Book.read(future)) == nil,"future version protected")
} catch { expect(false,"save and reload") }
expect((try? Book.read(Data([42]))) == nil,"bad data rejected")

var exportRoll = r
exportRoll.loaded = end
exportRoll.setup.stock = "B&W / Étude"
expectEqual(String(data:exportRoll.csvData,encoding:.utf8),exportRoll.csv)
expect(exportRoll.csvName.hasPrefix("Roll-2024-02-29-"),"UTC file date")
expect(exportRoll.csvName.hasSuffix(".csv"),"CSV file extension")
expect(!exportRoll.csvName.contains("/"),"input cannot change export path")
expect(exportRoll.csvData.starts(with:Data("Roll,Loaded UTC,".utf8)),"file starts with headers")

var strip = Holes(position:14)
expectEqual(strip.travelFraction,0)
strip.animatableData = 14.25
expectEqual(strip.travelFraction,0.25)
strip.animatableData = 14.75
expectEqual(strip.travelFraction,0.75)
strip.animatableData = 15
expectEqual(strip.travelFraction,0)
