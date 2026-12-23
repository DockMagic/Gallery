import Foundation
var b=Book()
expect(b.pending(20260101).isEmpty,"empty")
expect(!b.seal(),"missing draft")
var e=Entry(title:" *Ship* ",choice:"Tuesday",rejected:"Friday: no coverage",who:"Operations",due:20260229)
b.draft=e
expect(!b.seal(),"bad leap day")
expect(date(Int.max)==nil && date(Int.min)==nil,"integer extremes")
e.due=20240229
expect(date(e.due).map{day($0)}==e.due,"leap day roundtrip")
b.draft=e
b.draft?.title=" \t\n"
expect(!b.seal(),"blank title")
b.draft=e
expect(b.seal(on:20240201),"first seal")
e.sealed=20240201
expect(b.pending(20240228).isEmpty,"not yet")
expectEqual(b.pending(20240229),[0],"due on day")
expectEqual(b.pending(20240301),[0],"overdue next month")
expect(e.matches("opera") && e.matches("COVERAGE"),"person and option search")
expect(!e.matches("Sunday"),"no false match")
b.draft=e
b.draft?.previous=0
b.draft?.choice="Wednesday"
expect(b.seal(on:20240220),"replace")
expect(b.rows.first==e && b.links[0]==1,"original unchanged")
expectEqual(b.pending(20240301),[1],"old excluded")
expect(b.markdown.contains("~~#1") && b.markdown.contains("[#2](#decision-2)") && b.markdown.contains("\\*Ship\\*"),"linked markdown")
expect(b.text(1,nil).contains("Replaces #1"),"plain copy")
expect(!b.review(-1,true) && !b.review(0,true),"bad review")
if let now=date(20240201){
    expectEqual(b.alarms(now).count,1,"within window")
    b.muted=true
    expect(b.alarms(now).isEmpty,"mute")
}
expect(b.review(1,false) && !b.review(1,true),"one outcome")
expect(b.pending(20250101).isEmpty,"review clears due")
b.draft=e
b.draft?.previous=0
expect(!b.seal(),"no forks")
b.draft=e
b.draft?.choice=String(repeating:"🦋",count:10000)
let saved=try JSONEncoder().encode(b)
let restored=try Book.read(saved)
expect(restored==b,"register and long draft persist")
let old=try Book.read(JSONEncoder().encode(b.rows))
expect(old.rows==b.rows,"legacy array")
expect((try? Book.read(Data("{}".utf8)))==nil,"corrupt register")
expect((try? Book.read(Data(#"{"version":2,"rows":[]}"#.utf8)))==nil,"future version")
expectEqual(b.rows.last?.sealed,20240220,"replacement stamped independently")
expect(b.markdown.contains("Sealed: Feb 1, 2024"),"original stamp exported")
let demo=Book.example
expectEqual(demo.oldest(in:demo.pending(20260513)),1,"earliest active review")
expectEqual(b.oldest(in:[1,0]),0,"equal dates use first number")
expect(demo.oldest(in:[])==nil,"no pending reviews")
let legacy=try Book.read(Data(#"[{"title":"A","choice":"B","rejected":"C","who":"D","due":20260201}]"#.utf8))
expect(legacy.rows.first?.sealed==nil,"no invented stamp for older data")
