let utc = TimeZone(secondsFromGMT:0)!
let iso = ISO8601DateFormatter()
let date = iso.date(from:"2024-03-01T00:01:00Z")!
let keys = days(date,zone:utc)
expect(keys.count == 8 && keys[6]=="2024-02-29" && keys.last=="2024-03-01", "Journal check")
expect(days(date,zone:TimeZone(identifier:"America/Los_Angeles")!).last=="2024-02-29", "Journal check")
let dst = days(iso.date(from:"2024-03-12T07:10:00Z")!,zone:TimeZone(identifier:"America/Los_Angeles")!)
expect(Set(dst).count==8 && dst.first=="2024-03-05", "Journal check")
let year = days(iso.date(from:"2026-01-01T00:00:00Z")!,zone:utc)
expect(year.first=="2025-12-25", "Journal check")
var j = sample(keys)
let original = j
for m in words.indices { for n in 1...5 { j = changed(j,keys,Stone(mood:m,level:n)) } }
let encoded = try! pack(j)
expect(unpack(encoded)==j && j[keys[7]]?.count==65, "Journal check")
for _ in 0..<60 { j = changed(j,keys,nil) }
expect(j==original, "Journal check")
expect(unpack("broken")==nil && unpack("{}")==[:], "Journal check")
for bad in [Stone(mood:-1,level:3),Stone(mood:12,level:1),Stone(mood:0,level:6),Stone(mood:3,level:0)] {
 expect(changed(j,keys,bad)==j && unpack(try! pack(["bad":[bad]]))==nil, "Journal check")
}
expect(changed(j,year,nil).values.allSatisfy{$0.isEmpty}, "Journal check")
print("Date boundaries, DST, rolling window, ratings, undo, invalid input and JSON round trips passed")
