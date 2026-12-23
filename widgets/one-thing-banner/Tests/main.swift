var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func date(_ m:Int,_ d:Int,_ h:Int) -> Date { cal.date(from:DateComponents(year:2026,month:m,day:d,hour:h))! }
var log = Ledger(draft:" \n ")
log.finish(date(3,8,1),calendar:cal)
expect(log.entries.isEmpty, "log.entries.isEmpty")
expect(Ledger.input("ab\ncd") == "ab cd", "Ledger.input(\"ab\\ncd\") == \"ab cd\"")
expect(Ledger.input(String(repeating:"👩‍🎨",count:44)).count == 40, "Ledger.input(String(repeating:\"👩‍🎨\",count:44)).count == 40")
for i in 0...4 {
 log.draft = "  Step \t \(i) "
 log.finish(date(3,8,12),calendar:cal)
}
expect(log.draft.isEmpty, "log.draft.isEmpty")
expect(log.day(-1,at:date(3,9,0),calendar:cal).map(\.text) == ["Step 4","Step 3","Step 2"], "log.day(-1,at:date(3,9,0),calendar:cal).map(\\.text) == [\"Step 4\",\"Step 3\",\"Step 2\"]")
log.draft = "remaining"
let restored = try! Ledger.decode(log.encoded())
expect(log == restored, "log == restored")
expect((try? Ledger.decode("broken")) == nil, "(try? Ledger.decode(\"broken\")) == nil")
expect((try? Ledger.decode(nil)) == Ledger(), "(try? Ledger.decode(nil)) == Ledger()")
log.prune(date(3,10,0),calendar:cal)
expect(log.entries.isEmpty && log.title == "remaining", "log.entries.isEmpty && log.title == \"remaining\"")
log.finish(date(11,1,0),calendar:cal)
expect(log.day(-1,at:date(11,2,23),calendar:cal).count == 1, "log.day(-1,at:date(11,2,23),calendar:cal).count == 1")
for value in ["", "One", "Finish the sketch",sample(false,"Long sentence"),String(repeating:"W",count:40)] {
 let fit = Lettering(value,width:126,height:34)
 expect(fit.lines.count <= 2 && fit.size.isFinite && fit.size > 0, "fit.lines.count <= 2 && fit.size.isFinite && fit.size > 0")
 expect(fit.lines.joined().filter{ !$0.isWhitespace } == value.filter{ !$0.isWhitespace }, "fit.lines.joined().filter{ !$0.isWhitespace } == value.filter{ !$0.isWhitespace }")
 print(fit.lines,fit.size)
}
print("Passed")
let duration = Swing.stops.reduce(0) { $0 + $1.ms }
expect((1000...2000).contains(duration), "Swing duration")
expect(Swing.stops.last?.degrees == 0, "Swing settles upright")
expect(zip(Swing.stops,Swing.stops.dropFirst()).allSatisfy { abs($1.degrees) < abs($0.degrees) && $1.degrees * $0.degrees <= 0 }, "Damped reversal")
for (width,height) in [(86,32),(98,37),(150,54),(330,120),(177,65),(35,23),(49,31),(81,67),(95,75),(342,142)] {
    let size = CGSize(width:width,height:height)
    let margin = Swing.inset(size)
    let w = size.width - 2*margin.width, h = size.height - 2*margin.height
    let yPin = h*0.061
    var safe = true
    for step in -60...60 {
        let a = Double(step) * Swing.limit * .pi / 10800
        for x in [-w/2,w/2] {
            for y in [-yPin,h-yPin] {
                let px = size.width/2 + x*cos(a) - y*sin(a)
                let py = margin.height + yPin + x*sin(a) + y*cos(a)
                safe = safe && px >= 1 && py >= 1 && px <= size.width-1 && py <= size.height-1
            }
        }
    }
    expect(safe,"Swing clearance \(size)")
}
expect(OneThing().id == "one-thing", "Stable tile identifier")
expect(Swing.fiberCount(width: 120, height: 48) == 240, "Cardboard density")
for dimension in [CGFloat.nan, .infinity, -1, 0] {
    expect(Swing.fiberCount(width: dimension, height: 48) == 0, "Invalid layout proposal")
}
expect(Swing.fiberCount(width: 100000, height: 100000) == 2400, "Bounded texture work")
