import Foundation
let t = Date(timeIntervalSince1970:1704067200)
var r = Record(start:t,minutes:5,alerts:false,week:t,total:4)
expectEqual(r.end,t.addingTimeInterval(300))
expectEqual(r.fraction(t.addingTimeInterval(-10)),0)
expectEqual(r.fraction(t.addingTimeInterval(150)),0.5)
expectEqual(r.fraction(r.end),1)
expectEqual(r.fraction(.distantFuture),1)
expectEqual(Record.read(r.encoded,now:r.end),r)
expectEqual(Record.read("bad",now:t).minutes,30)
expectEqual(Record.read(r.encoded,now:t.addingTimeInterval(-10)).start,t.addingTimeInterval(-10))
var cal = Calendar(identifier:.iso8601)
cal.timeZone = TimeZone(secondsFromGMT:0)!
expectEqual(r.count(t,cal),4)
expectEqual(r.count(t.addingTimeInterval(-1),cal),0)
expectEqual(r.count(t.addingTimeInterval(604799),cal),4)
expectEqual(r.count(t.addingTimeInterval(604800),cal),0)
cal.timeZone = TimeZone(secondsFromGMT:25200)!
expectEqual(r.count(t.addingTimeInterval(-1),cal),4)
r.finish(t)
expectEqual(r.total,5)
r.finish(t.addingTimeInterval(864000))
expectEqual(r.total,1)
r.minutes = 0
expectEqual(Record.read(r.encoded,now:t).minutes,30)
r.minutes = 120
expectEqual(r.end.timeIntervalSince(t),7200)
expectEqual(moves.count,5)
expectEqual(cues.count,moves.count)
for i in 0...100 {
    let u = Double(i)/100
    for far in [true,false] {
        let x = 39 - 17*sin(u*0.13*0.55) - 24*sin(u*0.13*1.35) + (far ? 5.0 : -3.0)
        let wrist = x + 22*sin(2.90+u*0.65) + 24*sin(1.55+u*1.95)
        expect(wrist > 5 && wrist < 115,"Chest opener clearance")
        let foot = (far ? 74.0 : 69.0) + 30*sin(3.12-u*1.47) + 9*sin(1.84-u*1.4)
        expect(foot < 117,"Leg extension clearance")
    }
}
