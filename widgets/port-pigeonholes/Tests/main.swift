import Foundation
expect(Book().last == nil, "No synthetic lookup")
expectEqual(Port.parse(" 00443 "),443)
for bad in ["-1","+22","65536","", "2.3","１２",String(repeating:"9",count:20000)] {
    expect(Port.parse(bad) == nil,"Reject malformed or out of range")
}
for (n,b) in [(0,"Well-known"),(1023,"Well-known"),(1024,"Registered"),(49151,"Registered"),(49152,"Dynamic"),(65535,"Dynamic")] {
    expectEqual(Port.band(n),b)
}
var b = Book()
expectEqual(b.match(" ssh ")?.id,22)
expectEqual(b.match("DNS")?.lines,["tcp/53","udp/53"])
expectEqual(b.match("443")?.lines,["tcp/443","udp/443"])
expectEqual(b.match("ntp")?.lines,["udp/123"])
expectEqual(b.match("PostgreSQL")?.id,5432)
b.search("RDP")
b.search("99999")
expectEqual(b.last,3389)
b.draft = Draft(number:"22",name:"Internal",purpose:"Test")
b.file()
expect(b.custom.isEmpty,"Cannot replace SSH")
b.draft.number = "0"
expect(b.problem != nil,"Reserved")
b.draft.number = "65535"
b.file()
expectEqual(b.selected?.name,"Internal")
b.stars.insert(65535)
b.composing = true
b.draft.name = "Unfinished"
do {
    let encoded = try b.encoded()
    let saved = try Book.read(encoded)
    expectEqual(saved.custom,b.custom)
    expectEqual(saved.stars,b.stars)
    expectEqual(saved.draft.name,"Unfinished")
    let legacy = try Book.read(#"{"last":22}"#)
    expectEqual(legacy.selected?.name,"SSH")
    expect((try? Book.read("bad")) == nil,"Reject damaged storage")
    let calendar = Calendar(identifier:.gregorian)
    let end = calendar.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)) ?? Date()
    for date in [end,end.addingTimeInterval(60)] {
        let restored = try Book.read(encoded)
        expectEqual(restored.selected,b.selected)
        print("No expiry at",date)
    }
} catch { expect(false,"Persistence failure") }
