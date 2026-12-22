import Foundation

let now = Date(timeIntervalSince1970:1783166400)
expectEqual(Garden.identifier("  Grove/Blue-Bell.2_0\n"), "grove/blue-bell.2_0")
for bad in ["", "x", "owner/", "/re", "x/a/b", "ow ner/repo", "org/..", "x/.", "x-/foo", "x/x?x", "x/🌱","x/x#secret", "x/x%2Fy", "x/"+String(repeating:"r",count:101)] {
    expect(Garden.identifier(bad) == nil,"Reject malformed name "+bad)
}
do {
    let stats = try PublicAPI.parse(PublicAPI.Stats.self,Data(#"{"private":false,"stargazers_count":36658,"forks_count":2041,"open_issues_count":461}"#.utf8))
    expectEqual(stats.stargazers_count,36658)
    expectEqual(stats.forks_count,2041)
    expect(!stats.private,"public")
    let issues = try PublicAPI.parse(PublicAPI.Search.self,Data(#"{"total_count":315,"incomplete_results":false,"items":[]}"#.utf8))
    expectEqual(issues.total_count,315)
    let release = try PublicAPI.parse(PublicAPI.Release.self,Data(#"{"tag_name":"v0.1-beta"}"#.utf8))
    expectEqual(release.tag_name,"v0.1-beta")
    let entries = try PublicAPI.parse([PublicAPI.Entry].self,Data(#"[{"commit":{"committer":{"date":"2024-02-29T23:30:00Z"}}}]"#.utf8))
    let stamp = try PublicAPI.date(entries[0].commit.committer.date)
    let local = try PublicAPI.date("2024-03-01T06:30:00.000+07:00")
    expectEqual(stamp,local)
    expect((try? PublicAPI.date("no timestamp")) == nil,"bad date")
    expect((try? PublicAPI.parse(PublicAPI.Stats.self,Data("{}".utf8))) == nil,"malformed stats")
} catch { expect(false,"parse failed: \(error)") }
var p = Plant(id:"grove/aster")
expectEqual(p.phase(now),"Growing")
for (delta,phase) in [(0.0,"Blooming"),(604800,"Blooming"),(604801,"Growing"),(5183999,"Growing"),(5184000,"Drooping")] {
    p.commit = now.addingTimeInterval(-delta)
    expectEqual(p.phase(now),phase)
}
expectEqual(Copy.since(now.addingTimeInterval(3600),now),"Just now")
expectEqual(Copy.since(now.addingTimeInterval(-86399),now),"23 hours ago")
expectEqual(Copy.since(now.addingTimeInterval(-86400),now),"Yesterday")
expectEqual(Copy.number(1023456),"1,023,456")
expectEqual(Copy.short(0,digits:3),"0")
expectEqual(Copy.short(999,digits:3),"999")
expectEqual(Copy.short(1000,digits:3),"1K")
expectEqual(Copy.short(15424,digits:5),"15424")
expectEqual(Copy.short(1819754,digits:4),"1.8M")
expectEqual(p.weeds,0)
p.issues = 1
expectEqual(p.weeds,1)
p.issues = 32768
expectEqual(p.weeds,7)
let startHeight = p.height
expect(!p.record(8,at:now),"no animation on first reading")
expect(p.height > startHeight,"grows with stars")
expect(!p.record(8,at:now+3600),"same")
expect(!p.record(2,at:now+7200),"loss")
expect(p.record(3,at:now+10800),"gain")
expectEqual(Breeze.opening(nil),1.0)
expectEqual(Breeze.opening(0),0.0)
expectEqual(Breeze.opening(1.1),0.5)
expectEqual(Breeze.opening(2.2),1.0)
expect(Breeze.tilt(0,0) != Breeze.tilt(1,0),"sway")
for i in 0..<722 { _ = p.record(i,at:now+Double(i+4)*3600) }
expectEqual(p.history.count,720)
expectEqual(p.history.first?.stars,2)
var garden = Garden(pots:[p,Plant(id:"grove/iris")],selected:p.id)
expectEqual(garden.top?.id,p.id)
expect(Garden().top == nil,"no projects")
expect(garden.reserve(p.id,at:now),"initial load")
expect(!garden.reserve(p.id,at:now+3599),"hourly limit includes popup opens")
do {
    let encoded = garden.encoded!
    var rebuilt = try Garden.decode(encoded)
    expectEqual(rebuilt.pots,garden.pots)
    expectEqual(rebuilt.selected,p.id)
    expect(!rebuilt.reserve(p.id,at:now+3599.99),"limit survives restart")
    expect(rebuilt.reserve(p.id,at:now+3600),"hour boundary")
    for i in 1...9 { expect(rebuilt.reserve("grove/a\(i)",at:now+3601),"budget available") }
    expect(!rebuilt.reserve("grove/last",at:now+3601),"honor global budget")
    let all = Garden(pots:Array(repeating:p,count:9))
    print("Full garden bytes",all.encoded!.utf8.count)
    expect(all.encoded!.utf8.count<500000,"storage capacity")
    expect((try? Garden.decode("invalid")) == nil,"preserve unreadable state")
} catch { expect(false,"state error \(error)") }

let populated = Plant(id:"grove/iris",history:[Reading(time:now,stars:1)],forks:7,issues:3,release:"v2",commit:now)
let (fresh,bloom) = await PublicAPI.fetch(populated) { path,empty in
    switch path {
    case "repos/grove/iris":
        return Data(#"{"private":false,"stargazers_count":2,"forks_count":4}"#.utf8)
    case "repos/grove/iris/commits?per_page=1":
        return Data(#"[{"commit":{"committer":{"date":"2024-02-29T23:30:00Z"}}}]"#.utf8)
    case "repos/grove/iris/releases/latest": return Data(#"{"tag_name":"v3"}"#.utf8)
    case "search/issues?q=repo%3Agrove%2Firis%20is%3Aissue%20is%3Aopen&per_page=1":
        return Data(#"{"total_count":17,"incomplete_results":false}"#.utf8)
    default: throw PublicAPI.Problem.bad
    }
}
expect(bloom,"new stars open petals")
expectEqual(fresh.stars,2)
expectEqual(fresh.issues,17)
expectEqual(fresh.forks,4)
expectEqual(fresh.release,"v3")
expect(fresh.commit != populated.commit,"commit updated")
expect(fresh.warning == nil,"success")
let (cached,flash) = await PublicAPI.fetch(populated) { _,_ in throw PublicAPI.Problem.busy }
expect(!flash,"no false bloom")
expectEqual(cached.history,populated.history)
expectEqual(cached.warning,"Request limit reached")
let (partial,_) = await PublicAPI.fetch(populated) { path,empty in
    if empty == 409 || empty == 404 { return nil }
    if path.hasPrefix("search/") { return Data(#"{"total_count":0,"incomplete_results":true}"#.utf8) }
    return Data(#"{"private":false,"stargazers_count":1,"forks_count":0}"#.utf8)
}
expectEqual(partial.issues,3)
expectEqual(partial.warning,"Couldn’t update issues")
expect(partial.release == nil && partial.commit == nil,"no release or commits")
let (missing,_) = await PublicAPI.fetch(Plant(id:"grove/iris")) { _,_ in throw PublicAPI.Problem.missing }
expect(missing.history.isEmpty,"no invented readings")
expectEqual(missing.warning,"Public repository not found")
expectEqual(Copy.fitted("grove/iris",limit:12),"grove/iris")
expectEqual(Copy.fitted("very-long-repository",limit:12),"very-lo…tory")
expectEqual(Showroom.sample(.empty,nil).pots.count,0)
expectEqual(Showroom.sample(.loading,nil).pots.count,0)
expectEqual(Showroom.sample(nil,"First reading").top?.history.count,1)
expectEqual(Showroom.sample(nil,"Full sill").top?.stars,984746)
