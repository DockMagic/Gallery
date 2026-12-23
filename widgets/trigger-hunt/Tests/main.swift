import Foundation

var book = Journal()
expect(book.hours == 24 && Findings(book).days == 0, "Empty log defaults to a 24-hour window")
expect(Journal.window(Int.max) == 168 && Journal.window(Int.min) == 1, "Clamp huge and negative windows safely")
expect(FoodTags.parse("  Apple   pie ;APPLE pie, rice，，Rice\n茶") == ["Apple pie","rice","茶"], "Normalize case, separators, duplicate tags and spaces")
let longName = String(repeating:"a",count:600)
expect(FoodTags.parse(longName) == [longName], "Food length is independent of tile width")
var utc = Calendar(identifier:.gregorian)
utc.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let start = utc.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)) ?? Date.distantPast
let end = start.addingTimeInterval(20*86400)
var draft = Draft(.meal,now:start)
draft.text = " , ; \n"
book.draft = draft
expect(!book.commit(now:end) && book.entries.isEmpty, "Reject empty meals")
draft.text = String(repeating:"A",count:32769)
expect(draft.problem(now:end) != nil, "Reject an oversized draft without truncating it")
draft.text = "Rice,rice"
book.draft = draft
expect(!book.commit(now:start.addingTimeInterval(-60)), "Reject a future meal")
expect(book.commit(now:end) && book.entries.first?.foods == ["Rice"], "Commit normalized tags")
var symptom = Draft(.symptom,now:start.addingTimeInterval(60))
symptom.strength = Int.max
book.draft = symptom
expect(!book.commit(now:end), "Reject out-of-range symptom strength")
book.draft?.strength = 5
expect(book.commit(now:end), "Accept maximum strength")
expect(Findings(book,calendar:utc).days == 2, "Leap day and March first count separately at midnight")
expect(Findings(book).results.isEmpty && Findings(book).needed == 4, "Hide a first match")
for n in 1...3 {
    book.entries.append(Entry(kind:.meal,time:start.addingTimeInterval(Double(n)*172800),foods:["Rice","Toast"]))
}
expect(Findings(book).results.isEmpty && Findings(book).needed == 1, "Four meals remain private")
book.entries.append(Entry(kind:.meal,time:start.addingTimeInterval(8*86400),foods:["RICE"]))
book.entries.append(Entry(kind:.meal,time:start.addingTimeInterval(10*86400),foods:["Toast"]))
book.entries.append(Entry(kind:.meal,time:start.addingTimeInterval(12*86400),foods:["Toast"]))
for offset in [120,3*86400,4*86400,7*86400+1,10*86400+1800] {
    book.entries.append(Entry(kind:.symptom,time:start.addingTimeInterval(Double(offset))))
}
book.entries.reverse()
let found = Findings(book)
expect(found.results.count == 2 && found.leader?.name == "Rice", "Rank eligible foods by rate across unsorted entries")
expect(found.leader?.matches == 2 && found.leader?.meals == 5, "Count the inclusive endpoint, exclude simultaneous and late onsets, and count repeats once")
expect(found.leader?.otherMeals == 2 && found.leader?.otherMatches == 1, "Compare against meals missing the tag")
expect(found.leader?.percent == "40%", "Readable whole percent")
expect(FoodResult.percent(2,3) == "67%" && FoodResult.percent(0,0) == "No meals", "Round consistently and avoid dividing by zero")
book.hours = 1
expect(Findings(book).matched == 2, "Shorter window recomputes all matches")
var overlap = Journal()
overlap.entries = (0..<5).map { Entry(kind:.meal,time:start.addingTimeInterval(Double($0)*60),foods:["Tea"]) }
expect(Findings(overlap).leader == nil, "No false leader when nothing matched")
overlap.entries.append(Entry(kind:.symptom,time:start.addingTimeInterval(3600)))
expect(Findings(overlap).leader?.matches == 5 && Findings(overlap).leader?.otherMeals == 0, "One onset may match overlapping meals and absent group can be empty")
if let first = overlap.entries.first {
    overlap.draft = Draft(editing:first)
    overlap.draft?.text = "Coffee"
    expect(overlap.commit(now:end) && overlap.entries.count == 6 && overlap.entries.first?.id == first.id, "An edit preserves ID and count")
    expect(Findings(overlap).leader == nil, "Editing updates eligibility")
    overlap.delete(first.id)
    expect(overlap.entries.count == 5 && !overlap.entries.contains(first), "Deletion removes only the selected entry")
} else { expect(false,"Expected editable entry") }
book.draft = draft
do {
    let saved = try book.saved()
    let restored = try Journal.read(saved)
    expect(restored == book,"Round trip the journal including draft and window")
    let old = try Journal.read(JSONEncoder().encode(book.entries))
    expect(old.entries == book.entries && old.hours == 24,"Migrate a bare earlier entry list")
    let v1 = try Journal.read(Data("{\"entries\":[]}".utf8))
    expect(v1.hours == 24,"Missing older window defaults to 24")
    let none = try Journal.read(nil)
    expect(none == Journal(),"Missing file starts empty")
} catch { expect(false,"Persistence failed") }
expect((try? Journal.read(Data("broken".utf8))) == nil,"Corrupt data cannot masquerade as empty")
expect((try? Journal.read(Data("{\"version\":99,\"entries\":[]}".utf8))) == nil,"Protect unknown future schemas")
var odd = Journal()
odd.entries = [Entry(kind:.meal,time:start,foods:["tea","Tea"]),Entry(kind:.meal,time:start,foods:["Tea"])]
expect(Findings(odd).closest?.meals == 2, "Repeated tags in one old meal count once")
let same = odd.entries[0]
odd.entries.append(same)
let duplicateData = try? odd.saved()
expect(duplicateData != nil && (try? Journal.read(duplicateData)) == nil, "Refuse ambiguous duplicate identifiers rather than delete multiple entries")
var emptyCase = Journal()
emptyCase.entries = [Entry(kind:.symptom,time:start)]
expect(Findings(emptyCase).days == 1 && Findings(emptyCase).meals == 0, "A symptom-only day has no meal comparison")
var bounded = Journal()
bounded.entries = [Entry(kind:.meal,time:start,foods:["A"]),Entry(kind:.symptom,time:start.addingTimeInterval(86400))]
expect(Findings(bounded).matched == 1, "Exactly 24 hours later counts at month end")
bounded.entries[1].time = start
expect(Findings(bounded).matched == 0, "A symptom at meal time did not begin after it")
bounded.entries[1].time = start.addingTimeInterval(86400.1)
expect(Findings(bounded).matched == 0, "Past the endpoint does not count")
expect(Clock.calendar.component(.minute,from:Clock.changingDay(start,to:end)) == Clock.calendar.component(.minute,from:start), "Day picker preserves local minutes")
expect(Findings(book).pending.allSatisfy { $0.matches == 0 }, "No match results leak from pending foods")
let previewData = CaseFile.forView(true,nil,"Gathering")
expect(previewData.stats.leader == nil && previewData.stats.needed == 2, "Progress shown before five meals")
expect(Face(stats:previewData.stats,state:.ready).detail == "2 more meals", "Progress uses words and meal units")
expect(!Face(stats:previewData.stats,state:.failed).live, "A failed load is distinct from a result")
expect(CaseFile.shared.book.entries.isEmpty, "Preview examples stay out of the live model")

// Fixed instants exercise the window boundaries independently of the Mac's clock.
let day: TimeInterval = 86400
var week = Journal()
week.hours = 168
week.entries = [
    Entry(kind:.meal,time:start,foods:["Rice","Beans"]),
    Entry(kind:.meal,time:start.addingTimeInterval(day),foods:["Toast"])
]
let justBefore = Findings(week,calendar:utc,now:start.addingTimeInterval(7*day-1))
expect(justBefore.waiting == 2 && justBefore.meals == 0, "Open meals stay outside the counted total for a full week")
expect(justBefore.days == 2 && justBefore.waitingLabel == "2 meals still waiting", "Waiting meals count as logged days and multi-tag meals wait only once")
expect(justBefore.results.isEmpty && justBefore.pending.count == 3, "All waiting foods remain visible without rates")
expect(justBefore.nextChange == start.addingTimeInterval(7*day), "Schedule the earliest open window")
let firstClose = Findings(week,now:start.addingTimeInterval(7*day))
expect(firstClose.waitingLabel == "1 meal still waiting" && firstClose.meals == 1, "A meal counts at its exact closing time")
expect(firstClose.nextChange == start.addingTimeInterval(8*day), "Recalculate the next deadline after the first close")
let allClosed = Findings(week,now:start.addingTimeInterval(8*day))
expect(allClosed.waiting == 0 && allClosed.meals == 2 && allClosed.nextChange == nil, "After the last close there is no further scheduled refresh")
week.entries.append(Entry(kind:.symptom,time:start.addingTimeInterval(day+60)))
let early = Findings(week,now:start.addingTimeInterval(day+60))
expect(early.meals == 2 && early.matched == 2 && early.waiting == 0, "Early matches count at once for every overlapping meal")
expect(early.nextChange == nil, "Matched windows never need a future refresh")
week.entries.removeLast()
week.hours = 24
expect(Findings(week,now:start.addingTimeInterval(day)).waiting == 1, "Changing the window to 24 hours releases only eligible meals")

var rates = Journal()
for i in 0..<10 {
    let time = start.addingTimeInterval(Double(i)*2*day)
    rates.entries.append(Entry(kind:.meal,time:time,foods:[i < 5 ? "Rice":"Bread"]))
    if i < 4 || (5...7).contains(i) {
        rates.entries.append(Entry(kind:.symptom,time:time.addingTimeInterval(600)))
    }
}
for i in 0..<3 {
    rates.entries.append(Entry(kind:.meal,time:end.addingTimeInterval(Double(i)*60),foods:["Rice"]))
}
rates.entries.append(Entry(kind:.meal,time:end,foods:["Beans"]))
let openRates = Findings(rates,now:end.addingTimeInterval(180))
expect(openRates.leader?.name == "Rice" && openRates.leader?.percent == "80%", "Three recent rice meals cannot depress the rate or change the leader")
expect(openRates.leader?.meals == 5 && openRates.leader?.otherMeals == 5 && openRates.leader?.otherMatches == 3, "Neither denominator includes waiting meals")
expect(openRates.waiting == 4 && openRates.leader?.waiting == 3, "Global and food-specific waiting counts stay separate")
let closedRates = Findings(rates,now:end.addingTimeInterval(day+180))
expect(closedRates.leader?.name == "Bread" && closedRates.leader?.percent == "60%", "The leader may change once the windows close")
expect(closedRates.leader?.otherMeals == 9 && closedRates.leader?.otherMatches == 4, "Closed misses join the absent comparison too")
rates.entries.append(Entry(kind:.symptom,time:end.addingTimeInterval(180)))
let rechecked = Findings(rates,now:end.addingTimeInterval(180))
expect(rechecked.leader?.meals == 8 && rechecked.leader?.percent == "88%" && rechecked.waiting == 0, "A newly logged symptom resolves waiting meals and rounds 87.5 percent")
rates.entries.removeLast()
expect(Findings(rates,now:end.addingTimeInterval(180)).waiting == 4, "Removing the symptom returns still-open meals to waiting")

var threshold = Journal()
threshold.entries = (0..<5).map { Entry(kind:.meal,time:start.addingTimeInterval(Double($0)*2*day),foods:["Soup"]) }
let fifth = start.addingTimeInterval(8*day)
let beforeFifth = Findings(threshold,now:fifth)
expect(beforeFifth.results.isEmpty && beforeFifth.closest?.meals == 4 && beforeFifth.closest?.waiting == 1, "A waiting fifth meal does not reveal a rate based on four outcomes")
threshold.entries.append(Entry(kind:.symptom,time:fifth.addingTimeInterval(60)))
expect(Findings(threshold,now:fifth.addingTimeInterval(60)).leader?.percent == "20%", "A match unlocks the fifth outcome without waiting another day")
expect(Findings(threshold,now:fifth).results.isEmpty, "A future onset cannot reveal a result early")

let midnight = start.addingTimeInterval(60)
expect(Clock.stepMinute(start,by:1,in:utc) == midnight, "Minute step forward reaches March from leap day")
expect(Clock.stepMinute(midnight,by:-1,in:utc) == start, "Minute step backward restores the previous day")
expect(Clock.setting(.minute,to:55,on:start,in:utc) == start.addingTimeInterval(-240), "Minute chips preserve day and hour")
expect(Clock.setting(.hour,to:0,on:start,in:utc) == start.addingTimeInterval(-23*3600), "Hour chips preserve minutes")
expect(Clock.setting(.minute,to:60,on:start,in:utc) == nil && Clock.stepMinute(start,by:Int.max) == nil, "Reject invalid time inputs")
expect(BoardName.shortened("Homemade sourdough bread with roasted garlic",limit:8) == "Homemade…", "A shortened first word is marked")
expect(BoardName.shortened(longName,limit:80).hasSuffix("…") && BoardName.shortened("Milk",limit:4) == "Milk", "Long prefixes are marked and complete names stay unchanged")

for small in [false,true] {
    let duration = small ? 700 : 760
    expect(BoardThread.progress(elapsed:.zero,miniature:small) == 0, "The thread starts at the food pin")
    expect(abs(BoardThread.progress(elapsed:.milliseconds(duration/2),miniature:small) - 0.5) < 0.001, "The thread crosses half the distance halfway through")
    expect(BoardThread.progress(elapsed:.milliseconds(duration),miniature:small) == 1, "The thread reaches its final pin within the allotted frames")
    expect(BoardThread.progress(elapsed:.seconds(3600),miniature:small) == 1, "The string remains complete after sleep")
}
