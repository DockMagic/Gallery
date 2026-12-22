import Foundation
var ledger = Ledger()
expectEqual(ledger.streak,0)
ledger.first = "  "
ledger.second = " Salad "
expectEqual(ledger.label(false),"Heads")
expectEqual(ledger.label(true),"Salad")
expectEqual(Ledger.clean("Hello\n123456789"),"Hello1234567")
for value in [true,true,false,true,true,true] { ledger.record(value) }
expectEqual(ledger.streak,3)
expectEqual(Array(ledger.rolls.suffix(4).reversed()),[true,true,true,false])
ledger.rolls.removeLast()
expectEqual(ledger.streak,2)
ledger.design = 2
let json = String(decoding:try JSONEncoder().encode(ledger),as:UTF8.self)
let restored = try Ledger.decode(json)
expect(restored == ledger,"Round trip all state")
expect((try? Ledger.decode("bad")) == nil,"Malformed state rejected")
ledger.design = 7
let fixed = try Ledger.decode(String(decoding:try JSONEncoder().encode(ledger),as:UTF8.self))
expectEqual(fixed.design,0)
for _ in 0..<4100 { ledger.record(false) }
expectEqual(ledger.streak,4096)
for change in [true,false] {
    let frames = (0...41).map { Flight(Double($0)/30,change:change) }
    expect((cos(frames[0].tilt)<0) == change,"Starts on old side")
    expect(frames[13].lift > 0.99,"At apex")
    expect(frames.contains { abs($0.glint)>0.95 },"Highlight")
    expect(frames[27].tilt * frames[30].tilt < 0,"Rattles")
    expectEqual(frames[41].tilt,0)
    expectEqual(frames[41].lift,0)
}
