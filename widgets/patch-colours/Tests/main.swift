import Foundation
var w = Wiring()
expectEqual(w.count,0)
expectEqual(w.wires().map(\.name),["White/Orange","Orange","White/Green","Blue","White/Blue","Green","White/Brown","Brown"])
w.standard = "T568A"
expectEqual(w.wires().map(\.name),["White/Green","Green","White/Orange","Blue","White/Blue","Orange","White/Brown","Brown"])
expectEqual(w.other,w.standard)
w.crossover = true
expectEqual(w.other,"T568B")
w.second = true
expectEqual(w.active,"T568B")
w.clip = true
expectEqual(w.wires().map(\.id),Array((1...8).reversed()))
expectEqual(w.wires(tile:true).first?.name,"White/Green")
for i in 1...8 { w.advance(); expectEqual(w.step,i) }
w.advance()
expectEqual(w.step,0)
w.undo()
expectEqual(w.count,0)
w.add()
expectEqual(w.count,1)
w.count = Int.max
w.add()
expectEqual(w.count,Int.max)
w.advance()
do {
    let saved = try w.saved()
    let restored = try Wiring.read(saved)
    expectEqual(restored,w)
    let legacy = try Wiring.read(#"{"count":9,"step":-1}"#)
    expectEqual(legacy.count,9)
    expectEqual(legacy.step,0)
    let empty = try Wiring.read(nil)
    expectEqual(empty,Wiring())
    let old = try Wiring.read("123")
    expectEqual(old.count,123)
    // Lifetime count has no date key, even across leap day and year boundaries.
    for day in ["2024-02-29","2025-12-31"] {
        let parser = ISO8601DateFormatter()
        if let end = parser.date(from:day+"T23:59:59Z") {
            var store = [String:String]()
            let bench = Bench.shared
            store[bench.key] = saved
            expect(parser.string(from:end.addingTimeInterval(1)).hasPrefix(day) == false,"midnight")
            let next = try Wiring.read(store[bench.key])
            expectEqual(next.count,w.count)
        } else { expect(false,"date") }
    }
} catch { expect(false,"round trip") }
for bad in ["","[]","{}", "broken",#"{"count":-2}"#,#"{"standard":"C"}"#,String(repeating:"9",count:400)] {
    expect((try? Wiring.read(bad)) == nil,"reject invalid data")
}
