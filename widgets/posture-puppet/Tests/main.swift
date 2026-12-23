import Foundation
let t = Date(timeIntervalSince1970:1704067200)
var r = Record(start:t,minutes:5,alerts:false,week:t,total:4)
expectEqual(r.end,t.addingTimeInterval(300))
expectEqual(r.fraction(t.addingTimeInterval(-10)),0)
expectEqual(r.fraction(t.addingTimeInterval(150)),0.5)
expectEqual(r.fraction(r.end),1)
expectEqual(r.fraction(.distantFuture),1)
let saved = (try? r.encoded()) ?? ""
expectEqual(Record.read(saved,now:r.end),r)
var invalid = r
invalid.start = Date(timeIntervalSinceReferenceDate: .infinity)
expect((try? invalid.encoded()) == nil, "Nonfinite dates must fail encoding safely")
expectEqual(Record.read("bad",now:t).minutes,30)
expectEqual(Record.read(saved,now:t.addingTimeInterval(-10)).start,t.addingTimeInterval(-10))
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
let outOfRange = (try? r.encoded()) ?? ""
expect(!outOfRange.isEmpty, "Invalid interval fixture encodes")
expectEqual(Record.read(outOfRange,now:t).minutes,30)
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

var timer = Record(start:t)
timer.adjustInterval(-5)
expectEqual(timer.start,t)
expectEqual(timer.fraction(t.addingTimeInterval(1500)),1)
timer.adjustInterval(-30)
expectEqual(timer.minutes,5)
timer.adjustInterval(120)
expectEqual(timer.minutes,120)
expectEqual(timer.start,t)

let upright = PosturePose(fraction:0)
let quarter = PosturePose(fraction:previewFraction("Quarter"))
let half = PosturePose(fraction:previewFraction("Half"))
let due = PosturePose(fraction:previewFraction("Due"))
expectEqual(due.f,1)
expect(quarter.head.x > upright.head.x+14,"Quarter slump moves forward")
expect(half.head.x > quarter.head.x+10,"Half slump moves further")
expect(due.head.y > half.head.y+10,"Full slump drops the head")
expectEqual(PosturePose(fraction:1,lift:0).head,due.head)
expectEqual(PosturePose(fraction:1,lift:2.4).head,upright.head)
for peak in [PosturePose(fraction:0,move:0,time:2),PosturePose(fraction:1,lift:1.425)] {
    for far in [true,false] {
        let (_,elbow,hand) = peak.arm(far)
        let side = far ? 1.0 : -1.0
        expect((hand.x-peak.head.x)*side > 16,"Raised hand clears head")
        expect((elbow.x-peak.head.x)*side > 16,"Raised elbow clears head")
        expect(hand.y < peak.head.y-10,"Reach above head")
    }
}
let nod = PosturePose(fraction:0,move:2,time:2)
expect(nod.head.y > upright.head.y+10,"Neck dips visibly")
let roll = PosturePose(fraction:0,move:1,time:2)
expect(roll.shoulder.y < upright.shoulder.y,"Upper body lifts with the roll")
let forwardRoll = PosturePose(fraction:0,move:1,time:1)
let backwardRoll = PosturePose(fraction:0,move:1,time:3)
expect(forwardRoll.arm(false).1.x - backwardRoll.arm(false).1.x > 25,"Elbows sweep front to back")
for frame in 0...80 {
    let pose = PosturePose(fraction:0,move:1,time:Double(frame)/20)
    for far in [true,false] {
        let disc = pose.arm(far).0
        expect(disc.y - pose.head.y >= 21,"Shoulder disc clears chin")
        expect(disc.y - pose.neck.y >= 9,"Shoulder stays below neck")
    }
}
for move in moves.indices {
    for frame in 0...80 {
        let pose = PosturePose(fraction:0,move:move,time:Double(frame)/20)
        for far in [true,false] {
            let (a,e,h) = pose.arm(far)
            for point in [a,e,h] {
                expect(point.x > 5 && point.x < 115 && point.y > 5 && point.y < 135,"Arm stays inset")
            }
        }
    }
}

var opened = Record(start:t,minutes:5,alerts:false,week:t,total:4)
let beforeOpen = opened
let deadline = opened.end
expect(opened.restart(at:deadline.addingTimeInterval(-0.01),onlyIfDue:true) == nil,"Early open skips stretch")
expectEqual(opened,beforeOpen)
expectEqual(opened.restart(at:deadline,onlyIfDue:true),1)
expectEqual(opened.start,deadline)
expectEqual(opened.fraction(deadline),0)
expect(opened.restart(at:deadline.addingTimeInterval(1),onlyIfDue:true) == nil,"Reopen keeps new timer")
expectEqual(opened.start,deadline)
let late = deadline.addingTimeInterval(500)
expectEqual(opened.restart(at:late,onlyIfDue:true),1)
expectEqual(opened.end,late.addingTimeInterval(300))
expectEqual(opened.restart(at:late.addingTimeInterval(150),onlyIfDue:false),0.5)
expectEqual(opened.start,late.addingTimeInterval(150))
expectEqual(opened.total,4)
expectEqual(opened.alerts,false)
