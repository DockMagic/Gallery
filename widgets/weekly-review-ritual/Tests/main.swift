import Foundation
let local = Week(TimeZone(identifier:"Asia/Ho_Chi_Minh")!)
let ny = Week(TimeZone(identifier:"America/New_York")!)
func moment(_ value: String) -> Date { ISO8601DateFormatter().date(from:value)! }
let sunday = moment("2026-12-27T16:59:59Z")
let monday = sunday.addingTimeInterval(1)
let k = local.index(sunday)
expectEqual(local.index(monday), k+1)
expectEqual(ny.index(monday), k)
expectEqual(local.stamp(k), "Dec 21–27, 2026")
expectEqual(local.stamp(k+1), "Dec 28 – Jan 3, 2027")
expectEqual(local.number(k+1),"53")
expectEqual(local.number(k+2),"01")
expectEqual(local.index(local.date(-1, day: 6)), -1)
expectEqual(local.stamp(local.index(moment("2024-02-29T07:00:00Z"))),"Feb 26 – Mar 3, 2024")
let friday = moment("2026-12-25T09:00:00Z")
expectEqual(local.fridays(after: friday.addingTimeInterval(-1)).first!,friday)
expectEqual(local.fridays(after: friday).first!,moment("2027-01-01T09:00:00Z"))
for week in [local,ny] {
    for start in ["2026-03-04T00:00:00Z","2026-10-30T21:00:00Z","2026-12-31T00:00:00Z"] {
        let now = moment(start)
        let dates = week.fridays(after: now)
        expectEqual(dates.count,4)
        expectEqual(Set(dates.map {week.index($0)%4}).count,4)
        for d in dates {
            expect(d > now && d.timeIntervalSince(now) < 30*86400, "Within scheduling horizon")
            expectEqual(week.calendar.component(.weekday,from:d),6)
            expectEqual(week.calendar.component(.hour,from:d),16)
        }
    }
}
var journal = try Journal.decode(nil)
expect(journal.issues.isEmpty,"No sample weeks on first use")
expectEqual(journal.priority(k).value,"")
journal.entries[k-8] = Entry(wins:"  \n \t",page:2)
journal.entries[k-7] = Entry(energy: 5)
journal.entries[k-1] = Entry(goals:["Carry forward","",""])
expectEqual(journal.priority(k).value,"Carry forward")
expectEqual(journal.priority(k).when,"This week")
journal.reminders = false
journal.entries[k] = Entry(wins:" \n • First win!  \r\nSecond one",problems:"line\nline",lesson:"L’été",energy:1, goals:["  Write now ","More","Third"],page:4)
expectEqual(journal.entries[k]!.title,"First win!")
expectEqual(Entry(wins:"  ").title,"A week in review")
expectEqual(journal.priority(k).value,"Write now")
expectEqual(journal.priority(k+2).value,"")
expectEqual(journal.issues,[k,k-1,k-7])
let chart = EnergySeries(journal,end:k)
expectEqual(chart.scores.count,8)
expectEqual(chart.scores[0]!,5)
expectEqual(chart.scores[7]!,1)
expect(chart.scores[6] == nil,"Missing ratings stay missing")
expectEqual(chart.height(3),0.5)
expectEqual(chart.height(5),0)
expectEqual(chart.height(1),1)
let restored = try Journal.decode(journal.encoded())
expectEqual(restored,journal)
expectEqual(restored.entries[k]?.page,4)
expectEqual(restored.entries[k]?.seed,journal.entries[k]?.seed)
journal.entries[k]?.finished = true
let completed = try Journal.decode(journal.encoded())
expect(completed.entries[k]!.finished,"Finished issue preserved")
expect((try? Journal.decode("{")) == nil,"Reject corrupt data")
for bad in [Entry(energy:6),Entry(energy:0),Entry(goals:[]),Entry(page:5),Entry(page:-1)] {
    journal.entries[k] = bad
    expect((try? Journal.decode(journal.encoded())) == nil,"Invalid entry guarded")
}
expectEqual(TileWords(value:"Ship draft",width:72,maxSize:16,lines:1).fitted().0,"Ship draft")
expectEqual(TileWords(value:"Ship draft",width:38,maxSize:14,lines:1).fitted().0,"Ship")
expectEqual(TileWords(value:"Ship draft",width:62,maxSize:19,lines:2).fitted().0,"Ship\ndraft")
print("Calendar, notifications, parsing, priorities, energy, persistence and tile fitting checked.")
for word in ["Start", "Wait", "Ship"] {
    let compact = TileWords(value: word,width: 35,maxSize:13.6,lines:1).fitted()
    expectEqual(compact.0,word)
    expect(compact.1 >= 13,"Compact size")
}
for text in ["Write the next chapter",String(repeating:"x",count:300),"Create a map\nof the route"] {
    let tile = TileWords(value:text,width:135,maxSize:24,lines:1).fitted()
    expect(tile.1 >= 17,"Large priority")
    expect(!tile.0.isEmpty && tile.0 != "…","Readable opening")
}
