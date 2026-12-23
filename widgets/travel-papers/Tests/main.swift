import Foundation
expect(Dates.parse("2027-02-29")==nil,"invalid leap day")
expect(Dates.parse("2028-02-29") != nil,"leap day")
expect(Dates.parse(String(repeating:"9",count:10000))==nil,"huge input")
expectEqual(Dates.shift("2027-08-31",6),"2028-02-29")
expectEqual(Dates.shift("2027-01-31",3),"2027-04-30")
expectEqual(Dates.left("2027-02-28","2027-01-31"),"1 month")
expectEqual(Dates.left("2027-02-28","2027-02-27"),"1 day")
expectEqual(Dates.left("2027-02-28","2027-02-28"),"Today")
expectEqual(Dates.left("2027-02-28","2027-03-01"),"Expired")
var p=Paper(name:"Passport",holder:"A",date:"2027-11-30")
expectEqual(p.reminder,"2027-02-28")
for n in [0,3,6] {
    let t=Paper(name:"Trip",date:"2027-05-30",rule:n)
    p.date=t.cutoff
    expect(p.passes(t),"inclusive rule")
    p.date=Dates.shift(t.cutoff,-1)
    expect(!p.passes(t),"too early")
}
var b=Book()
b.draft=Paper(name:"  ",date:"2027-01-01",rule:0)
b.commit()
expect(b.items.isEmpty,"blank name")
b.draft=p
b.commit()
b.draft=Paper(name:"unfinished")
do {
    let restored=try Book.read(b.encode())
    expect(restored==b,"draft and document restored")
    let old=try Book.read(String(decoding:JSONEncoder().encode(b.items),as:UTF8.self))
    expect(old.items==b.items,"legacy list")
} catch {expect(false,"storage")}
expect((try? Book.read("bad"))==nil,"broken storage")
b.draft?.name=String(repeating:"a",count:500000)
expect((try? b.encode())==nil,"quota")
var family=Book.sample
expect(family.needsRenewal("2027-01-12"),"upcoming trip warning")
expect(!family.needsRenewal("2027-04-13"),"past trip ignored")
let previous=family.passes
expectEqual(previous.count,1)
family.items[2].name="Renamed"
expect(family.passes==previous,"no restamp for trip rename")
family.items[0].date="2028-01-01"
expectEqual(family.passes.subtracting(previous).count,1)
expect(!family.needsRenewal("2027-01-12"),"warning clears after renewal")
expect((try? Book.read(family.encode()).passes)==family.passes,"restored passes unchanged")
