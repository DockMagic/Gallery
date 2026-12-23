import Foundation

// https://api.github.com/repos/rust-lang/rust/releases
// Trimmed fields and notes, oldest first to exercise selection by date.
let releases = #"""
[
  {
    "id": 269556945,
    "tag_name": "1.92.0",
    "published_at": "2025-12-11T14:58:25Z",
    "html_url": "https://github.com/rust-lang/rust/releases/tag/1.92.0",
    "body": "\n\n## Language\n\n- [Document `MaybeUninit` representation and validity](https://github.com/rust-lang/rust/pull/140463)"
  },
  {
    "id": 279017735,
    "tag_name": "1.93.0",
    "published_at": "2026-01-22T13:51:49Z",
    "html_url": "https://github.com/rust-lang/rust/releases/tag/1.93.0",
    "body": "\n\n## Language\n\n- [Stabilize several s390x `vector`-related target features and the `is_s390x_feature_detected!` macro](https://github.com/rust-lang/rust/pull/145656)"
  }
]
"""#
let real = try Edition.parse(Data(releases.utf8))!
expectEqual(real.id, 279017735)
expectEqual(real.tag_name, "1.93.0")
expectEqual(real.html_url, "https://github.com/rust-lang/rust/releases/tag/1.93.0")
expectEqual(real.body ?? "", "Language\nStabilize several s390x `vector`-related target features and the `is_s390x_feature_detected!` macro")

let empty = "[]"
let noRelease = try Edition.parse(Data(empty.utf8))
expect(noRelease == nil, "empty list parses successfully")
let broken = #"[{"id":279017735,"tag_name":"1.93.0""#
do {
    _ = try Edition.parse(Data(broken.utf8))
    expect(false, "truncated JSON must throw")
} catch is DecodingError {}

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

var first = Project(name:"a/first", latest:v, unseen:true, checked:now)
var second = Project(name:"a/second", latest:real, unseen:true)
var watchlist = Ledger(projects:[first, second])
expect(watchlist.projects[0].accept(real, at:now), "another release arrived")
watchlist.markSeen(first)
expectEqual(watchlist.count, 2)
watchlist.markSeen(second)
let saved = try Ledger.read(watchlist.encode())
expect(saved.projects[0].unseen && !saved.projects[1].unseen, "only selected project cleared")
watchlist.markAllSeen()
let cleared = try Ledger.read(watchlist.encode())
expectEqual(cleared.count, 0)
expectEqual(cleared.projects.count, 2)
expectEqual(cleared.projects[0].latest?.id, real.id)
