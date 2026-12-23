import Foundation
var p = Plan()
expect(p.bulbs.isEmpty,"first run")
p.plant(.tulip,in:0)
expect(p.bulbs.isEmpty,"wrong layer")
p.plant(.tulip,in:2)
p.plant(.tulip,in:2)
expectEqual(p.bulbs.count,1)
expectEqual(p.open(5),[Bulb.tulip])
expect(p.open(3).isEmpty,"late tulip")
expectEqual(p.fit(.crocus),50)
expectEqual(p.fit(.tulip),9)
p.width = Int.max
expectEqual(p.fit(.snowdrop),314)
p.width = Int.min
expectEqual(p.fit(.crocus),20)
p.south = true
expectEqual(p.local(7),1)
expectEqual(p.label(5),"November")
expectEqual(p.local(12),6)
expectEqual(p.local(Int.max),6)
p.width = 37
do {
    let copy = try Plan.read(p.saved())
    expect(copy == p,"round trip")
    let old = try Plan.read(#"["snowdrop","crocus"]"#)
    expectEqual(old.row(0).count,2)
    expectEqual(old.width,32)
    let large = try Plan.read(#"{"bulbs":[],"width":1000000000}"#)
    expectEqual(large.width,80)
} catch { expect(false,"decode") }
expect((try? Plan.read("junk")) == nil,"corrupt")
expect((try? Plan.read(#"{"bulbs":["future"]}"#)) == nil,"unknown species")
let midnight = Date(timeIntervalSince1970:1709251200)
if let utc = TimeZone(secondsFromGMT:0) {
    expectEqual(Plan.month(midnight,zone:utc),3)
    expectEqual(Plan.month(midnight.addingTimeInterval(-1),zone:utc),2)
} else { expect(false,"UTC") }
