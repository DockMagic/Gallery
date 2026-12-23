import Foundation

expect(Mass.read(" 4,55 ") == 455, "Decimal comma and spaces")
expect(Mass.read(".02") == 2 && Mass.read("9.9") == 990, "Partial and single decimal places")
expect(Mass.read("999.99") == 99999 && Mass.read("1000") == nil, "Upper mass bound")
expect(Mass.read("0.01") == 1 && Mass.read("0") == nil, "Positive mass only")
expect([""," ","+2","-3","0.0001","1e7","NaN","∞","1,2.3","4.","4 kg","3..2","５",String(repeating:"9",count:1000)].allSatisfy { Mass.read($0) == nil }, "Reject invalid or huge values")
expect(Mass.kg(450) == "4.5 kg" && Mass.kg(405) == "4.05 kg" && Mass.kg(500) == "5 kg", "Human units and decimal places")
expect(Mass.kg(-30,signed:true) == "−0.3 kg" && Mass.kg(10,signed:true) == "+0.1 kg", "Signed differences")
expect(Mass.percent(450,from:500) == "−10.0%", "5 kg to 4.5 kg is a 10 percent drop")
expect(Mass.percent(420,from:400) == "+5.0%" && Mass.percent(400,from:400) == "0.0%", "Five percent increase and no change")
expect(Mass.percent(400,from:0) == "—", "No division by zero")
let today = Day(key:20240531)
expect(today.adding(months:-3).key == 20240229, "May 31 back three months in a leap year")
expect(Day(key:20230531).adding(months:-3).key == 20230228, "Clamp to shorter February")
expect(today.adding(days:1).key == 20240601, "Midnight crosses months")
expect(!Day(key:20230229).valid && !Day(key:Int.max).valid && !Day(key:Int.min).valid, "Invalid calendar data is rejected")
expect(Day(key:20250101).adding(months:-1).key == 20241201, "Month between years")
let utc = TimeZone(secondsFromGMT:0) ?? .current
let east = TimeZone(secondsFromGMT:7*3600) ?? .current
let beforeMidnight = Date(timeIntervalSince1970:86399)
expect(Day.local(beforeMidnight,zone:utc).key == 19700101 && Day.local(beforeMidnight,zone:east).key == 19700102, "Determine today in the local time zone")
var note = Note(day:today)
note.holding = true
note.together = "70.25"
note.alone = "65.8"
expect(note.weight == 445, "70.25 minus 65.8 is 4.45 kg")
note.alone = "70.25"
expect(note.weight == nil && note.error != nil, "Equal measurements")
note.alone = "99"
expect(note.weight == nil, "Negative difference rejected")
note.alone = "65.8"
note.score = 10
var log = Journal()
expect(log.latest == nil && log.baseline(today) == nil, "No fabricated first reading")
log.note = note
log.commit(today:today)
expect(log.entries.isEmpty, "Score 10 rejected")
log.note?.score = 0
log.commit(today:today)
expect(log.entries.isEmpty, "Score 0 rejected")
log.note?.score = 1
log.note?.day = today.adding(days:1)
log.commit(today:today)
expect(log.entries.isEmpty, "Future date rejected")
log.note?.day = today
log.commit(today:today)
expect(log.entries.count == 1 && log.latest?.score == 1 && log.latest?.weight == 445 && log.note == nil, "Commit difference and clear draft")
let original = log.latest
log.note = Note(day:today,entry:original)
log.note?.day = Day(key:20240229)
log.note?.score = 9
log.note?.direct = "5.00"
log.commit(today:today)
expect(log.entries.count == 1 && log.latest?.id == original?.id && log.latest?.weight == 500 && log.latest?.score == 9, "Editing preserves identity and changes score, day and weight")
for (key,weight) in [(20240531,"4.50"),(20240416,"5.2"),(20240430,"5"),(20240228,"6")] {
    log.note = Note(day:Day(key:key))
    log.note?.direct = weight
    log.commit(today:today)
}
expect(log.latest?.weight == 450 && log.baseline(today)?.weight == 500, "Unordered measurements use leap day baseline")
expect(log.baseline(Day(key:20240831)) == nil, "Stale latest cannot compare to itself")
expect(log.latest.map { log.change($0,ends:log.monthEnds) } == "−10.0%", "Prior month's last reading used")
let april = Reading(day:Day(key:20240422),weight:525)
expect(log.change(april,ends:log.monthEnds) == "—", "Missing March yields no April comparison")
expect(!Band(low:200,high:100).valid && !Band(low:0,high:100).valid && Band(low:440,high:470).label == "4.4–4.7 kg", "Ordered target band")
expect(Pet.cat.cues(5) == ["Light cover, easy to feel","Gentle curve","Small fat pad"], "Feline middle score")
expect(Pet.dog.cues(8).last == "No tuck, may bulge" && Pet.cat.cues(6).last == "No tuck, small pad", "Species-specific abdominal cues")
expect(Pet.allCases.allSatisfy { pet in (1...9).allSatisfy { pet.cues($0).count == 3 } && pet.cues(0).isEmpty && pet.cues(10).isEmpty }, "Three cues for every valid score")
expect(abs(DialEvent(pet:.cat,weight:450,trigger:0).angle) < 0.001, "Cat midpoint is upright")
expect(DialEvent(pet:.cat,weight:900,trigger:0).angle > 30 && DialEvent(pet:.cat,weight:200,trigger:0).angle < -30, "Distinct weights move the needle")
var archive = Archive()
expect((try? archive.save(Book())) == nil, "No save before reading")
var b = (try? archive.read(nil)) ?? Book()
expect(archive.ready && b.cat.entries.isEmpty, "New book opens empty")
b.cat = log
b.cat.target = Band(low:440,high:470)
b.pet = .dog
b.current.note = Note(day:today)
b.current.note?.direct = "18.1"
expect(b.cat == Journal(entries:log.entries,target:Band(low:440,high:470)) && b.dog.note != nil, "Species have independent entries and ranges")
let saved = try? archive.save(b)
var reopened = Archive()
let loaded = try? reopened.read(saved)
expect(saved != nil && loaded == b, "Save and read back all entries, target, selected species and draft")
expect(saved?.contains("65.8") == false, "No retained human reading after committing")
let old = #"{"entries":[{"day":{"key":20240131},"id":"900207F3-7182-4858-A0B9-66182A516BA2","weight":432}]}"#
expect((try? reopened.read(old))?.cat.latest?.weight == 432, "Legacy journal without score or range")
expect((try? reopened.read("{bad")) == nil && (try? reopened.save(b)) == nil, "After a failed read no write is possible")
expect((try? reopened.read(#"{"version":3,"entries":[]}"#)) == nil && !reopened.ready, "Newer format protected")
expect((try? reopened.read(old.replacingOccurrences(of:"432",with:"-1"))) == nil && !reopened.ready, "Bad saved mass is not accepted")
let copy = log.report(.cat,today:today)
expect(copy.contains("−0.5 kg since Feb 29, 2024") && copy.contains("−10.0%") && copy.contains("9/9"), "Copy contains dated comparison, monthly change and score")
if let id = log.latest?.id { log.remove(id) }
expect(log.entries.count == 4 && log.latest?.day.key == 20240430, "Deleted latest falls back to previous weighing")
let motion = DialEvent(pet:.cat,weight:450,trigger:1)
expect(motion.start == -60 && motion.stops.map { $0.degrees } == [14,-7,3,0], "Physical sweep, opposite wobble and exact rest")
expect(motion.stops.map { $0.duration } == [400,200,150,150], "Nine tenths of a second in four legs")
let light = DialEvent(pet:.dog,weight:10,trigger:1)
expect(light.start - light.angle > 90 && light.stops.last?.degrees == light.angle, "A low weight still gets a visible swing")
let same = Day(key:20241231)
var duplicates = Journal()
for mass in ["4.6","4.4"] {
    duplicates.note = Note(day:same)
    duplicates.note?.direct = mass
    duplicates.commit(today:same)
}
expect(duplicates.entries.count == 2 && duplicates.latest?.weight == 440, "Latest of two same-day readings is retained")
var roundTrip = Archive()
let again = try? archive.save(b)
let storedBook = try? roundTrip.read(again)
expect(storedBook?.dog.note?.direct == "18.1" && storedBook?.cat.entries.first?.day.key == 20240228, "Restore unfinished input and dated history")
