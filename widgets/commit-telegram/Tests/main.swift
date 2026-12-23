import Foundation
let simple = Letter(kind:"fix",summary:"  handle empty arrays  ")
expect(simple.message == "fix: handle empty arrays","plain unscoped fix")
let breaking = Letter(kind:"feat",scope:" api ",summary:"drop legacy endpoint",body:"Use v2.\n\nKeep tokens.",breaking:" Switch to v2. ")
expect(breaking.message == "feat(api)!: drop legacy endpoint\n\nUse v2.\n\nKeep tokens.\n\nBREAKING CHANGE: Switch to v2.","complete breaking example")
expect(Letter(summary:"add search",breaking:" \n").message == "feat: add search","blank footer omitted")
expect(Letter(summary:"new\nline",breaking:"update").message == "feat!: new line\n\nBREAKING CHANGE: update","breaking without scope or body")
expect(Letter(scope:"bad)",summary:"test").problem != nil,"malformed scope")
expect(Letter(kind:"oops",summary:"test").problem != nil,"unknown type")
expect(Letter(summary:" \n ").problem != nil,"empty summary")
expect(Letter(summary:"Fixed cache. ").hint == "Try “fix” · Skip the final period","both suggestions")
expect(Letter(summary:"ADDED cache").hint == "Try “add”","case insensitive")
expect(Letter(summary:"fixedly").hint.isEmpty,"whole word")
expect(Letter(summary:"👩🏻‍💻").header.count == 7,"grapheme count")
for (n,level) in [(50,0),(51,1),(72,1),(73,2)] {
    expect(Letter(kind:"fix",summary:String(repeating:"a",count:n-5)).level == level,"first line threshold \(n)")
}
let dozen = "abcdefghijkl"
let full = String(repeating:dozen,count:6)
expect(Letter.wrap(full+" end") == full+"\nend","exact margin")
expect(Letter.wrap(full+"xyz") == full+"\nxyz","long token")
let sixty = String(repeating:dozen,count:5)
expect(Letter.wrap(sixty+" "+dozen) == sixty+"\n"+dozen,"move whole word")
expect(Letter.wrap("one\r\n\r\ntwo") == "one\n\ntwo","paragraphs")
expect(Letter.wrap(String(repeating:"x",count:72000)).split(separator:"\n").count == 1000,"large input")
expect(Letter.level(Int.max) == 2,"large count")
var cal = Calendar(identifier:.iso8601)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let monday = Date(timeIntervalSince1970:1704067200)
var b = Ledger()
expect(b.week(monday,calendar:cal) == 0,"empty week")
b.draft = simple
b.finish(monday.addingTimeInterval(-1))
expect(b.week(monday,calendar:cal) == 0,"Sunday before Jan 1 2024 excluded")
b.draft = breaking
b.finish(monday)
expect(b.week(monday,calendar:cal) == 1,"Monday midnight included")
expect(b.week(monday.addingTimeInterval(604800),calendar:cal) == 0,"following week")
b.draft = simple
if let first = b.records.first { b.edit(first) }
b.draft.summary = "remove v1"
let raw = try? b.encode()
expect(raw != nil && (try? Ledger.read(raw)) == b,"saved edit and parked draft restored")
b.finish(monday.addingTimeInterval(604800))
expect(b.records.count == 2 && b.records.first?.date == monday && b.draft == simple,"editing keeps date and draft")
expect((try? Ledger.read(nil)) == Ledger(),"fresh install")
expect((try? Ledger.read("bad")) == nil,"reject damaged data")
expect((try? Ledger.read(#"{"draft":{"kind":"fix","scope":"","summary":"  handle empty arrays  ","body":"","breaking":""},"records":[]}"#))?.draft == simple,"legacy draft")
let migration = String(repeating:"x",count:55)
let longFooter = Letter(kind:"fix",summary:"change route",breaking:migration+" use v2")
expect(longFooter.message == "fix!: change route\n\nBREAKING CHANGE: "+migration+"\nuse v2","footer prefix and 55 characters fill 72 columns exactly")
let tokenFooter = Letter(summary:"update",breaking:String(repeating:"a",count:150))
expect(tokenFooter.message.split(separator:"\n").allSatisfy { $0.count <= 72 },"long unbroken footer respects 72 columns")
