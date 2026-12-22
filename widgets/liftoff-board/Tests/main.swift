import Foundation

let data = Data(#"""
{"results":[
 {"id":"b","net":"2028-03-01T05:00:00+05:00","status":{"abbrev":"TBC"},"net_precision":{"abbrev":"HR"},"name":"Vehicle B | Payload"},
 {"id":"a","net":"2028-02-29T23:59:59.500Z","status":{"abbrev":"Go"},"net_precision":{"abbrev":"MIN"},
 "launch_service_provider":{"name":"Provider"},"pad":{"location":{"name":"Provider Cape, North"}},"rocket":{"configuration":{"full_name":"Long March 2C"}},
 "mission":{"type":"Communications","description":"A batch of 27 satellites for a private network.","orbit":{"name":"Low Earth Orbit"}}},
 {"id":"b","net":"2028-03-02T05:00:00Z","status":{"abbrev":"Go"}},
 {"id":"c","net":"2028-03-05T03:00:00Z","status":{"abbrev":"Hold"},"net_precision":{"abbrev":"MIN"}},
 {"id":"d","net":"2028-04-01T00:00:00Z","status":{"abbrev":"TBD"},"net_precision":{"abbrev":"M"}},
 {"id":"past","net":"2028-02-01T00:00:00Z","status":{"abbrev":"Success"}},
 {"id":"invalid","net":"nonsense","status":{"abbrev":"Go"}},
 null
]}
"""#.utf8)
let flights = try! Library.parse(data)
expectEqual(flights.map(\.id),["a","b","c","d"])
let a = flights[0], b = flights[1], hold = flights[2], tbd = flights[3]
expectEqual(a.shortName,"LM-2C")
expectEqual(a.site,"Cape, North")
expectEqual(a.label,"GO")
expectEqual(a.brief,"Deploying 27 communications satellites · Low Earth Orbit")
expectEqual(b.rocket,"Vehicle B")
expectEqual(b.site,"Site pending")
expectEqual(b.brief,"Mission details pending")
expectEqual(b.label,"TBC")
expectEqual(a.stamp(utc:true),"Feb 29  23:59")
expectEqual(b.stamp(utc:true),"Mar 1  00:00")
expectEqual(tbd.stamp(utc:true),"Apr 2028")
expectEqual(b.net.timeIntervalSince(a.net),0.5)
expect(hold.timed == false && tbd.timed == false,"No countdown for a hold or date placeholder")
expect((try? Library.parse(Data("{}".utf8))) == nil,"Malformed schedule rejected")
expect((try? Library.parse(Data(#"{"results":[{}]}"#.utf8))) == nil,"Reject wholly broken list")
expectEqual(try! Library.parse(Data(#"{"results":[]}"#.utf8)),[])
for (seconds,label) in [(-1.0,"00:00"),(0,"00:00"),(0.01,"00:01"),(59,"00:59"),(60,"01:00"),(3599,"59:59"),(3600,"01:00"),(11520,"03:12"),(86399,"23:59"),(86400,"1d"),(172800,"2d")] {
    expectEqual(Countdown(seconds).short,label)
}
expectEqual(Countdown(62).tiny,"1m")
expectEqual(Countdown(15).tiny,"15s")
expectEqual(Countdown(3600).tiny,"1h")
expectEqual(Countdown(9876543).days,114)
let start = a.net.addingTimeInterval(-7200)
let feed = Schedule(flights:flights,updated:start,attempted:start)
expect(!feed.canLoad(start.addingTimeInterval(-50)),"Clock rollback")
expect(!feed.canLoad(start.addingTimeInterval(3599.9)),"Hour in progress")
expect(feed.canLoad(start.addingTimeInterval(3600)),"Hour finished")
expect(Schedule().canLoad(start),"First run")
expectEqual(feed.age(start.addingTimeInterval(600)),"10 min ago")
expectEqual(feed.age(start.addingTimeInterval(3600)),"1 hr ago")
expectEqual(feed.target(start,pin:nil)?.id,"a")
expectEqual(feed.target(start,pin:"b")?.id,"b")
expectEqual(feed.target(start,pin:"lost")?.id,"a")
expectEqual(feed.target(a.net,pin:nil)?.id,"a")
expectEqual(feed.target(a.net.addingTimeInterval(4),pin:"a")?.id,"b")
expectEqual(feed.target(tbd.net,pin:nil),nil)
expectEqual(feed.target(start,pin:"c")?.label,"HOLD")
expectEqual(feed.nextTick(after:start,pin:nil).timeIntervalSince(start),1)
let edge = a.net.addingTimeInterval(-3719.125)
expectEqual(feed.nextTick(after:edge,pin:nil).timeIntervalSince(edge),1)
expectEqual(feed.nextTick(after:a.net,pin:nil).timeIntervalSince(a.net),1)
expectEqual(a.alertDate(start),a.net.addingTimeInterval(-600))
expectEqual(a.alertDate(a.net.addingTimeInterval(-600)),nil)
expectEqual(hold.alertDate(start),nil)
expectEqual(tbd.alertDate(start),nil)
expectEqual(a.alertDate(start.addingTimeInterval(-30*86400)),nil)
expect(a.alertDate(a.net.addingTimeInterval(-30*86400-600)) != nil,"At notification limit")
let choices = Choices(pin:"b",utc:true,alerts:["a":a.alertDate(start)!])
let saved = try! BoardModel.encode(choices)
expectEqual(BoardModel.decode(Choices.self,saved),choices)
expectEqual(BoardModel.decode(Choices.self,"invalid"),nil)
let offline = Schedule(flights:flights,updated:start,attempted:a.net,error:"Offline")
let cached = try! BoardModel.encode(offline)
expectEqual(BoardModel.decode(Schedule.self,cached),offline)
expect(BoardModel.decode(Schedule.self,cached)?.canLoad(a.net) == false,"Failed fetch still counts after restart")
