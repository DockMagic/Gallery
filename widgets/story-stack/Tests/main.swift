import Foundation

let today = 20250101
expect(StoryRules.shift(today,days:-1) == 20241231,"New Year yesterday")
expect(StoryRules.shift(20240228,days:1) == 20240229,"Leap day")
expect(StoryRules.shift(20240229,days:1) == 20240301,"End of February")
expect(StoryRules.shift(20250131,months:1) == 20250228,"Shorter month")
expect(StoryRules.shift(20250430,days:1) == 20250501,"End of April")
expect(StoryRules.shift(today,days:Int.max) == nil,"Reject huge offsets")
expect(StoryRules.date(20250229) == nil,"Impossible date")
expect(StoryRules.relative(today,today:today) == "Today","Today")
expect(StoryRules.relative(20241231,today:today) == "Yesterday","Yesterday")
expect(StoryRules.relative(20250102,today:today) == "Tomorrow","Tomorrow")
expect(StoryRules.relative(20241230,today:today) == "Dec 30, 2024","Last year stays last year")
expect(StoryRules.books(0) == "0 books" && StoryRules.books(1) == "1 book" && StoryRules.books(2) == "2 books","Book plurals")
expect(StoryRules.nights(0) == "0 nights" && StoryRules.nights(1) == "1 night" && StoryRules.nights(2) == "2 nights","Night plurals")
expect(StoryRules.goal(" 1,000 ") == 1000 && StoryRules.goal("1.000") == 1000,"Grouped goals")
expect(StoryRules.goal("1") == 1 && StoryRules.goal("9999") == 9999,"Goal limits")
for bad in ["", "0"," -10 ", "4.5","1,", "1 00", "0.125","10000",String(repeating:"9",count:200)] {
    expect(StoryRules.goal(bad) == nil,"Invalid goal \(bad)")
}
expect(StoryRules.title("  Two \n  Moons  ") == "Two Moons","Whitespace is cleaned")
expect(StoryRules.title("🌛 The 夜") == "🌛 The 夜","Unicode")
expect(StoryRules.title(String(repeating:"a",count:300)) != nil,"Long title allowed")
expect(StoryRules.title(String(repeating:"a",count:301)) == nil,"Overlong title")
expect(StoryRules.title(" \n ") == nil && StoryRules.title("\u{200B}") == nil,"Blank input")
var j = Journal()
let empty = StoryStats(j,today:today)
expect(empty.forecast == nil && empty.months.isEmpty && empty.streak == 0 && j.left == 1000,"Empty journal")
expect(j.record("  ",on:today,today:today) != nil,"Wrong title")
expect(j.record("Kite",on:20250102,today:today) != nil && j.entries.isEmpty,"Future readings rejected")
expect(j.record("Kite",on:20241231,today:today) == nil,"Log yesterday")
expect(StoryStats(j,today:today).streak == 1,"Still time tonight")
expect(StoryStats(j,today:20250102).streak == 0,"Missed night")
expect(j.record(" kite ",on:today,today:today) == nil,"Re-read")
expect(j.record("Boat",on:today,today:today) == nil,"Second reading in a night")
let report = StoryStats(j,today:today)
expect(report.streak == 2 && report.recent == 3,"One night, two books")
expect(report.months == [20250101,20241201] && report.piles[20250101]?.count == 2,"Group months across years")
expect(report.ranked.first?.count == 2 && report.ranked.count == 2,"Case insensitive ranking")
j.goal = 4
expect(report.paceDays == 2 && report.forecast == nil,"Three readings across two nights do not establish a week")
let quiet = StoryStats(j,today:20250106)
expect(quiet.paceDays == 7 && quiet.recent == 3 && quiet.streak == 0,"Seven calendar days from December 31 include five quiet nights")
expect(quiet.forecast == 20250109,"One left at three per seven nights takes three more days rounded up")
j.goal = 2
expect(StoryStats(j,today:20250102).reached == today && j.left == 0,"Actual goal date survives later readings")
var pace = Journal()
pace.goal = 43
for day in 1...28 {
    _ = pace.record("Rain",on:20250200+day,today:20250228)
}
_ = pace.record("Rain",on:20250131,today:20250228)
let feb = StoryStats(pace,today:20250228)
expect(feb.recent == 28 && feb.streak == 29,"Window starts 27 days ago")
expect(feb.forecast == 20250314,"28 in 28 days and 14 left")
expect(StoryStats(pace,today:20250328).forecast == nil,"No recent readings")
let id = j.entries.first?.id ?? UUID()
expect(j.record("  Coasts ",on:20241230,today:today,replacing:id) == nil && j.entries.count == 3,"Edit an entry")
expect(j.entries.first?.title == "Coasts" && j.entries.first?.day == 20241230,"Title and date updated")
j.pins.insert("coasts")
j.draft = StoryDraft(title:"Half typed",day:today)
var archive = StoryArchive()
expect(!archive.stage(j) && (try? archive.save()) == nil,"No writes before read")
do {
    try archive.read(nil)
    expect(archive.stage(j),"Missing file on first run accepts journal")
    let data = try archive.save()
    var second = StoryArchive()
    try second.read(data)
    expect(second.journal == j,"Save then reload all IDs, dates, goal, favourites and draft")
    try second.read(Data(#"{"entries":[{"title":"Earlier book","day":20241231}],"goal":500}"#.utf8))
    expect(second.ready && second.journal.goal == 500 && second.journal.entries.first?.title == "Earlier book","Read early format")
} catch { expect(false,"Round trip \(error)") }
for invalid in ["no", "{}", #"{"version":99,"entries":[]}"#, #"{"entries":[],"goal":0}"#] {
    try? archive.read(Data(invalid.utf8))
    expect(!archive.ready && !archive.stage(Journal()) && (try? archive.save()) == nil,"Failed read locks writes")
}
j.remove(id)
expect(j.entries.count == 2 && j.pins.isEmpty,"Remove last copy removes pin")
expect(Landing(0).lift == 1 && Landing(0).tilt == -10,"Raised and tilted")
expect(Landing(0.43/0.72).squash > 0.95,"Impact")
expect(Landing(0.55/0.72).lift > 0.19 && Landing(0.55/0.72).tilt > 3.9,"Rock and rebound")
expect(Landing(1).tilt == 0 && Landing(1).lift == 0 && Landing(1).squash < 0.001,"Rest")


var interrupted = Journal()
_ = interrupted.record("The Dawn",on:20241230,today:today)
interrupted.draft = StoryDraft(title:"Still writing",day:20241229)
if let entry = interrupted.entries.first {
    interrupted.draft.begin(entry)
    expect(interrupted.draft.editID == entry.id && interrupted.draft.title == "The Dawn","Edit loads title")
    var restored = StoryArchive()
    do {
        try restored.read(interrupted.encoded())
        var copy = restored.journal
        copy.remove(entry.id)
        expect(copy.draft == StoryDraft(title:"Still writing",day:20241229),"Interrupted title survives edit, save, reload and delete")
        expect(copy.entries.isEmpty && copy.left == 1000,"Remove only reading")
    } catch { expect(false,"Reload edit") }
} else { expect(false,"Create reading for edit") }
expect(StoryRules.goal("  2 ") == 2,"Two as a goal")
expect(StoryRules.number(1000) == "1,000","Same grouping in labels")
var first = Journal()
first.goal = 1
_ = first.record("Book",on:today,today:today)
let one = StoryStats(first,today:today)
expect(one.streak == 1 && one.reached == today && one.forecast == nil,"Goal of one reached today")
first.goal = 2
let opening = StoryStats(first,today:today)
expect(empty.paceDays == 0 && opening.paceDays == 1 && opening.periodText == "Today","No history before first entry")
expect(opening.forecast == nil && opening.finishText == "After 7 nights","First night shows when estimates begin")
expect(one.finishText == "Jan 1, 2025","An actual first-night finish still shows its date")
expect(StoryStats(first,today:20250106).forecast == nil,"No estimate on night six")
expect(StoryStats(first,today:20250107).forecast == 20250114,"One book across seven nights, one left")
expect(StoryStats(first,today:20250128).forecast == 20250225,"One book across exactly four weeks, one left")
let dormant = StoryStats(first,today:20250129)
expect(dormant.paceDays == 28 && dormant.recent == 0 && dormant.finishText == "No estimate","No recent books after the first drops outside four weeks")
first.goal = 9999
expect(StoryStats(first,today:20250107).forecast != nil,"Largest valid goal after one week")
var family = Journal()
family.goal = 100
_ = family.record("Fox",on:20260203,today:20260203)
expect(StoryStats(family,today:20260203).finishText == "After 7 nights","First book preview with goal of 100")
for d in 4...9 {
    _ = family.record("Fox",on:20260200+d,today:20260209)
}
let week = StoryStats(family,today:20260209)
expect(week.paceDays == 7 && week.recent == 7 && week.periodText == "Last 7 nights","A full week of one book a night")
expect(week.forecast == 20260513,"93 days after February 9 is May 13 at one book per night")
family.goal = 14
_ = family.record("Fern",on:20260131,today:20260209)
let backdated = StoryStats(family,today:20260209)
expect(backdated.paceDays == 10 && backdated.forecast == 20260217,"An older entry logged last gives eight readings in ten days, six left take eight days")
if let oldest = family.entries.last {
    family.remove(oldest.id)
    expect(StoryStats(family,today:20260209).forecast == 20260216,"Removing the earliest reading resets the start")
}
expect(feb.paceDays == 28 && feb.periodText == "Last 4 weeks","The window is capped even for a longer streak")
expect(StoryRules.date(Int.min) == nil && StoryRules.date(Int.max) == nil,"Extreme dates")
expect(StoryRules.title("Book\u{0000}") == nil,"Control characters rejected")

