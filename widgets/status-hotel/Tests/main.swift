import Foundation
expectEqual(Room.all.count,64)
expectEqual(Set(Room.all.map(\.id)).count,64)
expect(Room.all.allSatisfy { $0.related.count == 2 && $0.related.allSatisfy { Room.get($0) != nil } }, "valid links")
expectEqual(Room.find("  TeaPot ").map(\.id),[418])
expectEqual(Room.find("401").first?.name,"Unauthorized")
expectEqual(Room.find("403").first?.name,"Forbidden")
expect(Room.find("redirect").contains { $0.id == 308 }, "family lookup")
expectEqual(Room.find("4xx").count,29)
expectEqual(Room.find("  ").count,64)
expect(Room.find(String(repeating:"9",count:100000)).isEmpty,"overflow")
expect(Room.find("-401🐝").isEmpty,"odd input")
expectEqual(Room.get(500)?.cause,"Server")
expectEqual(Room.get(403)?.cause,"Caller")
expect(Room.get(401)?.related.contains(403) == true,"permission comparison")
var b = Ledger()
b.toggle(Int.max)
b.pick(Int.min)
expectEqual(b,Ledger())
for r in Room.all { b.toggle(r.id) }
expectEqual(b.pins.count,64)
b.toggle(401)
expect(!b.pins.contains(401),"unpin")
let fmt = ISO8601DateFormatter()
for s in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2027-01-01T00:00:00Z"] {
    if let date = fmt.date(from:s) {
        b.pick(418,at:date)
        b.query = "tea"
        let encoded = try b.encode()
        let restored = try Ledger.read(encoded)
        expectEqual(restored,b)
        expectEqual(restored.updated,date)
    } else { expect(false,"date fixture") }
}
let legacy = try Ledger.read(#"{"favorites":[401,401,999,403],"lastCode":401}"#)
expectEqual(legacy.pins,[401,403])
expectEqual(legacy.last,401)
let blank = try Ledger.read(nil)
expectEqual(blank,Ledger())
expect((try? Ledger.read("bad")) == nil,"corrupt storage")
let path = Journey(origin:CGPoint(x:444,y:174))
expectEqual(path.pose(0).point,path.origin)
expect(path.pose(0.1).point.y < path.origin.y,"lifts before moving")
expect(path.pose(0.25).point.y > path.origin.y,"moves down")
expect(path.pose(0.43).scale > 2,"larger beside card")
for i in 0..<4 {
    let phase = 0.42 + 0.58 * (Double(i)+0.5)/4
    expect(path.pose(phase).angle * (i.isMultiple(of:2) ? 1 : -1) > 0,"alternating swing")
}
expectEqual(path.pose(1).point,Journey.destination)
expectEqual(path.pose(1).angle,0)
