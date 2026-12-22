import Foundation
let utc = TimeZone(secondsFromGMT:0)!
let iso = ISO8601DateFormatter()
let now = iso.date(from:"2025-01-01T00:01:00Z")!
var b = try! Ledger.read("{}",now:now,zone:utc)
expectEqual(b.days.first!, "2024-12-26")
expectEqual(b.today,"2025-01-01")
b.edit(.undo)
b.edit(.tag(.phone))
expectEqual(b.entries,"")
for r in Reason.allCases { b.edit(.add); b.edit(.tag(r)) }
expectEqual(b.leaders.count,4)
b.edit(.tag(.phone))
expectEqual(b.leaders,[.phone])
b.edit(.tag(.phone))
expectEqual(b.entries,"PCS-")
b.edit(.undo)
expectEqual(b.latest,.snack)
let raw = try! b.save()
let copy = try! Ledger.read(raw,now:now,zone:utc)
expectEqual(copy.records,b.records)
b.roll(now.addingTimeInterval(86400),zone:utc)
b.edit(.undo)
expectEqual(b.counts,[0,0,0,0,0,3,0])
b.roll(now.addingTimeInterval(7*86400),zone:utc)
expect(b.records.isEmpty,"expiry")
for bad in ["x","{\"2025-02-29\":\"P\"}","{\"2025-01-01\":\"X\"}"] {
 expect((try? Ledger.read(bad,now:now)) == nil,"reject corrupt data")
}
let la = TimeZone(identifier:"America/Los_Angeles")!
b.roll(now,zone:la)
expectEqual(b.today,"2024-12-31")
b.roll(iso.date(from:"2024-03-12T07:01:00Z")!,zone:la)
expectEqual(b.days.first!,"2024-03-06")
b.roll(iso.date(from:"2024-03-01T07:59:00Z")!,zone:la)
expectEqual(b.today,"2024-02-29")
expectEqual(Ledger.sample(empty:false).counts.reduce(0,+),30)
var rapid = Ledger.sample(empty:true)
for _ in 0..<1000 { rapid.edit(.add) }
expectEqual(rapid.entries.count,1000)
expect(rapid.leaders.isEmpty,"ignore untagged entries")
rapid.edit(.undo)
expectEqual(rapid.entries.count,999)
expectEqual(Ledger.sample(empty:false).leaders,[.phone])
