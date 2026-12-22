import Foundation
let real = try Edition.parse(sample("bell.json"))!
expect(real.tag_name.count > 0 && real.html_url.hasPrefix("https://github.com/"),"real release")
expect((real.body ?? "").split(separator:"\n").count <= 2,"excerpt")
expect((try? Edition.parse(Data("[]".utf8))) == nil,"no releases")
let data = Data(###"[{"id":2,"tag_name":"v2","published_at":"2024-02-29T23:59:00Z","html_url":"https://github.com/a/b/releases/tag/v2","body":"## Changes\n\n* [Fix](url)\nthird"},{"id":1,"tag_name":"v1","published_at":"2024-01-01T00:00:00Z","html_url":"https://github.com/a/b/releases/tag/v1","body":null}]"###.utf8)
let v = try Edition.parse(data)!
expectEqual(v.tag_name,"v2")
expectEqual(v.body ?? "","Changes\nFix")
expectEqual(Edition.date(v.published_at,zone:TimeZone(secondsFromGMT:0)!),"Feb 29, 2024")
expectEqual(Edition.date(v.published_at,zone:TimeZone(secondsFromGMT:25200)!),"Mar 1, 2024")
for invalid in ["bad",String(decoding:data,as:UTF8.self).replacingOccurrences(of:"github.com",with:"example.com")] {
    expect((try? Edition.parse(Data(invalid.utf8))) == nil,"reject invalid")
}
for name in ["a/..","a","/x","a/b?","a/b/c","a /b","x/"] { expect(!Ledger.valid(name),name) }
expect(Ledger.valid("a-b/test_1.0"),"valid")
let now = Date()
var p = Project(name:"a/b")
expect(!p.accept(v,at:now),"silent baseline")
expect(p.accept(real,at:now),"new")
expect(!p.accept(real,at:now) && p.unseen,"duplicate")
var ledger = Ledger(projects:[p],draft:"draft")
for _ in 0..<45 { expect(ledger.reserve(now),"within budget") }
expect(!ledger.reserve(now.addingTimeInterval(3599)),"rate limited")
var copy = try Ledger.read(ledger.encode())
expectEqual(copy.count,1)
expectEqual(copy.draft,"draft")
expectEqual(copy.projects[0].latest!.id,real.id)
expect(copy.reserve(now.addingTimeInterval(3600)),"budget resets")
copy.projects[0].unseen = false
expectEqual(copy.count,0)
expect(!copy.projects[0].accept(real,at:now) && copy.count == 0,"seen stays seen")
expect(!p.accept(nil,at:now) && !p.unseen,"removed")
expect(p.accept(v,at:now),"first after empty")
