var b=Brew()
let now=Date(timeIntervalSince1970:86399)
expect(b.left(now)==90, "Tea timer check at line \(#line)")
for t in 5...3599 {expect(Tea.parse(Tea.clock(t))==t, "Tea timer check at line \(#line)")}
for bad in ["0:00","0:04","1:60","60:00","-1:30","1:3","",":05","a:11"] {expect(Tea.parse(bad)==nil, "Tea timer check at line \(#line)")}
b.draft=["  Mint ","101","0:05","12:34","59:59"]
expect(b.recipe==nil, "Tea timer check at line \(#line)")
b.draft[1]="100"
let tea=b.recipe!
expect(tea.name=="Mint" && tea.times==[5,754,3599], "Tea timer check at line \(#line)")
b.custom.append(tea)
b.select(6)
b.round=1
b.end=now.addingTimeInterval(754)
expect(b.left(now.addingTimeInterval(-20))==754, "Tea timer check at line \(#line)")
expect(b.left(now.addingTimeInterval(753.99))==1, "Tea timer check at line \(#line)")
expect(b.left(now.addingTimeInterval(754))==0, "Tea timer check at line \(#line)")
expect(b.left(now.addingTimeInterval(100000))==0, "Tea timer check at line \(#line)")
b.alerts=false
let saved=try b.encode()
let restored=try Brew.decode(saved)
expect(restored.left(now)==754 && !restored.alerts && restored.tea.name=="Mint" && restored.draft==b.draft, "Tea timer check at line \(#line)")
b.round=3
let corrupt=try b.encode()
expect((try? Brew.decode(corrupt))==nil, "Tea timer check at line \(#line)")
b.select(0)
expect(b.end==nil && b.round==0, "Tea timer check at line \(#line)")

b.round=2
expectEqual(b.duration,60)
expectEqual(b.art(now,0).fill,0)
b.end=now.addingTimeInterval(30)
expectEqual(b.art(now,0).fill,0.5)
expectEqual(b.art(now.addingTimeInterval(60),0).fill,1)
