import Foundation
let utc = TimeZone(secondsFromGMT: 0)!
let vn = TimeZone(identifier:"Asia/Ho_Chi_Minh")!
let ny = TimeZone(identifier:"America/New_York")!
let iso = ISO8601DateFormatter()
func run(_ text: String,_ start: String,_ zone: TimeZone = utc) -> [String] {
    let times = try! Schedule(text).next(after: iso.date(from:start)!, zone:zone)
    expectEqual(times.count,10)
    expectEqual(times,Array(Set(times)).sorted())
    return times.map { iso.string(from:$0) }
}
let base = "2026-12-31T23:59:00Z"
expectEqual(run("* * * * *",base).last!, "2027-01-01T00:09:00Z")
expectEqual(run("*/15 9-17 * JAN,MAR MON-FRI",base,vn)[0], "2027-01-01T02:00:00Z")
expectEqual(run("0 1 * * *",base,vn)[0], "2027-01-01T18:00:00Z")
expectEqual(run("0 0 29 2 *","2096-03-01T00:00:00Z")[0], "2104-02-29T00:00:00Z")
expectEqual(run("0 0 31 2 Mon",base)[0], "2027-02-01T00:00:00Z")
expectEqual(run("0 0 13 * 5",base)[2], "2027-01-13T00:00:00Z")
expectEqual(run("0 0 * * 7",base),run("0 0 * * sun",base))
expectEqual(run("30 2 * * *","2026-03-08T05:00:00Z",ny)[0],"2026-03-09T06:30:00Z")
let fall = run("30 1 * * *","2026-11-01T04:00:00Z",ny)
expectEqual(fall[0],"2026-11-01T05:30:00Z")
expectEqual(fall[1],"2026-11-01T06:30:00Z")
for invalid in ["", "* * * *", "* * * * * *", "60 * * * *","* 24 * * *","* * 0 * *","* * * 13 *","* * * * 8","*/0 * * * *","* * * * 4-2","0,,5 4 * * *","0 0 31 Apr *","0 0 30 feb *","/2 * * * *","2/3/4 * * * *","a * * * *","0 0 * * -1"] {
    expect((try? Schedule(invalid)) == nil,invalid)
}
let multi = try! Schedule(" 1-9/2,5  \t1 * * Mon,7")
expectEqual(multi.values[0],[1,3,5,7,9])
expectEqual(multi.values[4],[0,1])
expectEqual(try! Schedule("30 9 * * 1-5").explanation,"At 09:30 on weekdays.")
expectEqual(try! Schedule("*/15 * * * *").explanation,"Every 15 minutes.")
var book = Journal()
book.save()
expect(book.saved.isEmpty,"blank name")
book.turn(0,by:-1)
book.turn(4,by:1)
expectEqual(book.draft,"59 * * * 0")
book.turn(0,by:1)
book.turn(4,by:-1)
expectEqual(book.draft,"* * * * *")
book.title = " Test "
book.save()
let pin = book.pinned
book.draft = "30 9 * * 1-5"
book.title = "test"
book.save()
expectEqual(book.pinned,pin)
expectEqual(book.pin?.expression,book.draft)
book.title = "Second"
book.save()
expectEqual(book.saved.count,2)
expectEqual(book.pinned,pin)
book.draft = "incomplete"
book.save()
let restored = try! Journal.decode(book.encode())
expectEqual(restored,book)
book.remove(book.pin!)
expect(book.pin == nil,"removed pin")
expectEqual(Countdown(61).number,2)
expectEqual(Countdown(3601).unit,"hours")
expectEqual(Countdown(86401).number,2)
expectEqual(Countdown(0.1).number,1)
for (i,group) in GearChoice.groups.enumerated() {
    for choice in group {
        var fresh = Journal()
        fresh.select(choice.token,for:i)
        expect((try? Schedule(fresh.draft)) != nil, choice.title)
    }
    var wheel = Journal()
    let size = i == 4 ? 7 : Schedule.ranges[i].count
    for _ in 0...size {
        wheel.turn(i,by:1)
        expect((try? Schedule(wheel.draft)) != nil,Schedule.labels[i])
    }
    expectEqual(wheel.draft,"* * * * *")
}
var quick = Journal()
quick.select("*/15",for:0)
quick.select("9-17",for:1)
quick.select("1-5",for:4)
expectEqual(try! Schedule(quick.draft).explanation,"Every 15 minutes from 09:00 through 17:45 on weekdays.")
expectEqual(run(quick.draft,"2026-12-25T17:45:30Z")[0],"2026-12-28T09:00:00Z")
expectEqual(run("0 0 31 * *","2026-01-31T00:00:00Z")[0],"2026-03-31T00:00:00Z")
expectEqual(run("0 9 * * *",base,TimeZone(identifier:"Asia/Kathmandu")!)[0],"2027-01-01T03:15:00Z")
expectEqual(run("59 23 * * *","2026-12-31T23:58:59Z")[0],base)
expectEqual(run("*/30 * * * *","2026-11-01T05:59:59Z",ny)[0],"2026-11-01T06:00:00Z")
expectEqual(run("0 0 */2 * MON","2027-01-01T00:00:00Z")[0],"2027-01-11T00:00:00Z")
expectEqual(Countdown(60).unit,"sec")
expectEqual(Countdown(60.1).unit,"min")
expectEqual(Countdown(86400).number,24)
expect((try? Journal.decode("broken")) == nil,"bad storage")
quick.title = "Day shift"
quick.save()
quick.sound = false
quick.title = "Night shift"
quick.draft = "0 22 * * *"
quick.save()
quick.pinned = quick.saved.first!.id
let again = try! Journal.decode(quick.encode())
expectEqual(again.pin?.name,"Night shift")
expectEqual(again.sound,false)
